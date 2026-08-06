defmodule L1jLive.InventoryComponent do
  @moduledoc """
  LiveView component that renders a character's inventory slots and
  allows equipping/unequipping by clicking.

  Drag-and-drop lives on the roadmap — for now we expose a single
  button per non-empty slot. Parent LiveView passes the character's
  id and current inventory list.
  """

  use L1jLive, :live_component

  alias L1jCore.Inventory

  @impl true
  def mount(socket) do
    {:ok, assign(socket, error: nil)}
  end

  @impl true
  def update(assigns, socket) do
    {:ok, assign(socket, character_id: assigns.character_id, inventory: assigns.inventory)}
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
    <div class="bg-slate-900 border border-slate-800 rounded-lg p-4 w-72">
      <h3 class="text-sm font-bold text-slate-300 mb-3 uppercase tracking-wider">Inventory</h3>

      <%= if @error do %>
        <div class="text-red-400 text-xs mb-2">{@error}</div>
      <% end %>

      <div class="grid grid-cols-2 gap-2">
        <%= for slot_data <- @inventory do %>
          <%= slot = slot_data.slot %>
          <%= if slot_data.id do %>
            <button
              type="button"
              phx-click="unequip"
              phx-value-slot={slot}
              phx-target={@myself}
              class="bg-slate-800 hover:bg-red-900/40 rounded p-2 text-left transition"
            >
              <div class="text-xs text-slate-400 uppercase">{slot}</div>
              <div class="text-sm font-semibold">{slot_data.name}</div>
              <%= if slot_data[:attack_power] do %>
                <div class="text-xs text-purple-300">+{slot_data.attack_power} AP</div>
              <% end %>
              <%= if slot_data[:defense] do %>
                <div class="text-xs text-purple-300">+{slot_data.defense} DEF</div>
              <% end %>
            </button>
          <% else %>
            <div class="bg-slate-950/60 rounded p-2 border border-dashed border-slate-800">
              <div class="text-xs text-slate-600 uppercase">{slot}</div>
              <div class="text-sm text-slate-700">—</div>
            </div>
          <% end %>
        <% end %>
      </div>

      <div class="mt-3 pt-3 border-t border-slate-800 text-xs text-slate-400 flex justify-between">
        <span>AP <strong class="text-purple-300">{Inventory.attack_power(@inventory)}</strong></span>
        <span>DEF <strong class="text-purple-300">{Inventory.defense(@inventory)}</strong></span>
      </div>
    </div>
    """
  end
end
