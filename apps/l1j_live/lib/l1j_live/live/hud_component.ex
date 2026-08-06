defmodule L1jLive.HUDComponent do
  @moduledoc """
  Player status HUD — character name, level orb, HP/MP/EXP bars.

  Designed to evoke Lineage 1's classic metallic-gold frame style.
  Self-contained; the parent passes `character` snapshot.
  """

  use L1jLive, :live_component

  attr(:character, :map, required: true)
  attr(:id, :string, default: "hud")

  @impl true
  def render(assigns) do
    char = assigns.character

    assigns =
      assign(assigns,
        name: char.name || "Anonymous",
        level: char.level || 1,
        hp: char.hp || 100,
        max_hp: char.max_hp || 100,
        mp: char.mp || 50,
        max_mp: char.max_mp || 50,
        hp_pct: pct(char.hp || 0, char.max_hp || 1),
        mp_pct: pct(char.mp || 0, char.max_mp || 1),
        exp_pct: pct(char.exp || 0, char.max_exp || 100)
      )

    ~H"""
    <div class="flex items-stretch gap-3">
      <div
        class="w-20 h-20 flex items-center justify-center text-center gold-text text-lg font-bold"
        style="background-image: url('/images/ui/level_orb.svg'); background-size: 100% 100%;"
      >
        Lv {@level}
      </div>

      <div class="flex-1 min-w-64">
        <div class="gold-text font-bold text-sm mb-1">
          <%= if @name == "you", do: "익명의 모험자", else: @name %>
        </div>

        <div class="relative h-3.5 mb-1 bar-frame" style="background: #3A1F1F;">
          <div
            class="absolute inset-y-0 left-0 hp-bar-fill rounded-r"
            style={"width: #{@hp_pct}%; transition: width 0.3s;"}
          >
          </div>
          <div class="absolute inset-0 flex items-center justify-center text-[10px] font-bold text-white drop-shadow">
            HP {@hp}/{@max_hp}
          </div>
        </div>

        <div class="relative h-3 mb-1 bar-frame" style="background: #1A2A4A;">
          <div
            class="absolute inset-y-0 left-0 mp-bar-fill rounded-r"
            style={"width: #{@mp_pct}%; transition: width 0.3s;"}
          >
          </div>
          <div class="absolute inset-0 flex items-center justify-center text-[10px] font-bold text-white drop-shadow">
            MP {@mp}/{@max_mp}
          </div>
        </div>

        <div class="relative h-2 bar-frame" style="background: #3A2818;">
          <div
            class="absolute inset-y-0 left-0 exp-bar-fill rounded-r"
            style={"width: #{@exp_pct}%;"}
          >
          </div>
        </div>
      </div>
    </div>
    """
  end

  defp pct(v, total) when total > 0, do: round(v / total * 100) |> max(0) |> min(100)
  defp pct(_, _), do: 0
end
