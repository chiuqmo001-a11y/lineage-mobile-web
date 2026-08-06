defmodule L1jLive.StatusWindowComponent do
  @moduledoc """
  Bottom-left status window (sample-inspired):

  * lawfulness orb (Lawful / Neutral / Chaotic)
  * AC / MR / HP small bars
  * equipment slot grid (e / a / b / x / f / 5 × 4 cells)
  """

  use L1jLive, :live_component

  attr(:character, :map, required: true)
  attr(:id, :string, default: "status-window")

  @impl true
  def render(assigns) do
    assigns = assign(assigns, ac: 17, mr: 514)

    ~H"""
    <div class="gold-frame p-2 flex gap-2 w-64">
      <div class="flex flex-col gap-1 items-center justify-center w-16 shrink-0">
        <div class="text-[10px] text-yellow-300 font-bold">Lawful</div>
        <svg viewBox="0 0 40 40" class="w-12 h-12">
          <circle cx="20" cy="20" r="14" fill="none" stroke="#DAA520" stroke-width="2"/>
          <circle
            cx="20"
            cy="20"
            r="10"
            fill="#3B5BDB"
            stroke="#DAA520"
            stroke-width="1"
          />
          <text
            x="20"
            y="24"
            font-size="10"
            fill="#FFF"
            text-anchor="middle"
            font-weight="bold"
          >
            35
          </text>
        </svg>
      </div>

      <div class="flex-1 space-y-1">
        <div class="flex items-center gap-1 text-xs">
          <span class="text-yellow-300 w-12">AC</span>
          <div class="flex-1 h-2 bg-slate-900 rounded overflow-hidden border border-slate-700">
            <div class="h-full bg-gradient-to-b from-cyan-400 to-blue-700" style="width: 30%"></div>
          </div>
          <span class="text-white w-6 text-right tabular-nums">{@ac}</span>
        </div>

        <div class="flex items-center gap-1 text-xs">
          <span class="text-yellow-300 w-12">MR</span>
          <div class="flex-1 h-2 bg-slate-900 rounded overflow-hidden border border-slate-700">
            <div class="h-full bg-gradient-to-b from-yellow-300 to-yellow-600" style="width: 90%"></div>
          </div>
          <span class="text-white w-6 text-right tabular-nums">{@mr}</span>
        </div>

        <div class="grid grid-cols-4 gap-1 mt-1.5">
          <%= for slot <- ~w(e a b x) ++ [:bag] do %>
            <div
              class="aspect-square bg-no-repeat bg-center bg-contain"
              style="background-image: url('/images/ui/equipment_slot.svg');"
            >
            </div>
          <% end %>
          <%= for _ <- 1..12 do %>
            <div
              class="aspect-square bg-no-repeat bg-center bg-contain"
              style="background-image: url('/images/ui/equipment_slot.svg');"
            >
            </div>
          <% end %>
        </div>
      </div>
    </div>
    """
  end
end
