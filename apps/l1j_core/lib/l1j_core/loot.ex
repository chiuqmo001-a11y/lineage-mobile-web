defmodule L1jCore.Loot do
  @moduledoc """
  NPC drop tables.

  Each NPC id maps to a list of `(item_id, weight)` pairs. When
  the NPC dies, the Loot module rolls once per entry using
  `:rand.uniform/1`. The result is a list of item ids the NPC
  drops (with possible duplicates if you want stacks).

  Examples:

      iex> L1j.roll_drops("slime_green")
      ["slime_jelly"]
  """

  @type drop :: %{required(:item_id) => String.t(), required(:chance) => float()}

  # Drop tables: per-NPC id, a list of drop entries.
  # Each entry is %{item_id: "...", chance: 0..1, min: N, max: M}.
  @tables %{
    "slime_green" => [
      %{item_id: "slime_jelly", chance: 0.6, min: 1, max: 2},
      %{item_id: "hp_potion_minor", chance: 0.15, min: 1, max: 1}
    ],
    "slime_red" => [
      %{item_id: "slime_jelly", chance: 0.7, min: 1, max: 3},
      %{item_id: "hp_potion_minor", chance: 0.2, min: 1, max: 1}
    ],
    "rat" => [
      %{item_id: "slime_jelly", chance: 0.4, min: 1, max: 1}
    ],
    "spider" => [
      %{item_id: "slime_jelly", chance: 0.5, min: 1, max: 2},
      %{item_id: "antidote", chance: 0.1, min: 1, max: 1}
    ],
    "goblin" => [
      %{item_id: "slime_jelly", chance: 0.7, min: 1, max: 2},
      %{item_id: "bread", chance: 0.2, min: 1, max: 1}
    ],
    "wolf" => [
      %{item_id: "slime_jelly", chance: 0.6, min: 1, max: 2},
      %{item_id: "hp_potion_minor", chance: 0.2, min: 1, max: 1}
    ],
    "orc_warrior" => [
      %{item_id: "orc_fang", chance: 0.85, min: 1, max: 2},
      %{item_id: "hp_potion_greater", chance: 0.3, min: 1, max: 1},
      %{item_id: "iron_sword", chance: 0.05, min: 1, max: 1}
    ],
    "troll" => [
      %{item_id: "orc_fang", chance: 0.7, min: 1, max: 3},
      %{item_id: "mp_potion", chance: 0.4, min: 1, max: 1}
    ],
    "skeleton" => [
      %{item_id: "orc_fang", chance: 0.8, min: 1, max: 2},
      %{item_id: "hp_potion_greater", chance: 0.4, min: 1, max: 1},
      %{item_id: "town_scroll", chance: 0.02, min: 1, max: 1}
    ],
    "lizardman" => [
      %{item_id: "orc_fang", chance: 0.9, min: 1, max: 3},
      %{item_id: "mp_potion", chance: 0.4, min: 1, max: 1}
    ],
    "dragon_fledgling" => [
      %{item_id: "slime_jelly", chance: 1.0, min: 2, max: 5},
      %{item_id: "hp_potion_greater", chance: 0.7, min: 1, max: 2},
      %{item_id: "town_scroll", chance: 0.1, min: 1, max: 1}
    ],
    "dragon_boss" => [
      %{item_id: "slime_jelly", chance: 1.0, min: 5, max: 10},
      %{item_id: "hp_potion_greater", chance: 1.0, min: 3, max: 5},
      %{item_id: "town_scroll", chance: 0.5, min: 1, max: 2}
    ]
  }

  @doc "All drops for a given NPC id (or empty list)."
  def drops_for(npc_id), do: Map.get(@tables, npc_id, [])

  @doc "Roll once. Returns a list of `{item_id, count}` pairs the NPC drops."
  @spec roll(String.t()) :: [{String.t(), non_neg_integer()}]
  def roll(npc_id) do
    drops_for(npc_id)
    |> Enum.flat_map(fn entry ->
      if :rand.uniform() <= entry.chance do
        n = entry.min + :rand.uniform(max(1, entry.max - entry.min + 1)) - 1
        [{entry.item_id, n}]
      else
        []
      end
    end)
  end

  @doc "Like roll/1 but always returns drops (for deterministic testing)."
  @spec roll_deterministic(String.t(), non_neg_integer()) :: [{String.t(), non_neg_integer()}]
  def roll_deterministic(npc_id, n) do
    drops_for(npc_id)
    |> Enum.flat_map(fn entry -> [{entry.item_id, entry.min * n}] end)
  end
end
