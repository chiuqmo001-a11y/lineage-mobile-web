defmodule L1jLive.StatusWindowComponent do
  @moduledoc """
  Bottom-left status window (sample-inspired):

  * lawfulness orb (Lawful / Neutral / Chaotic)
  * AC / MR bars
  * equipment slot grid (4 × 4 cells, mirroring inventory equipment)
  """

  use L1jLive, :live_component

  attr(:character, :map, required: true)
  attr(:id, :string, default: "status-window")

  @impl true
  def render(assigns) do
    assigns = assign(assigns, ac: 17, mr: 514, lawfulness_value: 35, lawfulness_label: "Lawful")

    ~H"""
    <div
      class="relative text-slate-100"
      style="width: 248px; border: 2px solid #8B7B3A; border-radius: 4px;
             background:
               linear-gradient(180deg, rgba(40,30,18,0.92), rgba(15,10,6,0.92)),
               radial-gradient(ellipse at top, rgba(218,165,32,0.15), transparent 70%);
             box-shadow:
               inset 0 1px 0 rgba(255,215,0,0.45),
               inset 0 -1px 0 rgba(0,0,0,0.7),
               0 0 24px rgba(0,0,0,0.8);
             padding: 8px;"
    >
      <!-- Decorative studs -->
      <div class="absolute top-1 left-1 w-1.5 h-1.5 rounded-full" style="background: #DAA520;"></div>
      <div class="absolute top-1 right-1 w-1.5 h-1.5 rounded-full" style="background: #DAA520;"></div>

      <!-- Title bar -->
      <div
        class="flex items-center justify-between px-2 py-1 mb-2 -mx-1"
        style="background: linear-gradient(180deg, rgba(60,45,28,0.7), rgba(30,22,12,0.7));
               border-top: 1px solid rgba(218,165,32,0.4);
               border-bottom: 1px solid rgba(218,165,32,0.4);"
      >
        <span class="text-[10px] font-bold tracking-widest uppercase"
              style="color: #DAA520; font-family: serif;
                     text-shadow: 0 1px 2px rgba(0,0,0,0.9);">
          Status
        </span>
        <span class="text-[9px]" style="color: #B8860B;">
          Class · Adventurer
        </span>
      </div>

      <div class="flex gap-2">
        <!-- Lawfulness orb -->
        <div
          class="flex flex-col items-center justify-center shrink-0"
          style="width: 64px;
                 border: 1px solid rgba(218,165,32,0.35);
                 border-radius: 3px;
                 background:
                   radial-gradient(circle at 35% 30%, rgba(255,215,0,0.15), transparent 60%),
                   rgba(15,10,6,0.6);
                 padding: 4px;"
        >
          <div class="text-[9px] font-bold tracking-wider mb-0.5"
               style="color: #DAA520; font-family: serif;
                      text-shadow: 0 1px 2px rgba(0,0,0,0.9);">
            {@lawfulness_label}
          </div>
          <svg viewBox="0 0 40 40" class="w-10 h-10">
            <circle cx="20" cy="20" r="17" fill="none" stroke="#8B7B3A" stroke-width="1"/>
            <circle cx="20" cy="20" r="13" fill="#3B5BDB" stroke="#DAA520" stroke-width="1.5"/>
            <text
              x="20"
              y="24"
              font-size="11"
              fill="#FFF"
              text-anchor="middle"
              font-weight="bold"
              font-family="serif"
            >
              {@lawfulness_value}
            </text>
          </svg>
        </div>

        <!-- Right column: stats + slots -->
        <div class="flex-1 flex flex-col gap-1 min-w-0">
          <!-- AC / MR -->
          <div class="flex flex-col gap-0.5">
            <.stat_bar label="AC" value={@ac} max={100} from_class="from-cyan-400" to_class="to-blue-700" />
            <.stat_bar label="MR" value={@mr} max={600} from_class="from-amber-300" to_class="to-amber-600" />
          </div>

          <!-- 4x4 slot grid (mirror of inventory equipment) -->
          <div class="grid grid-cols-4 gap-0.5 mt-1">
            <%= for slot <- [:head, :body, :weapon, :shield] do %>
              <.equip_slot slot={slot} />
            <% end %>
            <%= for slot <- [:amulet, :ring, :belt, :cape] do %>
              <.equip_slot slot={slot} />
            <% end %>
          </div>
        </div>
      </div>
    </div>
    """
  end

  attr(:label, :string, required: true)
  attr(:value, :integer, required: true)
  attr(:max, :integer, required: true)
  attr(:from_class, :string, required: true)
  attr(:to_class, :string, required: true)

  defp stat_bar(assigns) do
    pct = min(100, round(assigns.value / max(assigns.max, 1) * 100))

    assigns =
      assign(assigns,
        pct: pct,
        from_class: assigns.from_class,
        to_class: assigns.to_class
      )

    ~H"""
    <div class="flex items-center gap-1 text-[10px]">
      <span class="font-bold tracking-wider w-6"
            style="color: #DAA520; font-family: serif;
                   text-shadow: 0 1px 1px rgba(0,0,0,0.9);">
        {@label}
      </span>
      <div class="flex-1 h-2 overflow-hidden rounded"
           style="background: rgba(15,10,6,0.7);
                  border: 1px solid rgba(218,165,32,0.35);
                  box-shadow: inset 0 1px 0 rgba(0,0,0,0.6);">
        <div class={"h-full bg-gradient-to-b #{@from_class} #{@to_class}"} style={"width: #{@pct}%;"}></div>
      </div>
      <span class="tabular-nums w-8 text-right" style="color: #f1f5f9;">{@value}</span>
    </div>
    """
  end

  attr(:slot, :atom, required: true)

  defp equip_slot(assigns) do
    ~H"""
    <div
      title={"Empty " <> Atom.to_string(@slot)}
      class="aspect-square flex items-center justify-center rounded relative"
      style="background:
               linear-gradient(180deg, rgba(60,45,28,0.55), rgba(20,15,8,0.85));
             border: 1px solid rgba(218,165,32,0.5);
             box-shadow:
               inset 0 1px 0 rgba(255,215,0,0.25),
               inset 0 -1px 0 rgba(0,0,0,0.6);"
    >
      <span class="text-[8px] font-bold tracking-wide"
            style="color: rgba(218,165,32,0.6);">
        {slot_short(@slot)}
      </span>
    </div>
    """
  end

  defp slot_short(:head), do: "Hd"
  defp slot_short(:body), do: "Bd"
  defp slot_short(:weapon), do: "Wp"
  defp slot_short(:shield), do: "Sh"
  defp slot_short(:amulet), do: "Am"
  defp slot_short(:ring), do: "Rg"
  defp slot_short(:belt), do: "Bl"
  defp slot_short(:cape), do: "Cp"
  defp slot_short(other), do: other |> Atom.to_string() |> String.slice(0, 2) |> String.upcase()
end
