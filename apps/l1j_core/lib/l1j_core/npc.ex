defmodule L1jCore.NPC do
  @moduledoc """
  GenServer-based NPC / mob process.

  Each NPC is a lightweight Elixir process holding state
  (position, hp, target, behavior state, …). The world ticker
  invokes `step/2` on a cadence appropriate to the NPC's
  `tick_rate_ms`.

  Behaviors are intentionally tiny here — just enough to demonstrate
  integration with the AOI Grid and PubSub broadcast. The full AI
  FSM (idle → patrol → aggro → combat → flee) lands in a later
  milestone.
  """

  use GenServer

  alias Phoenix.PubSub

  require Logger

  defstruct [
    :id,
    :name,
    :x,
    :y,
    :hp,
    :max_hp,
    :tick_rate_ms,
    :ai_state,
    :target
  ]

  @default_ai_state :idle
  @default_tick_rate 1000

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
    pid = L1jCore.World.Registry.lookup_npc(id)
    if pid, do: GenServer.call(pid, :snapshot), else: nil
  end

  def step(id, delta_ms \\ 0) do
    pid = L1jCore.World.Registry.lookup_npc(id)
    if pid, do: GenServer.cast(pid, {:step, delta_ms})
  end

  defp via(id), do: {:via, Registry, {L1jCore.NPCRegistry, id}}

  # GenServer --------------------------------------------------------------

  @impl true
  def init(opts) do
    state = %__MODULE__{
      id: Keyword.fetch!(opts, :id),
      name: Keyword.get(opts, :name, "mob"),
      x: Keyword.get(opts, :x, 100),
      y: Keyword.get(opts, :y, 100),
      hp: Keyword.get(opts, :hp, 50),
      max_hp: Keyword.get(opts, :max_hp, 50),
      tick_rate_ms: Keyword.get(opts, :tick_rate_ms, @default_tick_rate),
      ai_state: @default_ai_state,
      target: nil
    }

    L1jCore.World.Registry.register_npc(state.id, self())
    L1jCore.World.AOIGrid.put(%{id: state.id, x: state.x, y: state.y, hp: state.hp})

    {:ok, state}
  end

  @impl true
  def handle_call(:snapshot, _from, state), do: {:reply, state, state}

  @impl true
  def handle_cast({:step, _delta_ms}, %{ai_state: :idle} = state) do
    # Cheap idle: small random jitter so the mob doesn't look frozen.
    dx = :rand.uniform(3) - 2
    dy = :rand.uniform(3) - 2
    state = move(state, dx, dy)
    broadcast_position(state)
    {:noreply, state}
  end

  def handle_cast({:step, _delta_ms}, state) do
    # Other states fall through to idle for now.
    handle_cast({:step, 0}, %{state | ai_state: :idle})
  end

  @impl true
  def terminate(_reason, state) do
    L1jCore.World.Registry.unregister_npc(state.id)
    L1jCore.World.AOIGrid.delete(state.id)
    :ok
  end

  # Internals --------------------------------------------------------------

  defp move(state, dx, dy) do
    %{state | x: state.x + dx * 1.0, y: state.y + dy * 1.0}
  end

  defp broadcast_position(state) do
    L1jCore.World.AOIGrid.put(%{id: state.id, x: state.x, y: state.y, hp: state.hp})
    PubSub.broadcast(L1j.PubSub, "world:npc_moves", {:npc_moved, state.id, state.x, state.y})
  end
end
