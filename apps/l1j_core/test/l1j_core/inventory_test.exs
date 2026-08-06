defmodule L1jCore.InventoryTest do
  use ExUnit.Case, async: true

  alias L1jCore.Inventory

  test "new/0 creates all default slots" do
    inv = Inventory.new()
    assert length(inv) == 13
    assert Enum.all?(inv, &(&1.id == nil))
  end

  test "equip/2 places an item in the right slot" do
    {:ok, inv} =
      Inventory.equip(Inventory.new(), %{
        id: "sword_1",
        name: "Iron Sword",
        count: 1,
        slot: :weapon,
        attack_power: 8
      })

    weapon = Inventory.get(inv, :weapon)
    assert weapon.id == "sword_1"
    assert weapon.attack_power == 8
  end

  test "equip/2 rejects invalid slot" do
    inv = Inventory.new()

    assert {:error, :invalid_slot} =
             Inventory.equip(inv, %{id: "x", name: "x", count: 1, slot: :nope})
  end

  test "attack_power sums weapon/amulet/ring" do
    base = Inventory.new()

    {:ok, inv1} =
      Inventory.equip(base, %{
        id: "sword",
        name: "Sword",
        count: 1,
        slot: :weapon,
        attack_power: 10
      })

    {:ok, inv2} =
      Inventory.equip(inv1, %{id: "ring", name: "Ring", count: 1, slot: :ring, attack_power: 3})

    assert Inventory.attack_power(inv2) == 13
  end

  test "defense sums head/body/shield/belt" do
    base = Inventory.new()

    {:ok, inv1} =
      Inventory.equip(base, %{id: "helm", name: "Helm", count: 1, slot: :head, defense: 4})

    {:ok, inv2} =
      Inventory.equip(inv1, %{id: "shield", name: "Shield", count: 1, slot: :shield, defense: 6})

    assert Inventory.defense(inv2) == 10
  end

  test "unequip clears the slot" do
    {:ok, inv1} =
      Inventory.equip(Inventory.new(), %{id: "sword", name: "Sword", count: 1, slot: :weapon})

    {:ok, inv2} = Inventory.unequip(inv1, :weapon)

    assert is_nil(Inventory.get(inv2, :weapon).id)
  end

  test "slot_names/0 lists every default slot" do
    names = Inventory.slot_names()
    assert :head in names
    assert :body in names
    assert :weapon in names
    assert :shield in names
    assert :amulet in names
    assert :ring in names
    assert :belt in names
    assert :bag_1 in names
    assert :bag_6 in names
    assert length(names) == 13
  end
end
