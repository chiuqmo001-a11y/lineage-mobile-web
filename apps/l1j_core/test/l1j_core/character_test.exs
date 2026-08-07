defmodule L1jCore.CharacterTest do
  use ExUnit.Case, async: false

  alias L1jCore.Character
  alias L1jCore.World.AOIGrid
  alias L1jCore.World.Registry
  alias Phoenix.PubSub

  setup do
    # Ensure registries are alive (one may have been killed by another test)
    case Process.whereis(L1jCore.CharacterRegistry) do
      nil ->
        start_supervised(
          {Elixir.Registry,
           keys: :unique, name: L1jCore.CharacterRegistry, partitions: System.schedulers_online()}
        )

      _ ->
        :ok
    end

    {:ok, _} = ensure_started(AOIGrid)
    AOIGrid.reset()

    for {id, _} <-
          Elixir.Registry.select(L1jCore.CharacterRegistry, [{{:"$1", :_, :_}, [], [:"$1"]}]),
        pid = Registry.lookup_pc(id) do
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
    {:ok, pid} = Character.start_link(id: "pc_t_1", x: 200, y: 200)
    assert Process.alive?(pid)
    assert ^pid = Registry.lookup_pc("pc_t_1")
    assert Character.get("pc_t_1").hp == 100
  end

  test "move updates AOI position" do
    {:ok, _} = Character.start_link(id: "pc_t_2", x: 100, y: 100)
    Character.move("pc_t_2", 50, 0)
    Process.sleep(20)

    # Character.move converts dx to dx*24 px, so the expected post-move
    # x is 100 + 50*24 = 1300. The previous test queried (150, 100) —
    # the spawn cell — which the put_entity fix can no longer satisfy,
    # because it now correctly clears the source cell on transition.
    nearby = AOIGrid.nearby(1300, 100) |> Enum.map(& &1.id)
    assert "pc_t_2" in nearby
  end

  test "equip updates attack_power / defense in AOI" do
    {:ok, _} = Character.start_link(id: "pc_t_3", x: 300, y: 300)

    {:ok, _} =
      Character.equip("pc_t_3", %{
        id: "sword",
        name: "Sword",
        count: 1,
        slot: :weapon,
        attack_power: 12
      })

    char = Character.get("pc_t_3")
    weapon = L1jCore.Inventory.get(char.inventory, :weapon)
    assert weapon.attack_power == 12

    [%{attack_power: ap}] = AOIGrid.nearby(300, 300)
    assert ap == 12
  end

  test "AOI entry carries the character name" do
    {:ok, _} = Character.start_link(id: "pc_t_aoi", x: 700, y: 700, name: "Guest-aoitest")

    [%{name: name} = entity] = AOIGrid.nearby(700, 700)
    assert entity.id == "pc_t_aoi"
    assert name == "Guest-aoitest"
  end

  test "broadcast_spawn publishes pc_joined with the character snapshot" do
    # init/1 fires PubSub.broadcast synchronously, but the test
    # process must subscribe first to receive the {:pc_joined, _}
    # message that init/1 sends.
    PubSub.subscribe(L1j.PubSub, "world:pc_joins")
    {:ok, _} = Character.start_link(id: "pc_t_joins", x: 800, y: 800, name: "Guest-joins")

    assert_receive {:pc_joined, snapshot}, 200
    assert snapshot.id == "pc_t_joins"
    assert snapshot.name == "Guest-joins"
    assert snapshot.x == 800
    assert snapshot.y == 800
  end

  test "damage reduces hp" do
    {:ok, _} = Character.start_link(id: "pc_t_4", x: 400, y: 400)
    Character.damage("pc_t_4", 30)
    Process.sleep(20)
    assert Character.get("pc_t_4").hp == 70
  end

  test "terminate removes from registry and AOI" do
    {:ok, pid} = Character.start_link(id: "pc_t_5", x: 500, y: 500)
    Process.flag(:trap_exit, true)

    ref = Process.monitor(pid)
    GenServer.stop(pid, :normal)
    assert_receive {:DOWN, ^ref, :process, ^pid, _}, 200

    assert nil == Registry.lookup_pc("pc_t_5")
    assert AOIGrid.nearby(500, 500) == []
  end
end
