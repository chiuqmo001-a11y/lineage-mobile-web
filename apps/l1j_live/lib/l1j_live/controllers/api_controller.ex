defmodule L1jLive.ApiController do
  @moduledoc """
  JSON API used as a fallback channel for environments where
  Phoenix.LiveView's auto-channel does not attach (e.g., some
  headless browser setups without residential proxies).

  POST /api/move with `{"id": "...", "dx": ..., "dy": ...}` returns 204.
  Internally we route the call through `L1jCore.Character.move/3`
  so the change is broadcast on `world:pc_moves` exactly like a
  key_move event would — meaning remote viewers see the player
  move in real time even when the local client can only post
  JSON (no WebSocket).
  """

  use L1jLive, :controller

  def move(conn, %{"id" => id, "dx" => dx, "dy" => dy})
      when is_binary(id) and is_number(dx) and is_number(dy) do
    L1jCore.Character.move(id, dx, dy)
    conn |> put_resp_header("access-control-allow-origin", "*") |> send_resp(204, "")
  end

  # Backwards-compatible absolute-coord path: when no id is sent,
  # broadcast the new coord as a generic fallback_move. This still
  # lets the server log what's happening even if the player struct
  # can't be looked up.
  def move(conn, %{"x" => x, "y" => y}) when is_number(x) and is_number(y) do
    Phoenix.PubSub.broadcast(L1j.PubSub, "world:moves", {:fallback_move, x, y})

    conn
    |> put_resp_header("access-control-allow-origin", "*")
    |> send_resp(204, "")
  end

  def move(conn, _params) do
    send_resp(conn, 400, "")
  end
end
