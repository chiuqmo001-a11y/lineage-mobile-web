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

  alias L1jCore.World.AOIGrid
  alias L1jCore.NPC

  require Logger

  @aggro_radius 96
  @flee_hp_ratio 0.2
  @patrol_radius 64
  @combat_damage_min 2
  @combat_damage_max 6

  @spec step(NPC.t(), integer(), keyword()) ::
          {NPC.ai_state(), float(), float(), [NPC.event()]}
  def step(npc, delta_ms, opts \\ []) do
    case npc.ai_state do
      :idle -> idle(npc, delta_ms, opts)
      :patrol -> patrol(npc, delta_ms, opts)
      :aggro -> aggro(npc, delta_ms, opts)
      :combat -> combat(npc, delta_ms, opts)
      :flee -> flee(npc, delta_ms, opts)
      :dead -> {:dead, 0.0, 0.0, []}
    end
  end

  # ─── State transitions ────────────────────────────────────────────────────

  defp idle(npc, _delta_ms, opts) do
    if low_hp?(npc) do
      {:flee, 0.0, 0.0, [{:broadcast, :hp_changed, npc.id, npc.hp}]}
    else
      case nearest_pc_within(npc, @aggro_radius) do
        nil ->
          # Sit still. Sometimes transition to patrol.
          if :rand.uniform() < Keyword.get(opts, :idle_to_patrol_chance, 0.3) do
            {dx, dy} = random_direction()
            {:patrol, dx, dy, [{:transition, :patrol}]}
          else
            {:idle, 0.0, 0.0, []}
          end

        pc ->
          {:aggro, 0.0, 0.0,
           [{:transition, :aggro}, {:target, pc.id}, {:broadcast, :aggro, npc.id, pc.id}]}
      end
    end
  end

  defp patrol(npc, _delta_ms, opts) do
    case nearest_pc_within(npc, @aggro_radius) do
      nil ->
        # Wander a bit, then drift back to idle if we wander too far.
        if outside_patrol?(npc) or
             :rand.uniform() < Keyword.get(opts, :patrol_to_idle_chance, 0.4) do
          {:idle, 0.0, 0.0, [{:transition, :idle}]}
        else
          {:patrol, npc.patrol_dx, npc.patrol_dy, []}
        end

      pc ->
        {:aggro, 0.0, 0.0,
         [{:transition, :aggro}, {:target, pc.id}, {:broadcast, :aggro, npc.id, pc.id}]}
    end
  end

  defp aggro(npc, _delta_ms, _opts) do
    case find_target(npc) do
      nil ->
        # Lost target — back to idle.
        {:idle, 0.0, 0.0, [{:target, nil}, {:transition, :idle}]}

      target ->
        dx = (target.x - npc.x) / max(distance(npc, target), 1.0) * npc.speed
        dy = (target.y - npc.y) / max(distance(npc, target), 1.0) * npc.speed
        {:combat, dx, dy, [{:transition, :combat}]}
    end
  end

  defp combat(npc, _delta_ms, _opts) do
    case find_target(npc) do
      nil ->
        {:idle, 0.0, 0.0, [{:target, nil}, {:transition, :idle}]}

      target ->
        cond do
          low_hp?(npc) ->
            # Flee!
            {:flee, -npc.speed, 0.0,
             [{:transition, :flee}, {:broadcast, :flee, npc.id, target.id}]}

          distance(npc, target) > @aggro_radius * 1.5 ->
            # Target escaped.
            {:patrol, 0.0, 0.0,
             [{:transition, :patrol}, {:broadcast, :chase_lost, npc.id, target.id}]}

          true ->
            dx = (target.x - npc.x) / max(distance(npc, target), 1.0) * npc.speed
            dy = (target.y - npc.y) / max(distance(npc, target), 1.0) * npc.speed

            damage = @combat_damage_min + :rand.uniform(@combat_damage_max - @combat_damage_min)

            {:combat, dx, dy,
             [
               {:attack, npc.id, target.id, damage},
               {:broadcast, :combat, npc.id, target.id, damage}
             ]}
        end
    end
  end

  defp flee(npc, _delta_ms, _opts) do
    case find_target(npc) do
      nil ->
        # Safe — rest.
        {:idle, 0.0, 0.0,
         [{:broadcast, :safe, npc.id}, {:transition, :idle}, {:regen, npc.max_hp}]}

      target ->
        dx = -(target.x - npc.x) / max(distance(npc, target), 1.0) * npc.speed * 1.2
        dy = -(target.y - npc.y) / max(distance(npc, target), 1.0) * npc.speed * 1.2
        {:flee, dx, dy, []}
    end
  end

  # ─── Helpers ──────────────────────────────────────────────────────────────

  defp low_hp?(npc), do: npc.hp <= npc.max_hp * @flee_hp_ratio

  defp nearest_pc_within(npc, radius) do
    AOIGrid.nearby(npc.x, npc.y)
    |> Enum.filter(&(&1.id != npc.id))
    |> Enum.filter(&String.starts_with?(&1.id, "pc_"))
    |> Enum.filter(&(distance(npc, &1) <= radius))
    |> Enum.min_by(&distance(npc, &1), fn -> nil end)
  end

  defp find_target(%{target: nil}), do: nil

  defp find_target(%{target: id} = npc) do
    AOIGrid.nearby(npc.x, npc.y)
    |> Enum.find(&(&1.id == id))
  end

  defp distance(a, b), do: :math.sqrt(:math.pow(a.x - b.x, 2) + :math.pow(a.y - b.y, 2))

  defp outside_patrol?(%{patrol_home_x: nil}), do: false

  defp outside_patrol?(%{patrol_home_x: hx, patrol_home_y: hy, x: x, y: y}) do
    :math.sqrt(:math.pow(x - hx, 2) + :math.pow(y - hy, 2)) > @patrol_radius
  end

  defp random_direction do
    dx = (:rand.uniform(5) - 3) * 1.0
    dy = (:rand.uniform(3) - 2) * 1.0
    {dx, dy}
  end
end
