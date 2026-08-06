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
    <div
      class="relative text-slate-100"
      style="border: 2px solid #8B7B3A; border-radius: 4px;
             background:
               linear-gradient(180deg, rgba(40,30,18,0.92), rgba(15,10,6,0.92)),
               radial-gradient(ellipse at top, rgba(218,165,32,0.15), transparent 70%);
             box-shadow:
               inset 0 1px 0 rgba(255,215,0,0.45),
               inset 0 -1px 0 rgba(0,0,0,0.7),
               0 0 24px rgba(0,0,0,0.8);
             padding: 6px;"
    >
      <!-- Decorative studs -->
      <div class="absolute top-1 left-1 w-1.5 h-1.5 rounded-full" style="background: #DAA520;"></div>
      <div class="absolute top-1 right-1 w-1.5 h-1.5 rounded-full" style="background: #DAA520;"></div>

      <div class="text-[9px] font-bold tracking-widest uppercase text-center mb-1"
           style="color: #B8860B; font-family: serif;">
        Hotkeys
      </div>
      <div class="grid grid-cols-4 gap-1">
        <%= for {f, idx} <- [
              {"F1", 1}, {"F2", 2}, {"F3", 3}, {"F4", 4},
              {"F5", 5}, {"F6", 6}, {"F7", 7}, {"F8", 8},
              {"F9", 9}, {"F10", 10}, {"F11", 11}, {"F12", 12}
            ] do %>
          <button
            type="button"
            class="relative aspect-square flex flex-col items-center justify-center rounded transition"
            title={"Assign item to " <> f}
            style="background:
                     linear-gradient(180deg, rgba(60,45,28,0.55), rgba(20,15,8,0.85));
                   border: 1px solid rgba(218,165,32,0.5);
                   box-shadow:
                     inset 0 1px 0 rgba(255,215,0,0.25),
                     inset 0 -1px 0 rgba(0,0,0,0.6);"
          >
            <span class="text-[10px] font-bold leading-none"
                  style="color: #DAA520; font-family: serif;
                         text-shadow: 0 1px 1px rgba(0,0,0,0.9);">
              {f}
            </span>
            <span class="text-[8px] leading-none mt-0.5" style="color: rgba(184,134,11,0.7);">
              slot {idx}
            </span>
          </button>
        <% end %>
      </div>
    </div>
    """
  end
end
