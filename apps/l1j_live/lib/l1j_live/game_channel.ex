defmodule L1jLive.GameChannel do
  @moduledoc """
  High-frequency channel for raw game ticks.

  Use this for `push_event`/`:tick` style hot-path messages instead of
  LiveView `handle_info`. Subscribes to `L1j.PubSub` `"world:tick"` and
  re-broadcasts only the deltas.

  LiveView alone is fine for HUD/UI; the channel is the escape hatch
  when the server needs to push 60Hz.
  """

  use Phoenix.Channel
  alias Phoenix.PubSub

  @impl true
  def join("game:zone:" <> _zone_id, _params, socket) do
    PubSub.subscribe(L1j.PubSub, "world:tick")
    {:ok, socket}
  end

  @impl true
  def handle_info({:world_tick, n}, socket) do
    push(socket, "tick", %{n: n})
    {:noreply, socket}
  end
end
