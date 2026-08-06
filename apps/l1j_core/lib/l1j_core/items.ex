defmodule L1jCore.Items do
  @moduledoc """
  Item catalog.

  Two categories:
  - **Equipment** (slot-based, no count) — swords, armor, rings.
  - **Consumables** (stackable, used from any bag slot) —
    potions, scrolls, food.

  Consumable items have:
  - `kind: :consumable`
  - `stack_size: N` (max per stack)
  - `effect: %{...}` — describe what `Inventory.use/2` does.
  """

  @items %{
    # Equipment
    "iron_sword" => %{
      id: "iron_sword",
      kind: :equipment,
      name: "Iron Sword",
      count: 1,
      slot: :weapon,
      attack_power: 8
    },
    "leather_armor" => %{
      id: "leather_armor",
      kind: :equipment,
      name: "Leather Armor",
      count: 1,
      slot: :body,
      defense: 5
    },
    "wood_shield" => %{
      id: "wood_shield",
      kind: :equipment,
      name: "Wooden Shield",
      count: 1,
      slot: :shield,
      defense: 3
    },
    "minor_ring" => %{
      id: "minor_ring",
      kind: :equipment,
      name: "Ring of Minor Power",
      count: 1,
      slot: :ring,
      attack_power: 2
    },

    # Consumables
    "hp_potion_minor" => %{
      id: "hp_potion_minor",
      kind: :consumable,
      name: "Minor HP Potion",
      count: 1,
      stack_size: 99,
      slot: :bag_1,
      effect: %{type: :heal_hp, amount: 30}
    },
    "hp_potion_greater" => %{
      id: "hp_potion_greater",
      kind: :consumable,
      name: "Greater HP Potion",
      count: 1,
      stack_size: 99,
      slot: :bag_1,
      effect: %{type: :heal_hp, amount: 80}
    },
    "mp_potion" => %{
      id: "mp_potion",
      kind: :consumable,
      name: "MP Potion",
      count: 1,
      stack_size: 99,
      slot: :bag_2,
      effect: %{type: :heal_mp, amount: 20}
    },
    "antidote" => %{
      id: "antidote",
      kind: :consumable,
      name: "Antidote",
      count: 1,
      stack_size: 99,
      slot: :bag_2,
      effect: %{type: :cure_status, status: :poison}
    },
    "bread" => %{
      id: "bread",
      kind: :consumable,
      name: "Bread",
      count: 1,
      stack_size: 99,
      slot: :bag_3,
      effect: %{type: :heal_hp, amount: 10}
    },
    "town_scroll" => %{
      id: "town_scroll",
      kind: :consumable,
      name: "Town Scroll",
      count: 1,
      stack_size: 99,
      slot: :bag_3,
      effect: %{type: :teleport, target_zone: :town_center}
    },

    # Material / drop
    "slime_jelly" => %{
      id: "slime_jelly",
      kind: :material,
      name: "Slime Jelly",
      count: 1,
      stack_size: 99,
      slot: :bag_4
    },
    "orc_fang" => %{
      id: "orc_fang",
      kind: :material,
      name: "Orc Fang",
      count: 1,
      stack_size: 99,
      slot: :bag_4
    },
    "gold" => %{
      id: "gold",
      kind: :currency,
      name: "Gold Coin",
      count: 0,
      stack_size: 999_999,
      slot: :bag_5
    }
  }

  @doc "Fetch an item definition by id."
  def get(item_id), do: Map.fetch(@items, item_id)

  @doc "All items."
  def all, do: @items

  @doc "Items of a given kind."
  def by_kind(kind), do: Enum.filter(all(), fn {_id, item} -> item.kind == kind end)

  @doc "Equipment items only."
  def equipment, do: by_kind(:equipment)

  @doc "Consumable items only."
  def consumables, do: by_kind(:consumable)
end
