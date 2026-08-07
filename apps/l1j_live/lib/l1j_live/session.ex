defmodule L1jLive.Session do
  @moduledoc """
  Session helpers for the game LiveView.

  Loaded by the router's `live/4` `session:` callback so that
  `Plug.Conn.put_session/3` runs in the Plug stage — that is the
  only place Phoenix LiveView will actually persist a session
  change to the cookie. Mounting on a LiveView socket does not
  write to the cookie by itself.

  Returns a map that becomes the second argument to
  `L1jLive.GameLive.mount/3` (and any other LV that uses it).
  """

  alias Plug.Conn

  @doc """
  Builds the session map for `/game` LiveView.

  Generates a fresh 32-bit hex `character_id` on first visit and
  reuses the cookie one on subsequent visits. The new id is also
  written back via `put_session` so the next request sees it.
  """
  def build(%Conn{} = conn) do
    conn = Conn.fetch_session(conn)

    id =
      case Conn.get_session(conn, "character_id") do
        nil -> mint_character_id()
        existing when is_binary(existing) -> existing
      end

    # The map returned to Phoenix LiveView is what becomes the
    # `session` arg in mount/3. The put_session side-effect is what
    # actually persists the cookie; we don't need the new conn.
    _conn = Conn.put_session(conn, "character_id", id)
    %{"character_id" => id}
  end

  # 32-bit hex (4.29B space) — birthday-paradox collisions are
  # well beyond any local dev demo, so no retry is needed.
  defp mint_character_id do
    "pc_" <>
      (:rand.uniform(0xFFFFFFFF)
       |> Integer.to_string(16)
       |> String.downcase()
       |> String.pad_leading(8, "0"))
  end
end
