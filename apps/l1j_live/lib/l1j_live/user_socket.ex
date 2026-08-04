defmodule L1jLive.UserSocket do
  @moduledoc """
  WebSocket entry for the game client.

  Channels:
    * `"game:zone:<zone_id>"` — high-frequency 20Hz tick stream.
      Falls back to LiveView for HUD/UI. See `L1jLive.GameChannel`.
  """

  use Phoenix.Socket

  channel("game:zone:*", L1jLive.GameChannel)

  @impl true
  def connect(_params, socket, _connect_info) do
    {:ok, socket}
  end

  @impl true
  def id(_socket), do: nil
end
