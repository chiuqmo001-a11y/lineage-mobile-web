defmodule L1jCore.Character do
  @moduledoc """
  Player character GenServer.

  One process per logged-in PC. Owns:
  * position (x, y)
  * hp / max_hp / mp
  * inventory
  * target (NPC being attacked)

  All mutations go through `handle_*` callbacks so the AOIGrid entity
  record stays in sync with the in-process state. PubSub broadcasts
  fire for every state change so LiveViews can refresh.

  In this demo we keep state in-memory only — `L1jPersistence.Repo`
  is the integration point for saving to Postgres later.
  """

  use GenServer

  alias L1jCore.Combat
  alias L1jCore.Inventory
  alias L1jCore.World.AOIGrid
  alias L1jCore.World.Registry
  alias Phoenix.PubSub

  require Logger

  @type id :: String.t()

  @type t :: %__MODULE__{
          id: id(),
          name: String.t(),
          x: float(),
          y: float(),
          hp: non_neg_integer(),
          max_hp: non_neg_integer(),
          mp: non_neg_integer(),
          max_mp: non_neg_integer(),
          level: pos_integer(),
          target: String.t() | nil,
          inventory: list(Inventory.item())
        }

  defstruct id: nil,
            name: nil,
            x: 0.0,
            y: 0.0,
            hp: 100,
            max_hp: 100,
            mp: 50,
            max_mp: 50,
            level: 1,
            target: nil,
            inventory: []

  # API --------------------------------------------------------------------

  def start_link(opts) do
    id = Keyword.fetch!(opts, :id)
    GenServer.start_link(__MODULE__, opts, name: via(id))
  end

  def child_spec(opts) do
    %{
      id: Keyword.fetch!(opts, :id),
      start: {__MODULE__, :start_link, [opts]},
      type: :worker,
      restart: :temporary
    }
  end

  def get(id) do
    pid = Registry.lookup_pc(id)
    if pid, do: GenServer.call(pid, :snapshot), else: nil
  end

  def move(id, dx, dy) do
    pid = Registry.lookup_pc(id)
    if pid, do: GenServer.cast(pid, {:move, dx, dy})
  end

  def damage(id, amount) do
    pid = Registry.lookup_pc(id)
    if pid, do: GenServer.cast(pid, {:damage, amount})
  end

  @doc "Add experience to a character. Levels up repeatedly if XP crosses the threshold."
  def gain_xp(id, amount) do
    pid = Registry.lookup_pc(id)
    if pid, do: GenServer.cast(pid, {:gain_xp, amount})
  end

  @doc "Strike the current target once. Returns the resulting damage or nil."
  def attack_target(id) do
    pid = Registry.lookup_pc(id)
    if pid, do: GenServer.call(pid, :attack)
  end

  @doc "Add a stackable item to the character's inventory."
  def add_item(id, item) do
    pid = Registry.lookup_pc(id)
    if pid, do: GenServer.cast(pid, {:add_item, item})
  end

  def equip(id, item) do
    pid = Registry.lookup_pc(id)
    if pid, do: GenServer.call(pid, {:equip, item})
  end

  def unequip(id, slot) do
    pid = Registry.lookup_pc(id)
    if pid, do: GenServer.call(pid, {:unequip, slot})
  end

  def set_target(id, target) do
    pid = Registry.lookup_pc(id)
    if pid, do: GenServer.cast(pid, {:target, target})
  end

  defp via(id), do: {:via, Elixir.Registry, {L1jCore.CharacterRegistry, id}}

  # GenServer --------------------------------------------------------------

  @impl true
  def init(opts) do
    state = %__MODULE__{
      id: Keyword.fetch!(opts, :id),
      name: Keyword.get(opts, :name, "Player"),
      x: Keyword.get(opts, :x, 512) * 1.0,
      y: Keyword.get(opts, :y, 384) * 1.0,
      hp: Keyword.get(opts, :hp, 100),
      max_hp: Keyword.get(opts, :max_hp, 100),
      mp: Keyword.get(opts, :mp, 50),
      max_mp: Keyword.get(opts, :max_mp, 50),
      level: Keyword.get(opts, :level, 1),
      inventory: Inventory.new()
    }

    Registry.register_pc(state.id, self())
    sync_aoi(state)
    broadcast_spawn(state)
    {:ok, state}
  end

  @impl true
  def handle_call(:snapshot, _from, state), do: {:reply, state, state}

  def handle_call(:attack, _from, state) do
    {damage, new_state} = do_attack(state)
    {:reply, damage, new_state}
  end

  def handle_call({:equip, item}, _from, state) do
    case Inventory.equip(state.inventory, item) do
      {:ok, inv} ->
        state = %{state | inventory: inv}
        sync_aoi(state)
        broadcast_inventory(state)
        {:reply, {:ok, state}, state}

      error ->
        {:reply, error, state}
    end
  end

  def handle_call({:unequip, slot}, _from, state) do
    case Inventory.unequip(state.inventory, slot) do
      {:ok, inv} ->
        state = %{state | inventory: inv}
        sync_aoi(state)
        broadcast_inventory(state)
        {:reply, {:ok, state}, state}

      error ->
        {:reply, error, state}
    end
  end

  @impl true
  def handle_cast({:move, dx, dy}, state) do
    # 24px per arrow press — small enough to feel precise,
    # large enough to make the camera scroll visible.
    state = %{state | x: state.x + dx * 24.0, y: state.y + dy * 24.0}
    sync_aoi(state)
    PubSub.broadcast(L1j.PubSub, "world:pc_moves", {:pc_moved, state.id, state.x, state.y})
    {:noreply, state}
  end

  def handle_cast({:add_item, item}, state) do
    n = Map.get(item, :count, 1)

    {inv, _leftover} =
      case Inventory.add(state.inventory, item, n) do
        {:ok, inv, _leftover} -> {inv, n}
        {:error, _reason} -> {state.inventory, 0}
      end

    state = %{state | inventory: inv}
    sync_aoi(state)
    broadcast_inventory(state)

    PubSub.broadcast(
      L1j.PubSub,
      "world:item_pickup",
      {:item_pickup, state.id, item.id, n}
    )

    {:noreply, state}
  end

  def handle_cast({:gain_xp, amount}, state) do
    xp = (state.xp || 0) + amount

    # Level up in a loop in case a big XP grant crosses multiple thresholds.
    {level, xp} =
      Enum.reduce_while(1..50, {state.level || 1, xp}, fn _i, {lvl, xp_left} ->
        needed = L1jCore.LevelCurve.xp_to_next(lvl)

        if xp_left >= needed do
          {:cont, {lvl + 1, xp_left - needed}}
        else
          {:halt, {lvl, xp_left}}
        end
      end)

    state = %{state | xp: xp, level: level}
    sync_aoi(state)
    PubSub.broadcast(L1j.PubSub, "world:pc_xp", {:pc_xp, state.id, xp, level})
    {:noreply, state}
  end

  def handle_cast({:damage, amount}, state) do
    new_hp = max(0, state.hp - amount)
    state = %{state | hp: new_hp}
    sync_aoi(state)
    PubSub.broadcast(L1j.PubSub, "world:pc_damage", {:pc_damaged, state.id, new_hp})
    {:noreply, state}
  end

  def handle_cast({:target, target}, state) do
    state = %{state | target: target}
    {:noreply, state}
  end

  @impl true
  def terminate(_reason, state) do
    L1jCore.Persistence.save(state)
    Registry.unregister_pc(state.id)
    AOIGrid.delete(state.id)
    PubSub.broadcast(L1j.PubSub, "world:pc_leaves", {:pc_left, state.id})
    :ok
  end

  # PC strikes its current target once.
  defp do_attack(%{target: nil} = state), do: {nil, state}

  defp do_attack(state) do
    case AOIGrid.nearby(state.x, state.y) |> Enum.find(&(&1.id == state.target)) do
      nil ->
        # Target wandered off the grid; clear target.
        {nil, %{state | target: nil}}

      target ->
        attacker = %{
          attack_power: Inventory.attack_power(state.inventory) + (state.level || 1) * 2,
          damage_variance: 5
        }

        defender = %{
          hp: target.hp || 100,
          defense: target[:defense] || 0
        }

        {damage, _is_crit, new_hp, dead?} = Combat.resolve(attacker, defender)

        # Notify the NPC if it lives, or broadcast death.
        if dead? do
          if String.starts_with?(state.target, "pc_") do
            L1jCore.Character.damage(state.target, damage)
          else
            pid = Registry.lookup_npc(state.target)
            if pid, do: GenServer.cast(pid, {:damage, damage})
          end
        else
          # Non-lethal hit: route through Character.damage for PCs,
          # direct NPC cast for NPCs.
          if String.starts_with?(state.target, "pc_") do
            L1jCore.Character.damage(state.target, damage)
          else
            pid = Registry.lookup_npc(state.target)
            if pid, do: GenServer.cast(pid, {:damage, damage})
          end

          PubSub.broadcast(L1j.PubSub, "world:npc_damage", {:npc_damaged, state.target, new_hp})
        end

        {damage, %{state | target: if(dead?, do: nil, else: state.target)}}
    end
  end

  # Internals --------------------------------------------------------------

  defp sync_aoi(state) do
    AOIGrid.put(%{
      id: state.id,
      x: state.x,
      y: state.y,
      hp: state.hp,
      max_hp: state.max_hp,
      level: state.level,
      attack_power: Inventory.attack_power(state.inventory),
      defense: Inventory.defense(state.inventory)
    })
  end

  defp broadcast_spawn(state) do
    PubSub.broadcast(L1j.PubSub, "world:pc_joins", {:pc_joined, snapshot(state)})
  end

  defp broadcast_inventory(state) do
    PubSub.broadcast(L1j.PubSub, "world:pc_inventory", {:pc_inventory, state.id, state.inventory})
  end

  defp snapshot(state) do
    %{
      id: state.id,
      name: state.name,
      x: state.x,
      y: state.y,
      hp: state.hp,
      max_hp: state.max_hp,
      mp: state.mp,
      max_mp: state.max_mp,
      level: state.level,
      target: state.target,
      inventory: state.inventory
    }
  end
end
