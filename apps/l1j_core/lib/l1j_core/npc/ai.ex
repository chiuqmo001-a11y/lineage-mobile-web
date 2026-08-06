defmodule L1jCore.NPC.AI do
  @moduledoc """
  Finite state machine for NPC behavior.

  States: `:idle → :patrol → :aggro → :combat → :flee → :dead`

  Each state's `step/3` returns `{next_state, delta_x, delta_y}` (or
  `:no_change`) plus a list of broadcast events.

  Behaviors are tiny on purpose: the goal here is to demonstrate the
  FSM plumbing and provide a starting point. Tuning the numbers
  (aggro radius, flee HP threshold, patrol radius) lives here so
  individual NPC templates can override them.
  """

  alias L1jCore.Combat
  alias L1jCore.World.AOIGrid

  require Logger

  @aggro_radius 200.0
  @low_hp_ratio 0.30
  @combat_damage_min 3
  @combat_damage_max 10
  @patrol_radius 100.0

  @doc "Single tick of the FSM."
  def step(npc, delta_ms, opts \\ []) do
    case npc.ai_state do
      :idle -> idle(npc, delta_ms, opts)
      :patrol -> patrol(npc, delta_ms, opts)
      :aggro -> aggro(npc, delta_ms, opts)
      :combat -> combat(npc, delta_ms, opts)
      :flee -> flee(npc, delta_ms, opts)
      :dead -> {:no_change, 0.0, 0.0, [{:broadcast, :still_dead, npc.id}]}
    end
  end

  # ─── idle ──────────────────────────────────────────────────────────────────
  # Loiter around spawn; if a PC wanders into aggro radius, transition to :aggro.
  # If HP < low_hp threshold → :flee.

  defp idle(npc, _delta_ms, opts) do
    cond do
      low_hp?(npc) ->
        {:flee, 0.0, 0.0, [{:broadcast, :hp_changed, npc.id, npc.hp}]}

      pc = nearest_pc_within(npc, npc.aggro_radius || @aggro_radius) ->
        {:aggro, 0.0, 0.0,
         [
           {:broadcast, :aggro, npc.id, pc.id},
           {:set_target, pc.id}
         ]}

      true ->
        handle_idle_wander(npc, opts)
    end
  end

  defp handle_idle_wander(_npc, _opts) do
    {:patrol, 0.0, 0.0, [{:broadcast, :idle_wander, "lurking"}]}
  end

  # ─── patrol ────────────────────────────────────────────────────────────────

  defp patrol(npc, _delta_ms, opts) do
    cond do
      low_hp?(npc) ->
        {:flee, 0.0, 0.0, [{:broadcast, :hp_changed, npc.id, npc.hp}]}

      pc = nearest_pc_within(npc, npc.aggro_radius || @aggro_radius) ->
        {:aggro, 0.0, 0.0,
         [
           {:broadcast, :aggro, npc.id, pc.id},
           {:set_target, pc.id}
         ]}

      true ->
        dx = npc.patrol_dx * npc.speed
        dy = npc.patrol_dy * npc.speed

        # Bounce off patrol_home boundary.
        {dx, dy, patrol_dx, patrol_dy} =
          clamp_to_home(npc, dx, dy, npc.patrol_dx, npc.patrol_dy, opts)

        {:patrol, dx, dy,
         [
           {:set_patrol_dir, patrol_dx, patrol_dy},
           {:broadcast, :patrolling, npc.id}
         ]}
    end
  end

  defp clamp_to_home(npc, dx, dy, pdx, pdy, _opts) do
    hx = npc.patrol_home_x || npc.x
    hy = npc.patrol_home_y || npc.y
    radius = npc.patrol_radius || @patrol_radius

    cond do
      npc.x + dx < hx - radius ->
        {0.0, 0.0, 1.0, 0.0}

      npc.x + dx > hx + radius ->
        {0.0, 0.0, -1.0, 0.0}

      npc.y + dy < hy - radius ->
        {0.0, 0.0, 0.0, 1.0}

      npc.y + dy > hy + radius ->
        {0.0, 0.0, 0.0, -1.0}

      true ->
        {dx, dy, pdx, pdy}
    end
  end

  # ─── aggro ─────────────────────────────────────────────────────────────────

  defp aggro(npc, _delta_ms, _opts) do
    target = find_target(npc)

    cond do
      target == nil ->
        {:idle, 0.0, 0.0, [{:broadcast, :lost_target, npc.id}]}

      distance(npc, target) > (npc.aggro_radius || @aggro_radius) * 1.5 ->
        {:patrol, 0.0, 0.0, [{:broadcast, :lost_target, npc.id}]}

      true ->
        # Move toward target; if we're close enough, enter combat.
        if distance(npc, target) <= 32.0 do
          {:combat, 0.0, 0.0, [{:broadcast, :engage, npc.id, target.id}]}
        else
          dx = (target.x - npc.x) / max(distance(npc, target), 1.0) * npc.speed
          dy = (target.y - npc.y) / max(distance(npc, target), 1.0) * npc.speed
          {:aggro, dx, dy, [{:broadcast, :chasing, npc.id, target.id}]}
        end
    end
  end

  # ─── combat ────────────────────────────────────────────────────────────────

  defp combat(npc, _delta_ms, _opts) do
    target = find_target(npc)

    cond do
      target == nil ->
        {:idle, 0.0, 0.0, [{:broadcast, :target_lost, npc.id}]}

      low_hp?(npc) ->
        {:flee, 0.0, 0.0,
         [
           {:broadcast, :fleeing, npc.id},
           {:broadcast, :hp_changed, npc.id, npc.hp}
         ]}

      distance(npc, target) > 48.0 ->
        # Target moved out of melee range — chase.
        dx = (target.x - npc.x) / max(distance(npc, target), 1.0) * npc.speed
        dy = (target.y - npc.y) / max(distance(npc, target), 1.0) * npc.speed
        {:aggro, dx, dy, [{:broadcast, :re_chase, npc.id, target.id}]}

      true ->
        # Attack.
        {damage, _is_crit, _new_hp, _dead?} =
          Combat.resolve(
            %{
              attack_power: npc.attack_power || 10,
              damage_variance: @combat_damage_max - @combat_damage_min
            },
            %{defense: target.defense || 0, hp: target.hp || 100}
          )

        dx = 0.0
        dy = 0.0

        {:combat, dx, dy,
         [
           {:attack, npc.id, target.id, damage}
         ]}
    end
  end

  # ─── flee ──────────────────────────────────────────────────────────────────

  defp flee(npc, _delta_ms, _opts) do
    target = find_target(npc)

    {dx, dy} =
      if target do
        # Run *away* from target.
        dist = max(distance(npc, target), 1.0)
        {-((target.x - npc.x) / dist) * npc.speed, -((target.y - npc.y) / dist) * npc.speed}
      else
        {0.0, 0.0}
      end

    if npc.hp < npc.max_hp * 0.10 do
      {:dead, dx, dy,
       [{:broadcast, :died, npc.id}, {:broadcast, :xp_drop, npc.id, npc.xp_reward}]}
    else
      {:flee, dx, dy, [{:broadcast, :running, npc.id}]}
    end
  end

  # ─── helpers ───────────────────────────────────────────────────────────────

  defp low_hp?(%{hp: hp, max_hp: max_hp}) when max_hp > 0, do: hp / max_hp < @low_hp_ratio
  defp low_hp?(_), do: false

  defp distance(a, b), do: :math.sqrt((a.x - b.x) ** 2 + (a.y - b.y) ** 2)

  defp nearest_pc_within(npc, radius) do
    AOIGrid.nearby(npc.x, npc.y)
    |> Enum.filter(fn e ->
      e.id != npc.id and String.starts_with?(e.id, "pc_") and
        distance(npc, e) <= radius
    end)
    |> Enum.min_by(&distance(npc, &1), fn -> nil end)
  end

  defp find_target(npc) do
    case npc.target do
      nil ->
        nearest_pc_within(npc, npc.aggro_radius || @aggro_radius)

      _ ->
        # Refresh target from grid.
        AOIGrid.nearby(npc.x, npc.y)
        |> Enum.find(fn e -> e.id == npc.target end)
    end
  end
end
