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
    <div class="flex items-stretch gap-3" id="hud-root">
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
      class="relative flex items-center justify-center text-center font-bold"
      style="width: 64px; height: 64px;
             background-image: url('/images/ui/level_orb.svg');
             background-size: 100% 100%;
             background-repeat: no-repeat;"
      title="Level {@level}"
    >
      <!-- Subtle inner glow ring -->
      <div
        class="absolute inset-1 rounded-full pointer-events-none"
        style="background: radial-gradient(circle at 35% 30%, rgba(255,215,0,0.25), transparent 60%);"
      >
      </div>
      <div class="relative flex flex-col items-center leading-none" style="color: #DAA520;
                   font-family: serif;
                   text-shadow: 0 1px 2px rgba(0,0,0,0.95), 0 0 2px rgba(0,0,0,0.8);">
        <span class="text-[8px] uppercase tracking-widest" style="color: #B8860B;">Lv</span>
        <span class="text-2xl">{@level}</span>
      </div>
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
    <div class="flex-1 min-w-64 flex flex-col justify-center gap-1">
      <!-- Character name plate -->
      <div
        class="flex items-center gap-2 px-2 py-0.5"
        style="background:
                 linear-gradient(180deg, rgba(40,30,18,0.7), rgba(15,10,6,0.7));
               border: 1px solid rgba(218,165,32,0.4);
               border-radius: 3px;
               box-shadow:
                 inset 0 1px 0 rgba(255,215,0,0.25),
                 inset 0 -1px 0 rgba(0,0,0,0.5);"
      >
        <span class="text-[8px] uppercase tracking-widest" style="color: #8B7B3A;">Adventurer</span>
        <span class="text-sm font-bold" style="color: #DAA520;
                                                font-family: serif;
                                                text-shadow: 0 1px 2px rgba(0,0,0,0.95);">
          {@name}
        </span>
      </div>

      <!-- HP bar -->
      <.bar fill_class="hp-bar-fill" bg="#3A1F1F" pct={@hp_pct} label="HP" value={@hp} max={@max_hp} />

      <!-- MP bar -->
      <.bar fill_class="mp-bar-fill" bg="#1A2A4A" pct={@mp_pct} label="MP" value={@mp} max={@max_mp} />

      <!-- EXP bar -->
      <.bar fill_class="exp-bar-fill" bg="#3A2818" pct={@exp_pct} label="EXP" value={0} max={0} show_pct />
    </div>
    """
  end

  attr(:fill_class, :string, required: true)
  attr(:bg, :string, required: true)
  attr(:pct, :integer, required: true)
  attr(:label, :string, default: "")
  attr(:value, :integer, default: 0)
  attr(:max, :integer, default: 0)
  attr(:show_pct, :boolean, default: false)

  defp bar(assigns) do
    ~H"""
    <div
      class={"relative #{if @label == "", do: "h-1.5", else: "h-3.5 mb-0.5"} bar-frame overflow-hidden"}
      style={"background: #{@bg};"}
    >
      <div
        class={"absolute inset-y-0 left-0 #{@fill_class} rounded-r"}
        style={"width: #{@pct}%; transition: width 0.4s ease-out;"}
      >
      </div>
      <%= if @label != "" do %>
        <div class="absolute inset-0 flex items-center justify-between px-2 text-[10px] font-bold leading-none"
             style="color: #FFF;
                    text-shadow: 0 1px 2px rgba(0,0,0,0.95), 0 0 1px rgba(0,0,0,0.8);">
          <span class="tracking-wider" style="color: #fcd34d;">{@label}</span>
          <span class="tabular-nums">
            <%= if @show_pct do %>
              {@pct}%
            <% else %>
              {@value}/{@max}
            <% end %>
          </span>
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
