defmodule L1jCore.LevelCurveTest do
  use ExUnit.Case, async: true

  alias L1jCore.LevelCurve

  test "xp_to_next/1 grows monotonically" do
    curve = for l <- 1..20, do: LevelCurve.xp_to_next(l)
    assert curve == Enum.sort(curve)
    assert List.last(curve) > hd(curve)
  end

  test "xp_to_next/1 at level 1 is ~50" do
    assert LevelCurve.xp_to_next(1) == 50
  end

  test "cumulative/1 sums the per-level XP" do
    # xp_to_next(1) = 50, (2) = 101, (3) = 152
    assert LevelCurve.cumulative(4) == 303
  end

  test "stats_for_level/1 scales linearly" do
    s1 = LevelCurve.stats_for_level(1)
    s5 = LevelCurve.stats_for_level(5)

    assert s1.max_hp == 50
    assert s5.max_hp == 90
    assert s5.attack_power > s1.attack_power
    assert s5.defense > s1.defense
  end
end
