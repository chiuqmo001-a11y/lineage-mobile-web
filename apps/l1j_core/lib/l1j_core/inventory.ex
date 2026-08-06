defmodule L1jCore.Inventory do
  @moduledoc """
  Item-inventory helpers — pure functions over a slot list.

  A slot is a map with at minimum `{:id, :name, :count, :slot}`.
  `slot` is one of `:head, :body, :weapon, :shield, :amulet, :ring,
  :belt, :bag_1..bag_6`.

  Concurrency: the owning process (Character or NPC) is responsible
  for serializing updates; this module only does the math.
  """

  alias L1jCore.World.AOIGrid

  @default_slots [:head, :body, :weapon, :shield, :amulet, :ring, :belt] ++
                   for(i <- 1..6, do: :"bag_#{i}")

  def slot_names, do: @default_slots

  @type slot :: atom()
  @type item :: %{
          required(:id) => String.t(),
          required(:name) => String.t(),
          required(:count) => non_neg_integer(),
          required(:slot) => slot(),
          optional(:attack_power) => non_neg_integer(),
          optional(:defense) => non_neg_integer()
        }

  @spec new() :: list(item() | %{slot: slot()})
  def new do
    Enum.map(@default_slots, fn slot -> %{slot: slot, id: nil, name: nil, count: 0} end)
  end

  defp replace_by(list, fun, replacement) do
    Enum.map(list, fn item ->
      if fun.(item), do: replacement, else: item
    end)
  end

  @spec equip(list(), item()) :: {:ok, list()} | {:error, atom()}
  def equip(inventory, item) do
    slot = item.slot

    if slot in @default_slots do
      {:ok, replace_by(inventory, &(&1.slot == slot), item)}
    else
      {:error, :invalid_slot}
    end
  end

  @spec unequip(list(), slot()) :: {:ok, list()} | {:error, atom()}
  def unequip(inventory, slot) do
    if slot in @default_slots do
      empty = %{slot: slot, id: nil, name: nil, count: 0}
      {:ok, replace_by(inventory, &(&1.slot == slot), empty)}
    else
      {:error, :invalid_slot}
    end
  end

  defp compute_stat(inventory, slots, field) do
    inventory
    |> Enum.filter(fn item -> not is_nil(item.id) and item.slot in slots end)
    |> Enum.map(&(&1[field] || 0))
    |> Enum.sum()
  end

  @doc """
  Compute the total attack_power from equipped weapon/amulet/ring.
  """
  @spec attack_power(list()) :: non_neg_integer()
  def attack_power(inventory) do
    compute_stat(inventory, [:weapon, :amulet, :ring], :attack_power)
  end

  @doc """
  Compute total defense from equipped armor slots.
  """
  @spec defense(list()) :: non_neg_integer()
  def defense(inventory) do
    compute_stat(inventory, [:head, :body, :shield, :belt], :defense)
  end

  @doc "Return the equipped item in a given slot (or empty map)."
  @spec get(list(), slot()) :: item() | %{slot: slot(), id: nil}
  def get(inventory, slot) do
    Enum.find(inventory, &(&1.slot == slot)) || %{slot: slot, id: nil, name: nil, count: 0}
  end

  @doc "List all equipped items (non-empty slots)."
  @spec equipped(list()) :: list(item())
  def equipped(inventory) do
    Enum.filter(inventory, & &1.id)
  end

  @doc "Publish current inventory into AOIGrid entity state."
  def publish_to_aoi(entity_id, inventory) do
    AOIGrid.put(%{
      id: entity_id,
      attack_power: attack_power(inventory),
      defense: defense(inventory)
    })
  end
end
