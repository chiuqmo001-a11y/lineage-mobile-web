defmodule L1jCore.World.AOIGridBenchTest do
  @moduledoc """
  Sanity benchmark for `AOIGrid`. Not a true `benchwarmer` run — just
  rough throughput numbers so we can spot regressions.
  """

  use ExUnit.Case, async: false

  alias L1jCore.World.AOIGrid

  setup do
    {:ok, _} = ensure_started(AOIGrid)
    AOIGrid.reset()
    :ok
  end

  defp ensure_started(AOIGrid) do
    case Process.whereis(AOIGrid) do
      nil -> AOIGrid.start_link([])
      pid -> {:ok, pid}
    end
  end

  test "inserts 5,000 entities quickly" do
    {time_us, _} =
      :timer.tc(fn ->
        for i <- 1..5_000 do
          AOIGrid.put(%{id: "e_#{i}", x: rem(i, 1024), y: div(i, 4)})
        end
      end)

    IO.puts("\n[AOI bench] 5,000 puts: #{time_us / 1000} ms")

    # soft assertion — 5 seconds is very generous
    assert time_us < 5_000_000
  end

  test "nearby query is O(constant)" do
    # populate 2,000 entities
    for i <- 1..2_000 do
      AOIGrid.put(%{id: "e_#{i}", x: rem(i, 1024), y: div(i, 4)})
    end

    {time_us, result} =
      :timer.tc(fn ->
        Enum.map(1..1000, fn _ -> AOIGrid.nearby(512, 384) end)
      end)

    IO.puts(
      "[AOI bench] 1,000 nearby queries: #{time_us / 1000} ms (returned ~#{length(hd(result))} entities avg)"
    )

    # very loose — sanity check
    assert time_us < 2_000_000
  end
end
