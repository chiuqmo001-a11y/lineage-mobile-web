defmodule L1jLive.SessionTest do
  @moduledoc """
  Coverage for the router-stage session callback that mints and
  reuses the `character_id` cookie.

  We invoke `L1jLive.Session.build/1` directly with a Plug.Conn
  so we don't need to spin up the LiveView stack — the cookie
  contract is fully described by the function's return value.
  """

  use ExUnit.Case, async: true

  alias L1jLive.Session
  alias Plug.Test

  test "fresh session mints a new pc_<8hex> id" do
    conn = Test.conn(:get, "/") |> Test.init_test_session(%{})
    session = Session.build(conn)

    assert is_binary(session["character_id"])
    assert session["character_id"] =~ ~r/^pc_[0-9a-f]{8}$/
  end

  test "existing session reuses the id verbatim" do
    conn =
      Test.conn(:get, "/")
      |> Test.init_test_session(%{"character_id" => "pc_existing_test"})

    session = Session.build(conn)
    assert session["character_id"] == "pc_existing_test"
  end

  test "two cold calls mint different ids (collision is rare enough to ignore)" do
    conn_a = Test.conn(:get, "/") |> Test.init_test_session(%{})
    conn_b = Test.conn(:get, "/") |> Test.init_test_session(%{})

    a = Session.build(conn_a)["character_id"]
    b = Session.build(conn_b)["character_id"]

    assert a =~ ~r/^pc_[0-9a-f]{8}$/
    assert b =~ ~r/^pc_[0-9a-f]{8}$/
    assert a != b
  end

  test "cold call followed by warm call reuses the just-minted id" do
    conn = Test.conn(:get, "/") |> Test.init_test_session(%{})
    cold = Session.build(conn)

    # The cold build mutates the conn via put_session. Re-seed a
    # fresh conn with the returned id so we exercise the warm
    # branch against the same id we just minted.
    warm_conn =
      Test.conn(:get, "/")
      |> Test.init_test_session(%{"character_id" => cold["character_id"]})

    warm = Session.build(warm_conn)
    assert warm["character_id"] == cold["character_id"]
  end
end
