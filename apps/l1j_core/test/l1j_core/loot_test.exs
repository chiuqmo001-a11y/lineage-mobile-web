defmodule L1jCore.LootTest do
  use ExUnit.Case, async: true

  alias L1jCore.Loot

  test "drops_for/1 returns entries for known NPC" do
    assert length(Loot.drops_for("slime_green")) == 2
    assert length(Loot.drops_for("dragon_boss")) == 3
  end

  test "drops_for/1 returns empty list for unknown NPC" do
    assert Loot.drops_for("nonexistent_npc_xyz") == []
  end

  test "roll_deterministic/2 produces drops proportional to n" do
    drops = Loot.roll_deterministic("slime_green", 3)
    assert drops == [{"slime_jelly", 3}, {"hp_potion_minor", 3}]
  end

  test "roll/1 returns drops that match the table" do
    # Run 200 rolls and check at least one slime_jelly comes out
    # (chance 0.6 * 200 trials = expected 120 successes).
    results =
      for _ <- 1..200 do
        Loot.roll("slime_green")
      end

    successful_rolls =
      Enum.count(results, fn drops ->
        Map.has_key?(Map.new(drops), "slime_jelly")
      end)

    assert successful_rolls > 50,
           "expected >50 slime_jelly drops in 200 rolls, got #{successful_rolls}"
  end
end
