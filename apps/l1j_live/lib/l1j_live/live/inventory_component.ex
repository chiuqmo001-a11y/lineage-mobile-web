defmodule L1jLive.InventoryComponent do
  @moduledoc """
  Lineage 1-style inventory window — a fixed-right panel that shows
  the character's 13 inventory slots as gold-rimmed square tiles
  in a 2-column grid.

  The parent LiveView passes `character_id` + `inventory` list. The
  component emits `equip` / `unequip` events back to the parent
  (which handles persistence via `L1jCore.Character`).
  """

  use L1jLive, :live_component

  alias L1jCore.Inventory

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
    ~H"""
    <div
      id="inv-panel"
      class="gold-frame bg-slate-950/85 backdrop-blur-sm rounded-md shadow-2xl"
      style="width: 280px;"
    >
      <!-- Title bar -->
      <div class="flex items-center justify-between px-3 py-2 border-b border-yellow-900/40 bg-slate-900/40">
        <span class="text-xs gold-text font-bold tracking-widest uppercase">Inventory</span>
        <span class="text-[10px] gold-faded-text tabular-nums">
          {Enum.count(@inventory, & &1.id)}/13
        </span>
      </div>

      <!-- Slot list: single column with 13 entries — equipment row 1,
           bags 2-7 stacked beneath. -->
      <div class="grid grid-cols-1 gap-1.5 p-2">
        <%= for slot_data <- @inventory do %>
          <.slot_cell slot_data={slot_data} myself={@myself} />
        <% end %>
      </div>

      <!-- Stats footer (AP / DEF totals) -->
      <div class="px-3 py-1.5 border-t border-yellow-900/40 bg-slate-900/40 flex justify-between text-[11px] gold-faded-text">
        <span>
          AP <strong class="text-purple-300 tabular-nums">{Inventory.attack_power(@inventory)}</strong>
        </span>
        <span>
          DEF <strong class="text-purple-300 tabular-nums">{Inventory.defense(@inventory)}</strong>
        </span>
      </div>
    </div>
    """
  end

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
        class="group relative bg-slate-800 hover:bg-red-900/40 border border-yellow-900/50 hover:border-red-500 rounded transition h-14 flex items-center px-2 py-1 gap-2"
        title={"Unequip " <> @slot_data.name}
      >
        <span class="absolute top-0.5 left-1 text-[9px] gold-faded-text font-bold">{slot_letter(@slot_data.slot)}</span>
        <span class="absolute top-0.5 right-1 text-[9px] gold-faded-text tabular-nums">
          ×{@slot_data.count || 1}
        </span>
        <div class="flex-1 min-w-0 text-left">
          <div class="text-xs font-semibold truncate">{@slot_data.name}</div>
          <div class="text-[9px] flex gap-2 text-slate-400">
            <%= if @slot_data[:attack_power] do %>
              <span class="text-red-300">+{@slot_data.attack_power} AP</span>
            <% end %>
            <%= if @slot_data[:defense] do %>
              <span class="text-blue-300">+{@slot_data.defense} DEF</span>
            <% end %>
          </div>
        </div>
      </button>
    <% else %>
      <div
        class="bg-slate-950/50 border border-dashed border-slate-700/50 rounded h-14 flex items-center px-2 gap-2"
        title={"Empty " <> Atom.to_string(@slot_data.slot)}
      >
        <span class="text-[9px] gold-faded-text font-bold w-4">{slot_letter(@slot_data.slot)}</span>
        <span class="text-[10px] text-slate-500 uppercase">{Atom.to_string(@slot_data.slot)}</span>
      </div>
    <% end %>
    """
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
  defp slot_letter(other), do: Atom.to_string(other) |> String.slice(0, 2) |> String.upcase()
end
