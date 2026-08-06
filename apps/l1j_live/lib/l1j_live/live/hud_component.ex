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
    assigns =
      assign(assigns,
        name: display_name(assigns.character.name),
        level: assigns.character.level || 1,
        hp: assigns.character.hp || 100,
        max_hp: assigns.character.max_hp || 100,
        mp: assigns.character.mp || 50,
        max_mp: assigns.character.max_mp || 50,
        hp_pct: pct(assigns.character.hp || 0, assigns.character.max_hp || 1),
        mp_pct: pct(assigns.character.mp || 0, assigns.character.max_mp || 1),
        exp_pct: pct(assigns.character.exp || 0, assigns.character.max_exp || 100)
      )

    ~H"""
    <div class="flex items-stretch gap-3">
      <.level_orb level={@level} />
      <.right_panel
        name={@name}
        hp_pct={@hp_pct}
        hp={@hp}
        max_hp={@max_hp}
        mp_pct={@mp_pct}
        mp={@mp}
        max_mp={@max_mp}
        exp_pct={@exp_pct}
      />
    </div>
    """
  end

  attr(:level, :integer, required: true)

  defp level_orb(assigns) do
    ~H"""
    <div
      class="w-20 h-20 flex items-center justify-center text-center gold-text text-lg font-bold"
      style="background-image: url('/images/ui/level_orb.svg'); background-size: 100% 100%;"
    >
      Lv {@level}
    </div>
    """
  end

  attr(:name, :string, required: true)
  attr(:hp, :integer, required: true)
  attr(:max_hp, :integer, required: true)
  attr(:hp_pct, :integer, required: true)
  attr(:mp, :integer, required: true)
  attr(:max_mp, :integer, required: true)
  attr(:mp_pct, :integer, required: true)
  attr(:exp_pct, :integer, required: true)

  defp right_panel(assigns) do
    ~H"""
    <div class="flex-1 min-w-64">
      <div class="gold-text font-bold text-sm mb-1">
        {@name}
      </div>
      <.bar fill_class="hp-bar-fill" bg="#3A1F1F" pct={@hp_pct} label="HP" value={@hp} max={@max_hp} />
      <.bar fill_class="mp-bar-fill" bg="#1A2A4A" pct={@mp_pct} label="MP" value={@mp} max={@max_mp} />
      <.bar fill_class="exp-bar-fill" bg="#3A2818" pct={@exp_pct} label="" value={0} max={0} />
    </div>
    """
  end

  attr(:fill_class, :string, required: true)
  attr(:bg, :string, required: true)
  attr(:pct, :integer, required: true)
  attr(:label, :string, default: "")
  attr(:value, :integer, default: 0)
  attr(:max, :integer, default: 0)

  defp bar(assigns) do
    ~H"""
    <div class={"relative #{if @label == "", do: "h-2", else: "h-3.5 mb-1"} bar-frame"} style={"background: #{@bg};"}>
      <div
        class={"absolute inset-y-0 left-0 #{@fill_class} rounded-r"}
        style={"width: #{@pct}%; transition: width 0.3s;"}
      >
      </div>
      <%= if @label != "" do %>
        <div class="absolute inset-0 flex items-center justify-center text-[10px] font-bold text-white drop-shadow">
          {@label} {@value}/{@max}
        </div>
      <% end %>
    </div>
    """
  end

  defp display_name(nil), do: "Anonymous"
  defp display_name("you"), do: "익명의 모험자"
  defp display_name(name), do: name

  defp pct(v, total) when total > 0, do: round(v / total * 100) |> max(0) |> min(100)
  defp pct(_, _), do: 0
end
