defmodule L1jLive.ApiControllerTest do
  use L1jLive.ConnCase, async: false

  describe "POST /api/move" do
    test "with valid x and y returns 204 and broadcasts", %{conn: conn} do
      Phoenix.PubSub.subscribe(L1j.PubSub, "world:moves")
      conn = post(conn, ~p"/api/move", %{x: 100, y: 200})
      assert conn.status == 204
      assert_received {:fallback_move, 100, 200}
    end

    test "with missing params returns 400", %{conn: conn} do
      conn = post(conn, ~p"/api/move", %{bogus: true})
      assert conn.status == 400
    end

    test "with non-numeric x returns 400", %{conn: conn} do
      conn = post(conn, ~p"/api/move", %{x: "not a number", y: 1})
      assert conn.status == 400
    end
  end
end
