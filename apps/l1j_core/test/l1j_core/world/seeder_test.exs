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

  test "roster has 5 NPCs" do
    assert Seeder.roster_size() == 5
  end

  test "seed!/1 spawns all NPCs" do
    assert :ok = Seeder.seed!()

    spawned = L1jCore.NPCRegistry |> Elixir.Registry.select([{{:"$1", :_, :_}, [], [:"$1"]}])

    assert "slime_1" in spawned
    assert "goblin_1" in spawned
    assert "orc_1" in spawned

    # They show up in the AOIGrid too.
    assert Enum.any?(AOIGrid.nearby(400, 384), &(&1.id == "slime_1"))
  end
end
