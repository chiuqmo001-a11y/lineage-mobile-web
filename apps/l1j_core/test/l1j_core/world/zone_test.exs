defmodule L1jCore.World.ZoneTest do
  use ExUnit.Case, async: true

  alias L1jCore.World.Zone

  test "centre/1 returns the middle of the rectangle" do
    z = %Zone{id: :a, name: "A", x: 100, y: 200, w: 50, h: 50}
    assert {125, 225} == Zone.centre(z)
  end

  test "contains?/3 returns true inside, false outside" do
    z = %Zone{id: :a, name: "A", x: 100, y: 200, w: 50, h: 50}

    assert Zone.contains?(z, 100, 200)
    assert Zone.contains?(z, 149, 249)
    refute Zone.contains?(z, 50, 200)
    refute Zone.contains?(z, 100, 300)
    refute Zone.contains?(z, 150, 250)
  end

  test "safe?/1 and pvp?/1 return flags" do
    safe = %Zone{id: :a, name: "A", x: 0, y: 0, w: 10, h: 10, safe: true}
    pvp = %Zone{id: :b, name: "B", x: 0, y: 0, w: 10, h: 10, pvp: true}

    assert Zone.safe?(safe)
    refute Zone.pvp?(safe)
    refute Zone.safe?(pvp)
    assert Zone.pvp?(pvp)
  end

  test "level_allowed?/2 honours min and max bounds" do
    z = %Zone{id: :a, name: "A", x: 0, y: 0, w: 10, h: 10, min_level: 5, max_level: 10}

    refute Zone.level_allowed?(z, 4)
    assert Zone.level_allowed?(z, 5)
    assert Zone.level_allowed?(z, 10)
    refute Zone.level_allowed?(z, 11)

    inf = %Zone{z | max_level: :infinity}
    assert Zone.level_allowed?(inf, 99)
    assert Zone.level_allowed?(inf, 1_000_000)
  end
end
