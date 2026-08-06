defmodule L1jLive.InventoryComponent do
  @moduledoc """
  Lineage 1-style inventory window — a fixed-right panel that shows
  the character's 13 inventory slots as gold-rimmed square tiles.

  Layout:
    * 7 equipment slots (Hd, Bd, Wp, Sh, Am, Rg, Bl) on top, 4 per row
    * 6 bag slots (B1..B6) below, 6 per row
    * Each filled slot shows item name + count + stat modifier
    * Empty slots are dashed and slightly translucent

  The parent LiveView passes `character_id` + `inventory` list. The
  component emits `equip` / `unequip` events back to the parent
  (which handles persistence via `L1jCore.Character`).
  """

  use L1jLive, :live_component

  alias L1jCore.Inventory

  @equip_slots [:head, :body, :weapon, :shield, :amulet, :ring, :belt]
  @bag_slots Enum.map(1..6, &:"bag_#{&1}")

  attr(:character_id, :string, required: true)
  attr(:inventory, :list, required: true)
  attr(:id, :string, default: "inv")

  @impl true
  def mount(socket) do
    {:ok, assign(socket, error: nil)}
  end

  @impl true
  def update(assigns, socket) do
    {:ok,
     assign(socket,
       character_id: assigns.character_id,
       inventory: assigns.inventory
     )}
  end

  @impl true
  def handle_event("equip", %{"item_id" => item_id, "slot" => slot}, socket) do
    send(self(), {:equip_item, item_id, slot})
    {:noreply, socket}
  end

  def handle_event("unequip", %{"slot" => slot}, socket) do
    send(self(), {:unequip_slot, slot})
    {:noreply, socket}
  end

  @impl true
  def render(assigns) do
    assigns = assign(assigns, :grouped, group_by_section(assigns.inventory))

    ~H"""
    <div
      id="inv-panel"
      class="relative shadow-2xl text-slate-100"
      style="width: 296px; border: 2px solid #8B7B3A; border-radius: 4px;
             background:
               linear-gradient(180deg, rgba(40,30,18,0.96), rgba(15,10,6,0.96)),
               radial-gradient(ellipse at top, rgba(218,165,32,0.15), transparent 70%);
             box-shadow:
               inset 0 1px 0 rgba(255,215,0,0.45),
               inset 0 -1px 0 rgba(0,0,0,0.7),
               0 0 24px rgba(0,0,0,0.8);"
    >
      <!-- Decorative top corners (gold studs) -->
      <div class="absolute top-1 left-1 w-1.5 h-1.5 rounded-full" style="background: #DAA520; box-shadow: 0 0 4px #DAA520;"></div>
      <div class="absolute top-1 right-1 w-1.5 h-1.5 rounded-full" style="background: #DAA520; box-shadow: 0 0 4px #DAA520;"></div>

      <!-- Title bar -->
      <div
        class="flex items-center justify-between px-3 py-1.5 border-b"
        style="border-color: rgba(218,165,32,0.35);
               background: linear-gradient(180deg, rgba(60,45,28,0.7), rgba(30,22,12,0.7));"
      >
        <span class="text-[11px] font-bold tracking-widest uppercase"
              style="color: #DAA520; font-family: serif;
                     text-shadow: 0 1px 2px rgba(0,0,0,0.9);">
          Inventory
        </span>
        <span class="text-[10px] tabular-nums" style="color: #B8860B;">
          {Enum.count(@inventory, & &1.id)}/13
        </span>
      </div>

      <!-- Equipment section -->
      <div class="px-2 pt-2 pb-1">
        <div
          class="text-[9px] uppercase tracking-widest mb-1 flex items-center gap-1"
          style="color: #DAA520;
                 font-family: serif;
                 text-shadow: 0 1px 1px rgba(0,0,0,0.9);"
        >
          <span class="inline-block w-2 h-px" style="background: #DAA520; opacity: 0.6;"></span>
          Equipment
        </div>
        <div class="grid grid-cols-4 gap-1">
          <%= for slot <- @grouped.equipment do %>
            <.slot_cell slot_data={slot} myself={@myself} />
          <% end %>
        </div>
      </div>

      <!-- Bag section -->
      <div class="px-2 pt-1 pb-2">
        <div
          class="text-[9px] uppercase tracking-widest mb-1 flex items-center gap-1"
          style="color: #DAA520;
                 font-family: serif;
                 text-shadow: 0 1px 1px rgba(0,0,0,0.9);"
        >
          <span class="inline-block w-2 h-px" style="background: #DAA520; opacity: 0.6;"></span>
          Bag
        </div>
        <div class="grid grid-cols-6 gap-1">
          <%= for slot <- @grouped.bag do %>
            <.slot_cell slot_data={slot} myself={@myself} />
          <% end %>
        </div>
      </div>

      <!-- Stats footer (AP / DEF / WT totals) -->
      <div
        class="flex justify-between px-3 py-1.5 text-[10px] border-t"
        style="border-color: rgba(218,165,32,0.35);
               background: linear-gradient(180deg, rgba(30,22,12,0.7), rgba(15,10,6,0.7));
               color: #B8860B;"
      >
        <span>
          AP
          <strong class="ml-1 tabular-nums" style="color: #fcd34d;">{Inventory.attack_power(@inventory)}</strong>
        </span>
        <span>
          DEF
          <strong class="ml-1 tabular-nums" style="color: #93c5fd;">{Inventory.defense(@inventory)}</strong>
        </span>
        <span>
          WT
          <strong class="ml-1 tabular-nums" style="color: #cbd5e1;">
            {weight_of(@inventory)}
          </strong>
        </span>
      </div>
    </div>
    """
  end

  # ---- slot_cell ----

  attr(:slot_data, :map, required: true)
  attr(:myself, :any, required: true)

  defp slot_cell(assigns) do
    ~H"""
    <%= if @slot_data.id do %>
      <button
        type="button"
        phx-click="unequip"
        phx-value-slot={@slot_data.slot}
        phx-target={@myself}
        title={"Unequip " <> (@slot_data.name || "item")}
        class="relative h-12 flex flex-col items-center justify-center rounded transition overflow-hidden"
        style="background:
                 linear-gradient(180deg, rgba(60,45,28,0.55), rgba(20,15,8,0.85));
               border: 1px solid #DAA520;
               box-shadow:
                 inset 0 1px 0 rgba(255,215,0,0.4),
                 inset 0 -1px 0 rgba(0,0,0,0.6);"
      >
        <span class="absolute top-0 left-0.5 text-[8px] font-bold leading-none"
              style="color: #DAA520;">{slot_letter(@slot_data.slot)}</span>
        <span class="absolute top-0 right-0.5 text-[8px] leading-none"
              style="color: #B8860B;">{@slot_data.count || 1}</span>
        <span class="text-[10px] font-semibold text-center leading-tight truncate w-full px-1"
              style="color: #f1f5f9;">
          {@slot_data.name}
        </span>
        <%= if @slot_data[:attack_power] do %>
          <span class="absolute bottom-0 right-0.5 text-[8px] leading-none" style="color: #fca5a5;">
            +{@slot_data.attack_power}
          </span>
        <% end %>
        <%= if @slot_data[:defense] do %>
          <span class="absolute bottom-0 right-0.5 text-[8px] leading-none" style="color: #93c5fd;">
            +{@slot_data.defense}
          </span>
        <% end %>
      </button>
    <% else %>
      <div
        title={"Empty " <> Atom.to_string(@slot_data.slot)}
        class="relative h-12 flex flex-col items-center justify-center rounded"
        style="background: rgba(15,10,6,0.5);
               border: 1px dashed rgba(218,165,32,0.35);"
      >
        <span class="absolute top-0 left-0.5 text-[8px] font-bold leading-none"
              style="color: rgba(218,165,32,0.65);">{slot_letter(@slot_data.slot)}</span>
        <span class="text-[8px] uppercase tracking-wider leading-none font-semibold"
              style="color: rgba(218,165,32,0.55);">
          {slot_short(@slot_data.slot)}
        </span>
      </div>
    <% end %>
    """
  end

  # ---- helpers ----

  defp group_by_section(inventory) do
    Enum.reduce(
      inventory,
      %{equipment: fill_section(@equip_slots), bag: fill_section(@bag_slots)},
      fn item, acc ->
        cond do
          item.slot in @equip_slots ->
            update_in(acc, [:equipment], &replace_by_slot(&1, item))

          item.slot in @bag_slots ->
            update_in(acc, [:bag], &replace_by_slot(&1, item))

          true ->
            acc
        end
      end
    )
  end

  defp fill_section(slots) do
    Enum.map(slots, fn slot -> %{slot: slot, id: nil, name: nil, count: 0} end)
  end

  defp replace_by_slot(list, item) do
    Enum.map(list, fn entry -> if entry.slot == item.slot, do: item, else: entry end)
  end

  # Two-letter abbreviation shown in the corner of each slot tile.
  defp slot_letter(:head), do: "Hd"
  defp slot_letter(:body), do: "Bd"
  defp slot_letter(:weapon), do: "Wp"
  defp slot_letter(:shield), do: "Sh"
  defp slot_letter(:amulet), do: "Am"
  defp slot_letter(:ring), do: "Rg"
  defp slot_letter(:belt), do: "Bl"
  defp slot_letter(:bag_1), do: "B1"
  defp slot_letter(:bag_2), do: "B2"
  defp slot_letter(:bag_3), do: "B3"
  defp slot_letter(:bag_4), do: "B4"
  defp slot_letter(:bag_5), do: "B5"
  defp slot_letter(:bag_6), do: "B6"
  defp slot_letter(other), do: other |> Atom.to_string() |> String.slice(0, 2) |> String.upcase()

  # Short label shown centered when slot is empty.
  defp slot_short(:head), do: "HEAD"
  defp slot_short(:body), do: "BODY"
  defp slot_short(:weapon), do: "WP"
  defp slot_short(:shield), do: "SH"
  defp slot_short(:amulet), do: "AM"
  defp slot_short(:ring), do: "RG"
  defp slot_short(:belt), do: "BL"
  defp slot_short(:bag_1), do: "1"
  defp slot_short(:bag_2), do: "2"
  defp slot_short(:bag_3), do: "3"
  defp slot_short(:bag_4), do: "4"
  defp slot_short(:bag_5), do: "5"
  defp slot_short(:bag_6), do: "6"
  defp slot_short(other), do: Atom.to_string(other) |> String.slice(0, 3) |> String.upcase()

  defp weight_of(inventory) do
    inventory
    |> Enum.map(&(&1.count || 1))
    |> Enum.sum()
  end
end
