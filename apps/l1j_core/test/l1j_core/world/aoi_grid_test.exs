defmodule L1jCore.World.AOIGridTest do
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

  test "cell_of classifies by floor(x/cell_size)" do
    assert {0, 0} == AOIGrid.cell_of(0, 0)
    assert {0, 0} == AOIGrid.cell_of(31, 31)
    assert {1, 0} == AOIGrid.cell_of(32, 31)
    assert {2, 3} == AOIGrid.cell_of(64, 96)
  end

  test "put then nearby returns same cell entities" do
    AOIGrid.put(%{id: "a", x: 5, y: 5})
    AOIGrid.put(%{id: "b", x: 10, y: 10})
    ids = AOIGrid.nearby(0, 0) |> Enum.map(& &1.id) |> Enum.sort()
    assert ids == ["a", "b"]
  end

  test "nearby returns own + 8 adjacent cells" do
    AOIGrid.put(%{id: "center", x: 16, y: 16})
    AOIGrid.put(%{id: "right", x: 48, y: 16})
    AOIGrid.put(%{id: "far", x: 1000, y: 1000})

    ids = AOIGrid.nearby(16, 16) |> Enum.map(& &1.id) |> Enum.sort()
    assert ids == ["center", "right"]
  end

  test "delete removes an entity" do
    AOIGrid.put(%{id: "a", x: 5, y: 5})
    assert AOIGrid.nearby(0, 0) |> Enum.map(& &1.id) == ["a"]
    AOIGrid.delete("a")
    assert AOIGrid.nearby(0, 0) == []
  end

  test "put updates existing entity position" do
    AOIGrid.put(%{id: "a", x: 5, y: 5, hp: 100})
    AOIGrid.put(%{id: "a", x: 5, y: 5, hp: 80})
    [%{hp: 80}] = AOIGrid.nearby(0, 0)
  end
end
