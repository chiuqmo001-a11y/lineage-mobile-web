defmodule L1jCore.World.TickerTest do
  use ExUnit.Case, async: false

  alias L1jCore.World.Ticker

  setup do
    {:ok, _} = ensure_started(Ticker)
    Phoenix.PubSub.subscribe(L1j.PubSub, "world:tick")
    :ok
  end

  defp ensure_started(Ticker) do
    case Process.whereis(Ticker) do
      nil -> Ticker.start_link([])
      pid -> {:ok, pid}
    end
  end

  test "publishes a world tick to subscribers" do
    assert_receive {:world_tick, n}, 200
    assert is_integer(n)
  end

  test "ticks increment" do
    assert_receive {:world_tick, n1}, 200
    assert_receive {:world_tick, n2}, 200
    assert n2 > n1
  end
end
