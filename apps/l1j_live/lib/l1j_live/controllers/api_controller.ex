defmodule L1jLive.ApiController do
  @moduledoc """
  JSON API used as a fallback channel for environments where
  Phoenix.LiveView's auto-channel does not attach (e.g., some
  headless browser setups without residential proxies).

  POST /api/move with `{"x": ..., "y": ...}` returns 204.
  This is intentionally fire-and-forget — the client draws optimistically.
  """

  use L1jLive, :controller

  def move(conn, %{"x" => x, "y" => y}) when is_number(x) and is_number(y) do
    # In a real game we'd persist position to ETS/DB and broadcast to
    # all viewers in the zone. For now we publish on `world:moves`.
    Phoenix.PubSub.broadcast(L1j.PubSub, "world:moves", {:fallback_move, x, y})

    conn
    |> put_resp_header("access-control-allow-origin", "*")
    |> send_resp(204, "")
  end

  def move(conn, _params) do
    send_resp(conn, 400, "")
  end
end
