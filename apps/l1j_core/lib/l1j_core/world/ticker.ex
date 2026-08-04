defmodule L1jCore.World.Ticker do
  @moduledoc """
  Server-authoritative game loop.

  Runs at the configured tick rate (default 20 Hz) and broadcasts a
  `:world_tick` event to `L1j.PubSub` so subscribed LiveViews / Channels
  can refresh their state. All zone state mutations are eventually
  driven by this ticker.
  """

  use GenServer
  alias Phoenix.PubSub

  @default_tick_ms 50

  def start_link(_), do: GenServer.start_link(__MODULE__, %{}, name: __MODULE__)

  @impl true
  def init(_) do
    tick_ms = Application.get_env(:l1j_core, :tick_ms, @default_tick_ms)
    schedule_tick(tick_ms)
    {:ok, %{tick: 0, tick_ms: tick_ms}}
  end

  @impl true
  def handle_info(:tick, state) do
    state = %{state | tick: state.tick + 1}

    PubSub.broadcast(L1j.PubSub, "world:tick", {:world_tick, state.tick})

    schedule_tick(state.tick_ms)
    {:noreply, state}
  end

  defp schedule_tick(ms), do: Process.send_after(self(), :tick, ms)
end
