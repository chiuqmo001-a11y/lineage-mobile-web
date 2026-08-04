defmodule L1jCore.InventoryTest do
  use ExUnit.Case, async: true

  alias L1jCore.Inventory

  defp ok({:ok, inv}), do: inv
  defp ok({:error, reason}), do: raise("expected :ok, got #{inspect(reason)}")

  test "new/0 creates all default slots" do
    inv = Inventory.new()
    assert length(inv) == 13
    assert Enum.all?(inv, &(&1.id == nil))
  end

  test "equip/2 places an item in the right slot" do
    inv =
      Inventory.new()
      |> then(
        &ok(
          Inventory.equip(&1, %{
            id: "sword_1",
            name: "Iron Sword",
            count: 1,
            slot: :weapon,
            attack_power: 8
          })
        )
      )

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
    inv =
      Inventory.new()
      |> then(
        &ok(
          Inventory.equip(&1, %{
            id: "sword",
            name: "Sword",
            count: 1,
            slot: :weapon,
            attack_power: 10
          })
        )
      )
      |> then(
        &ok(
          Inventory.equip(&1, %{id: "ring", name: "Ring", count: 1, slot: :ring, attack_power: 3})
        )
      )

    assert Inventory.attack_power(inv) == 13
  end

  test "defense sums head/body/shield/belt" do
    inv =
      Inventory.new()
      |> then(
        &ok(Inventory.equip(&1, %{id: "helm", name: "Helm", count: 1, slot: :head, defense: 4}))
      )
      |> then(
        &ok(
          Inventory.equip(&1, %{id: "shield", name: "Shield", count: 1, slot: :shield, defense: 6})
        )
      )

    assert Inventory.defense(inv) == 10
  end

  test "unequip clears the slot" do
    inv =
      Inventory.new()
      |> then(&ok(Inventory.equip(&1, %{id: "sword", name: "Sword", count: 1, slot: :weapon})))
      |> then(&ok(Inventory.unequip(&1, :weapon)))

    assert is_nil(Inventory.get(inv, :weapon).id)
  end
end
