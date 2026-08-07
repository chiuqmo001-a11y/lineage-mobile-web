defmodule L1jCore.NPC do
  @moduledoc """
  GenServer-based NPC / mob process.

  Each NPC is a lightweight Elixir process holding state
  (position, hp, target, behavior state, …). The world ticker
  invokes `step/2` on a 1 Hz cadence (configurable per NPC).

  Behavior is delegated to `L1jCore.NPC.AI` which returns the next
  FSM state plus a list of events. The NPC then mutates state and
  emits PubSub broadcasts.

  Combat: when AI emits an `:attack` event, the NPC looks up the
  target in the AOI Grid, computes damage via `L1jCore.Combat`,
  and routes the result to either `L1jCore.Character.damage/2`
  (if target id starts with `"pc_"`) or a generic npc_damage
  PubSub broadcast.
  """

  use GenServer

  alias L1jCore.NPC.AI
  alias L1jCore.World.AOIGrid
  alias L1jCore.World.Registry
  alias Phoenix.PubSub

  require Logger

  @type id :: String.t()
  @type ai_state :: :idle | :patrol | :aggro | :combat | :flee | :dead
  @type event ::
          {:broadcast, atom(), term()}
          | {:transition, ai_state()}
          | {:target, id() | nil}
          | {:attack, id(), id(), non_neg_integer()}
          | {:regen, non_neg_integer()}

  @type t :: %__MODULE__{
          id: id(),
          name: String.t(),
          x: float(),
          y: float(),
          hp: non_neg_integer(),
          max_hp: non_neg_integer(),
          speed: float(),
          tick_rate_ms: pos_integer(),
          ai_state: ai_state(),
          target: id() | nil,
          patrol_home_x: float() | nil,
          patrol_home_y: float() | nil,
          patrol_dx: float(),
          patrol_dy: float(),
          patrol_radius: float()
        }

  defstruct [
    :id,
    :name,
    :x,
    :y,
    :hp,
    :max_hp,
    :speed,
    :tick_rate_ms,
    :ai_state,
    :target,
    :patrol_home_x,
    :patrol_home_y,
    :patrol_dx,
    :patrol_dy,
    :patrol_radius,
    :attack_power,
    :defense,
    :xp_reward,
    :color,
    :aggro_radius,
    :zone
  ]

  @default_ai_state :idle
  @default_tick_rate 1000
  @default_speed 4.0

  # ─── API ──────────────────────────────────────────────────────────────────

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
    pid = Registry.lookup_npc(id)

    if pid, do: GenServer.call(pid, :snapshot), else: nil
  end

  def step(id, delta_ms \\ 0) do
    pid = Registry.lookup_npc(id)

    if pid, do: GenServer.cast(pid, {:step, delta_ms})
  end

  def damage(id, amount) do
    pid = Registry.lookup_npc(id)

    if pid, do: GenServer.cast(pid, {:damage, amount})
  end

  defp via(id), do: {:via, Elixir.Registry, {L1jCore.NPCRegistry, id}}

  # ─── GenServer ─────────────────────────────────────────────────────────────

  @impl true
  def init(opts) do
    hp = Keyword.get(opts, :hp, 50)

    state = %__MODULE__{
      id: Keyword.fetch!(opts, :id),
      name: Keyword.get(opts, :name, "mob"),
      x: Keyword.get(opts, :x, 100) * 1.0,
      y: Keyword.get(opts, :y, 100) * 1.0,
      hp: hp,
      max_hp: Keyword.get(opts, :max_hp, hp),
      speed: Keyword.get(opts, :speed, @default_speed),
      tick_rate_ms: Keyword.get(opts, :tick_rate_ms, @default_tick_rate),
      ai_state: @default_ai_state,
      target: nil,
      patrol_home_x: Keyword.get(opts, :patrol_home_x),
      patrol_home_y: Keyword.get(opts, :patrol_home_y),
      patrol_dx: 1.0,
      patrol_dy: 0.0,
      # Default 100.0 matches `L1jCore.NPC.AI.@patrol_radius` so the
      # patrol step works without the seeder having to pass it.
      patrol_radius: Keyword.get(opts, :patrol_radius, 100.0),
      attack_power: Keyword.get(opts, :attack_power, 10),
      defense: Keyword.get(opts, :defense, 5),
      xp_reward: Keyword.get(opts, :xp, 10),
      color: Keyword.get(opts, :color, "#9333ea"),
      aggro_radius: Keyword.get(opts, :aggro_radius, 200.0),
      zone: Keyword.get(opts, :zone)
    }

    state = %{
      state
      | patrol_home_x: state.patrol_home_x || state.x,
        patrol_home_y: state.patrol_home_y || state.y
    }

    Registry.register_npc(state.id, self())
    sync_aoi(state)

    {:ok, state}
  end

  @impl true
  def handle_call(:snapshot, _from, state), do: {:reply, state, state}

  @impl true
  def handle_cast({:step, delta_ms}, state) do
    if state.ai_state == :dead do
      {:noreply, state}
    else
      {next_state, dx, dy, events} = AI.step(state, delta_ms)

      state =
        state
        |> Map.update!(:x, &(&1 + dx))
        |> Map.update!(:y, &(&1 + dy))
        |> Map.put(:ai_state, next_state)
        |> apply_events(events)

      sync_aoi(state)
      PubSub.broadcast(L1j.PubSub, "world:npc_moves", {:npc_moved, state.id, state.x, state.y})

      case maybe_apply_attack(state, events) do
        :ok -> {:noreply, state}
        new_state when is_map(new_state) -> {:noreply, new_state}
      end
    end
  end

  def handle_cast({:damage, amount}, state) do
    if state.ai_state == :dead do
      {:noreply, state}
    else
      new_hp = max(0, state.hp - amount)
      state = %{state | hp: new_hp}

      PubSub.broadcast(L1j.PubSub, "world:npc_damage", {:npc_damaged, state.id, new_hp})

      state =
        if new_hp == 0 do
          drops = L1jCore.Loot.roll(state.id)
          xp_reward = state.xp_reward || 10

          PubSub.broadcast(
            L1j.PubSub,
            "world:npc_died",
            {:npc_died, state.id, state.x, state.y, drops, xp_reward}
          )

          %__MODULE__{state | ai_state: :dead}
        else
          state
        end

      {:noreply, state}
    end
  end

  @impl true
  def terminate(_reason, state) do
    Registry.unregister_npc(state.id)
    AOIGrid.delete(state.id)
    :ok
  end

  # ─── Internals ─────────────────────────────────────────────────────────────

  defp sync_aoi(state) do
    AOIGrid.put(%{
      id: state.id,
      x: state.x,
      y: state.y,
      hp: state.hp,
      defense: state.defense || 0,
      attack_power: state.attack_power || 0,
      color: state.color || "#f97316",
      name: state.name || "mob"
    })
  end

  defp apply_events(state, []), do: state

  defp apply_events(state, [{:transition, _new_state} | rest]) do
    apply_events(state, rest)
  end

  defp apply_events(state, [{:target, target} | rest]) do
    apply_events(%{state | target: target}, rest)
  end

  defp apply_events(state, [{:regen, max} | rest]) do
    apply_events(%{state | hp: max}, rest)
  end

  defp apply_events(state, [_other | rest]) do
    apply_events(state, rest)
  end

  # Route an `:attack` event into a damage broadcast. Returns
  # either `:ok` (no state change needed) or a new state map.
  defp maybe_apply_attack(state, events) do
    case find_attack_event(events) do
      {:attack, _npc_id, target_id, _damage} ->
        target = AOIGrid.nearby(state.x, state.y) |> Enum.find(&(&1.id == target_id))

        case target do
          nil -> :ok
          target -> route_attack(state, target_id, target)
        end

      nil ->
        :ok
    end
  end

  defp find_attack_event(events) do
    Enum.find(events, fn e -> match?({:attack, _, _, _}, e) end)
  end

  defp route_attack(state, target_id, target) do
    {dmg, _crit, _new_hp, _dead} =
      L1jCore.Combat.npc_attack_pc(
        %{
          attack_power: state.attack_power || 10,
          damage_variance: state.attack_power || 10
        },
        target
      )

    if String.starts_with?(target_id, "pc_") do
      L1jCore.Character.damage(target_id, dmg)
      :ok
    else
      PubSub.broadcast(
        L1j.PubSub,
        "world:npc_damage",
        {:npc_damaged, target_id, max(0, (target.hp || 100) - dmg)}
      )

      :ok
    end
  end
end
