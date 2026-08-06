defmodule L1jLive.HotkeyBarComponent do
  @moduledoc """
  Bottom-right F1..F12 hotkey bar.

  Each cell shows the function key label plus a (currently empty)
  shortcut slot for items / spells.
  """

  use L1jLive, :live_component

  attr(:id, :string, default: "hotkeys")

  @impl true
  def render(assigns) do
    ~H"""
    <div class="gold-frame p-1">
      <div class="grid grid-cols-4 gap-1">
        <%= for {f, idx} <- [
              {"F1", 1}, {"F2", 2}, {"F3", 3}, {"F4", 4},
              {"F5", 5}, {"F6", 6}, {"F7", 7}, {"F8", 8},
              {"F9", 9}, {"F10", 10}, {"F11", 11}, {"F12", 12}
            ] do %>
          <button
            type="button"
            class="w-9 h-9 gold-text text-[10px] flex flex-col items-center justify-center hover:bg-yellow-900/30 rounded transition"
            title="Assign item to {f}"
          >
            <span class="font-bold leading-none">{f}</span>
            <span class="text-[8px] opacity-60 mt-0.5">{idx}</span>
          </button>
        <% end %>
      </div>
    </div>
    """
  end
end
