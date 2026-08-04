defmodule L1jCore.NPCTest do
  use ExUnit.Case, async: false

  alias L1jCore.NPC
  alias L1jCore.World.AOIGrid
  alias L1jCore.World.Registry

  setup do
    {:ok, _} = ensure_started(AOIGrid)
    AOIGrid.reset()

    # Ensure NPCRegistry is running (may have been killed by prior test cleanup)
    case Process.whereis(L1jCore.NPCRegistry) do
      nil ->
        start_supervised(
          {Registry,
           keys: :unique, name: L1jCore.NPCRegistry, partitions: System.schedulers_online()}
        )

      _ ->
        :ok
    end

    # Cleanup any leftover NPC processes from previous tests.
    for {id, _} <- Elixir.Registry.select(L1jCore.NPCRegistry, [{{:"$1", :_, :_}, [], [:"$1"]}]),
        pid = Registry.lookup_npc(id) do
      Process.exit(pid, :kill)
    end

    :ok
  end

  defp ensure_started(AOIGrid) do
    case Process.whereis(AOIGrid) do
      nil -> AOIGrid.start_link([])
      pid -> {:ok, pid}
    end
  end

  test "starts and registers itself" do
    {:ok, pid} = NPC.start_link(id: "npc_1", x: 100, y: 100)
    assert Process.alive?(pid)
    assert ^pid = Registry.lookup_npc("npc_1")
  end

  test "step casts do not crash" do
    {:ok, _} = NPC.start_link(id: "npc_2", x: 50, y: 50)
    NPC.step("npc_2", 1000)
    # Give the cast time to land.
    Process.sleep(50)
    assert is_map(NPC.get("npc_2"))
  end

  test "terminate unregisters and removes from AOI grid" do
    {:ok, pid} = NPC.start_link(id: "npc_3", x: 200, y: 200)
    Process.flag(:trap_exit, true)
    assert [%{id: "npc_3"}] = AOIGrid.nearby(200, 200)

    ref = Process.monitor(pid)
    GenServer.stop(pid, :normal)
    assert_receive {:DOWN, ^ref, :process, ^pid, _}, 200

    assert [] == AOIGrid.nearby(200, 200)
    assert nil == Registry.lookup_npc("npc_3")
  end
end
