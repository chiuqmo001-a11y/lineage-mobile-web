defmodule L1jCore.CombatTest do
  use ExUnit.Case, async: true

  alias L1jCore.Combat

  test "basic damage equals attack minus half defense" do
    {damage, _crit, new_hp, dead?} = Combat.resolve(%{attack_power: 10}, %{hp: 100, defense: 4})
    assert damage >= 8
    assert new_hp < 100
    refute dead?
  end

  test "minimum damage is 1 even against heavy defense" do
    {damage, _, _, _} = Combat.resolve(%{attack_power: 2}, %{hp: 50, defense: 100})
    assert damage >= 1
  end

  test "dead flag when hp drops to 0" do
    {_damage, _crit, new_hp, dead?} = Combat.resolve(%{attack_power: 1000}, %{hp: 5, defense: 0})
    assert new_hp == 0
    assert dead?
  end

  test "variance adds randomness within range" do
    damages =
      for _ <- 1..200 do
        {d, crit, _, _} =
          Combat.resolve(%{attack_power: 10, damage_variance: 5}, %{hp: 1000, defense: 0})

        if crit, do: div(d, 2), else: d
      end

    assert Enum.min(damages) >= 10
    assert Enum.max(damages) <= 15
  end

  test "npc_attack_pc integrates with AOIGrid entity" do
    npc = %{attack_power: 8, damage_variance: 4}
    pc = %{id: "pc_1", hp: 30, x: 100.0, y: 100.0, defense: 2}

    {damage, _crit, new_hp, dead?} = Combat.npc_attack_pc(npc, pc)
    assert damage >= 1
    assert new_hp <= 29
    refute dead?
  end
end
