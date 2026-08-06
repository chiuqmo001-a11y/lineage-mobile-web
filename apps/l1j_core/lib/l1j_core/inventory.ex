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

  @doc """
  Add a stackable item to the inventory.

  If a slot already contains the same item id and the slot is a bag
  slot, the counts are merged (capped at `stack_size`).
  Otherwise a free bag slot is found and the item placed there.

  Returns `{:ok, inventory, leftover}` where `leftover` is the
  count that did NOT fit (0 when everything fits).
  """
  @spec add(list(), item(), non_neg_integer()) ::
          {:ok, list(), non_neg_integer()} | {:error, atom()}
  def add(inventory, item_template, n \\ 1) when n > 0 do
    bag_slots = Enum.filter(inventory, &bag_slot?/1)

    # Try to merge into an existing stack with same id.
    case Enum.find(bag_slots, &(&1.id == item_template.id and has_room?(&1, item_template))) do
      nil ->
        # Try to merge into a partial stack even if at the cap,
        # we'll cap there.
        case Enum.find(bag_slots, &(&1.id == item_template.id)) do
          nil -> place_new_stack(inventory, item_template, n)
          existing -> merge_into(inventory, existing, item_template, n)
        end

      existing ->
        merge_into(inventory, existing, item_template, n)
    end
  end

  defp place_new_stack(inventory, template, n) do
    case Enum.find(inventory, &empty_bag?/1) do
      nil ->
        {:error, :inventory_full}

      free ->
        cap = template.stack_size || 99
        take = min(n, cap)
        placed = %{free | id: template.id, name: template.name, count: take, slot: free.slot}
        {:ok, replace_by(inventory, &(&1.slot == free.slot), placed), n - take}
    end
  end

  defp merge_into(inventory, existing, template, n) do
    cap = template.stack_size || existing.count + n
    room = max(0, cap - existing.count)
    take = min(n, room)

    updated = %{existing | count: existing.count + take, id: template.id, name: template.name}
    new_inv = replace_by(inventory, &(&1.slot == existing.slot), updated)

    leftover = n - take

    if leftover > 0 do
      place_new_stack(new_inv, template, leftover)
    else
      {:ok, new_inv, 0}
    end
  end

  defp bag_slot?(item), do: item.slot in bag_slots()

  defp bag_slots, do: for(i <- 1..6, do: :"bag_#{i}")

  defp empty_bag?(item), do: bag_slot?(item) and is_nil(item.id)

  defp has_room?(item, template) do
    item.id == template.id and item.count < (template.stack_size || 99)
  end

  @doc """
  Use one count of a consumable from the inventory.

  Decrements `count` by 1; clears the slot if it reaches 0.
  Returns `{:ok, inventory, used_item}`.
  """
  @spec use(list(), slot()) :: {:ok, list(), item()} | {:error, atom()}
  def use(inventory, slot) do
    case Enum.find(inventory, &(&1.slot == slot and not is_nil(&1.id) and &1.count > 0)) do
      nil ->
        {:error, :no_item}

      entry ->
        new_count = entry.count - 1

        new_entry =
          if new_count <= 0 do
            %{slot: slot, id: nil, name: nil, count: 0}
          else
            %{entry | count: new_count}
          end

        {:ok, replace_by(inventory, &(&1.slot == slot), new_entry), entry}
    end
  end

  @doc """
  Total count of items by id across all slots.
  """
  @spec count_of(list(), String.t()) :: non_neg_integer()
  def count_of(inventory, item_id) do
    inventory
    |> Enum.filter(&(&1.id == item_id))
    |> Enum.map(& &1.count)
    |> Enum.sum()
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
