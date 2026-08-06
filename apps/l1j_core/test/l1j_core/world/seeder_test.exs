defmodule L1jCore.World.SeederTest do
  use ExUnit.Case, async: false

  alias L1jCore.NPC
  alias L1jCore.World.AOIGrid
  alias L1jCore.World.Seeder

  setup do
    case Process.whereis(L1jCore.NPCRegistry) do
      nil ->
        start_supervised(
          {Elixir.Registry,
           keys: :unique, name: L1jCore.NPCRegistry, partitions: System.schedulers_online()}
        )

      _ ->
        :ok
    end

    # Make sure ZoneRegistry is up with presets installed.
    case Process.whereis(L1jCore.World.ZoneRegistry) do
      nil -> {:ok, _} = L1jCore.World.ZoneRegistry.start_link([])
      _ -> :ok
    end

    L1jCore.World.ZonePresets.install_all()

    {:ok, _} = ensure_started(AOIGrid)
    AOIGrid.reset()

    # Cleanup any leftover NPCs
    for {id, _} <- Elixir.Registry.select(L1jCore.NPCRegistry, [{{:"$1", :_, :_}, [], [:"$1"]}]),
        pid = L1jCore.World.Registry.lookup_npc(id) do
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

  test "roster has 12 NPCs" do
    assert Seeder.roster_size() == 12
  end

  test "seed!/1 spawns all NPCs" do
    assert :ok = Seeder.seed!()

    spawned = L1jCore.NPCRegistry |> Elixir.Registry.select([{{:"$1", :_, :_}, [], [:"$1"]}])

    # Each NPC id should be present.
    for npc <- Seeder.roster() do
      assert npc.id in spawned, "expected #{npc.id} in spawned list"
    end

    # Each NPC process holds its position; we look it up and check
    # it's within the AOIGrid near its declared zone.
    alias L1jCore.World.ZoneRegistry
    alias L1jCore.World.Zone

    for npc <- Seeder.roster() do
      zone = ZoneRegistry.get(npc.zone)
      assert zone, "zone #{npc.zone} for #{npc.id} not registered"
      {cx, cy} = Zone.centre(zone)

      case L1jCore.World.Registry.lookup_npc(npc.id) do
        nil ->
          flunk("NPC #{npc.id} not found in World.Registry")

        pid when is_pid(pid) ->
          npc_struct = GenServer.call(pid, :snapshot)

          assert Enum.any?(AOIGrid.nearby(cx, cy), &(&1.id == npc.id)),
                 "expected #{npc.id} in AOIGrid at zone #{inspect(npc.zone)} centre (#{cx}, #{cy}); NPC at (#{npc_struct.x}, #{npc_struct.y})"
      end
    end
  end

  test "each NPC template has a zone" do
    for npc <- Seeder.roster() do
      assert npc.zone, "expected npc #{npc.id} to declare a zone"
    end
  end

  test "roster_for_zone/1 filters by zone" do
    starter = Seeder.roster_for_zone(:starter_field)
    assert length(starter) == 4
    assert Enum.all?(starter, &(&1.zone == :starter_field))

    dragon_core = Seeder.roster_for_zone(:dragon_lair_core)
    assert length(dragon_core) == 1
    assert hd(dragon_core).id == "dragon_boss"
  end
end
