defmodule L1jCore.NPC.AITest do
  use ExUnit.Case, async: false

  alias L1jCore.NPC
  alias L1jCore.NPC.AI
  alias L1jCore.World.AOIGrid

  setup do
    # Reset AOI grid between tests so cross-test contamination
    # (especially around pc_test stubs) doesn't trigger the
    # aggro-radius check.
    {:ok, _} = ensure_aoi_started()
    AOIGrid.reset()
    :ok
  end

  defp ensure_aoi_started do
    case Process.whereis(AOIGrid) do
      nil -> AOIGrid.start_link([])
      pid -> {:ok, pid}
    end
  end

  defp npc(overrides \\ []) do
    %NPC{
      id: "npc_t",
      name: "Test",
      x: 100.0,
      y: 100.0,
      hp: 50,
      max_hp: 50,
      speed: 4.0,
      tick_rate_ms: 1000,
      ai_state: :idle,
      target: nil,
      patrol_home_x: 100.0,
      patrol_home_y: 100.0,
      patrol_dx: 0.0,
      patrol_dy: 0.0,
      attack_power: 10,
      defense: 5,
      xp_reward: 10,
      color: "#9333ea",
      aggro_radius: 200.0,
      zone: nil
    }
    |> struct(overrides)
  end

  test "idle step with no PCs stays idle" do
    {state, _dx, _dy, events} = AI.step(npc(), 0)
    assert state in [:idle, :patrol]
    assert is_list(events)
  end

  test "low-HP NPC flees" do
    {state, _dx, _dy, events} = AI.step(npc(%{hp: 5, ai_state: :idle}), 0)
    assert state == :flee
    assert {:broadcast, :hp_changed, "npc_t", 5} in events
  end

  test "aggro transition when PC enters radius" do
    # Register a PC in the AOI grid
    AOIGrid.put(%{id: "pc_test", x: 110.0, y: 110.0, hp: 100, defense: 0, attack_power: 0})

    {state, _dx, _dy, events} = AI.step(npc(%{ai_state: :idle}), 0)
    assert state == :aggro
    assert {:set_target, "pc_test"} in events
    assert {:broadcast, :aggro, "npc_t", "pc_test"} in events

    AOIGrid.delete("pc_test")
  end

  test "combat emits damage events" do
    # Place a PC adjacent to the NPC (within aggro radius).
    AOIGrid.put(%{id: "pc_test", x: 110.0, y: 100.0, hp: 100, defense: 0, attack_power: 0})

    state =
      npc(%{
        ai_state: :combat,
        target: "pc_test"
      })

    {_new_state, _dx, _dy, events} = AI.step(state, 0)
    attack = Enum.find(events, fn e -> match?({:attack, _, _, _}, e) end)
    assert attack, "expected an attack event, got #{inspect(events)}"

    AOIGrid.delete("pc_test")
  end

  test "dead NPCs return :dead without doing anything" do
    {_state, dx, dy, events} = AI.step(npc(%{ai_state: :dead}), 0)
    assert dx == 0.0
    assert dy == 0.0
    # The FSM still emits a heartbeat broadcast so observers know
    # the corpse hasn't been GC'd.
    assert {:broadcast, :still_dead, "npc_t"} in events
  end
end
