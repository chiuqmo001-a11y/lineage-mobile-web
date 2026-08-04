defmodule L1jCore.Combat do
  @moduledoc """
  Pure functions for combat resolution.

  No state lives here — given an attacker and a defender (with hp,
  defense, attack_power), compute damage and the resulting hp.

  Damage formula (placeholder):

      dmg = max(1, attacker.attack_power - defender.defense / 2)
            + random(0..attacker.damage_variance)

  Critical hit: 10% chance, 2× damage.
  """

  @critical_chance 0.1
  @critical_multiplier 2.0

  @doc """
  Compute damage and resulting defender hp.

  Returns `{damage, is_critical?, new_hp, dead?}`.
  """
  @spec resolve(map(), map()) :: {non_neg_integer(), boolean(), non_neg_integer(), boolean()}
  def resolve(attacker, defender) do
    base = max(1, attacker.attack_power - div(defender.defense, 2))
    variance = if attacker[:damage_variance], do: :rand.uniform(attacker.damage_variance), else: 0
    raw = base + variance

    is_crit = :rand.uniform() < @critical_chance
    damage = if is_crit, do: round(raw * @critical_multiplier), else: raw

    new_hp = max(0, defender.hp - damage)
    dead? = new_hp == 0

    {damage, is_crit, new_hp, dead?}
  end

  @doc """
  Compute damage for an NPC attacking a PC using attacker stats from
  the NPC's combat event. PC's defense comes from the AOIGrid entity
  record.
  """
  @spec npc_attack_pc(map(), map()) ::
          {non_neg_integer(), boolean(), non_neg_integer(), boolean()}
  def npc_attack_pc(npc_attacker, pc_entity) do
    attacker = %{
      attack_power: npc_attacker[:attack_power] || 5,
      damage_variance: npc_attacker[:damage_variance] || 3
    }

    defender = %{
      hp: pc_entity.hp,
      defense: pc_entity[:defense] || 0
    }

    resolve(attacker, defender)
  end
end
