defmodule L1jCore.World.Ticker do
  @moduledoc """
  Server-authoritative game loop.

  Two cadences:

  * 20 Hz (default 50 ms) — broadcasts `:world_tick` so LiveViews /
    Channels refresh their state.
  *  1 Hz (1000 ms) — invokes AI step on all live NPCs via the
    `L1jCore.NPCRegistry` (Registry dispatch).

  Both cadences use `Process.send_after(self(), :tick, ms)` so the
  ticker never blocks.

  Static data (map definitions, npc templates) is loaded once via
  `:persistent_term` in real deployments; we keep things trivial here.
  """

  use GenServer
  alias Phoenix.PubSub

  @default_tick_ms 50
  @default_npc_tick_ms 1000

  def start_link(_), do: GenServer.start_link(__MODULE__, %{}, name: __MODULE__)

  @impl true
  def init(_) do
    tick_ms = Application.get_env(:l1j_core, :tick_ms, @default_tick_ms)
    npc_tick_ms = Application.get_env(:l1j_core, :npc_tick_ms, @default_npc_tick_ms)
    schedule_tick(tick_ms)
    schedule_npc_tick(npc_tick_ms)
    {:ok, %{tick: 0, tick_ms: tick_ms, npc_tick_ms: npc_tick_ms, npc_ticks: 0}}
  end

  @impl true
  def handle_info(:tick, state) do
    state = %{state | tick: state.tick + 1}
    PubSub.broadcast(L1j.PubSub, "world:tick", {:world_tick, state.tick})
    schedule_tick(state.tick_ms)
    {:noreply, state}
  end

  def handle_info(:npc_tick, state) do
    state = %{state | npc_ticks: state.npc_ticks + 1}

    # Fan out one AI step to every registered NPC. Casts are async,
    # so this loop doesn't block even with thousands of NPCs.
    L1jCore.NPCRegistry
    |> Registry.select([{{:"$1", :_, :_}, [], [:"$1"]}])
    |> Enum.each(&L1jCore.NPC.step(&1, state.npc_tick_ms))

    schedule_npc_tick(state.npc_tick_ms)
    {:noreply, state}
  end

  defp schedule_tick(ms), do: Process.send_after(self(), :tick, ms)
  defp schedule_npc_tick(ms), do: Process.send_after(self(), :npc_tick, ms)
end
