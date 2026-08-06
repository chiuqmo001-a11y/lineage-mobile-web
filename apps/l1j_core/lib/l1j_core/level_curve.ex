defmodule L1jCore.LevelCurve do
  @moduledoc """
  Experience-point → level curve.

  Classic Lineage 1 used a polynomial: `xp_to_next(lvl) = lvl * 50`.
  We round that off and add a small per-level variance.

  Required XP for a character to advance from level `l` to `l + 1`.
  """

  @doc "XP needed to reach `level + 1` from `level`."
  @spec xp_to_next(non_neg_integer()) :: non_neg_integer()
  def xp_to_next(level) when level >= 1 do
    base = level * 50
    bonus = div(level * level, 4)
    base + bonus
  end

  def xp_to_next(_), do: 0

  @doc "Total cumulative XP needed to reach `level` from 1."
  @spec cumulative(non_neg_integer()) :: non_neg_integer()
  def cumulative(level) when level >= 1 do
    Enum.reduce(1..(level - 1), 0, fn l, acc -> acc + xp_to_next(l) end)
  end

  @doc "Stat increments per level-up. Tuned for an even curve."
  def stats_for_level(level) do
    %{
      max_hp: 50 + (level - 1) * 10,
      max_mp: 20 + (level - 1) * 5,
      attack_power: 5 + (level - 1) * 2,
      defense: 2 + (level - 1)
    }
  end
end
