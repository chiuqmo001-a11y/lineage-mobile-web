defmodule L1jCore.Items do
  @moduledoc """
  Test fixtures: starter items for unit tests and the demo.
  """

  @items %{
    "iron_sword" => %{
      id: "iron_sword",
      name: "Iron Sword",
      count: 1,
      slot: :weapon,
      attack_power: 8
    },
    "leather_armor" => %{
      id: "leather_armor",
      name: "Leather Armor",
      count: 1,
      slot: :body,
      defense: 5
    },
    "wood_shield" => %{
      id: "wood_shield",
      name: "Wooden Shield",
      count: 1,
      slot: :shield,
      defense: 3
    },
    "minor_ring" => %{
      id: "minor_ring",
      name: "Ring of Minor Power",
      count: 1,
      slot: :ring,
      attack_power: 2
    }
  }

  def get(item_id), do: Map.fetch(@items, item_id)
  def all, do: @items
end
