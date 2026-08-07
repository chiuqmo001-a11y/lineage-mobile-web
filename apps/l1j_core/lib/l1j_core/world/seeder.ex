defmodule L1jCore.World.Seeder do
  @moduledoc """
  Spawns a fixed roster of NPCs at application start so the demo
  always has something to interact with.

  Each NPC entry has a `zone` field that places it inside the
  matching Zone's rectangle. Real games would load these from
  a template table.
  """

  alias L1jCore.NPC
  alias L1jCore.World.ZoneRegistry

  # 12 NPCs across the world. Each entry is a keyword list;
  # we pass it to `NPC.start_link/1`.
  @roster [
    # Starter Field (Lv 1-9) — slimes & rats
    %{
      id: "slime_green",
      name: "Green Slime",
      hp: 25,
      attack_power: 5,
      defense: 2,
      xp: 8,
      color: "#7BD389",
      zone: :starter_field
    },
    %{
      id: "slime_red",
      name: "Red Slime",
      hp: 35,
      attack_power: 7,
      defense: 3,
      xp: 12,
      color: "#F87171",
      zone: :starter_field
    },
    %{
      id: "rat",
      name: "Giant Rat",
      hp: 18,
      attack_power: 4,
      defense: 1,
      xp: 5,
      color: "#A78BFA",
      zone: :starter_field
    },
    %{
      id: "spider",
      name: "Forest Spider",
      hp: 30,
      attack_power: 8,
      defense: 2,
      xp: 14,
      color: "#71717A",
      zone: :starter_field
    },

    # West Road (Lv 1-14) — goblins & wolves
    %{
      id: "goblin",
      name: "Goblin Scout",
      hp: 60,
      attack_power: 12,
      defense: 5,
      xp: 28,
      color: "#84CC16",
      zone: :west_road
    },
    %{
      id: "wolf",
      name: "Wolf",
      hp: 80,
      attack_power: 14,
      defense: 4,
      xp: 35,
      color: "#94A3B8",
      zone: :west_road
    },

    # West Forest (Lv 8-24) — tougher mobs
    %{
      id: "orc_warrior",
      name: "Orc Warrior",
      hp: 150,
      attack_power: 22,
      defense: 10,
      xp: 70,
      color: "#16A34A",
      zone: :west_forest
    },
    %{
      id: "troll",
      name: "Forest Troll",
      hp: 200,
      attack_power: 28,
      defense: 12,
      xp: 95,
      color: "#65A30D",
      zone: :west_forest
    },

    # West Marsh (Lv 14-30)
    %{
      id: "skeleton",
      name: "Skeleton",
      hp: 280,
      attack_power: 35,
      defense: 15,
      xp: 130,
      color: "#E5E7EB",
      zone: :west_marsh
    },
    %{
      id: "lizardman",
      name: "Lizardman",
      hp: 360,
      attack_power: 40,
      defense: 18,
      xp: 160,
      color: "#10B981",
      zone: :west_marsh
    },

    # Dragon Lair Outer (Lv 24-45)
    %{
      id: "dragon_fledgling",
      name: "Dragon Fledgling",
      hp: 600,
      attack_power: 65,
      defense: 28,
      xp: 280,
      color: "#DC2626",
      zone: :dragon_lair_outer
    },

    # Town Center (Lv 1+) — friendly NPCs
    %{
      id: "town_guard",
      name: "Town Guard",
      hp: 200,
      attack_power: 8,
      defense: 10,
      xp: 0,
      color: "#3B5BDB",
      zone: :town_center
    },
    %{
      id: "town_merchant",
      name: "Merchant",
      hp: 60,
      attack_power: 0,
      defense: 0,
      xp: 0,
      color: "#FFD700",
      zone: :town_center
    },

    # Dragon Lair Core (Lv 36+) — boss
    %{
      id: "dragon_boss",
      name: "Ancient Dragon",
      hp: 4000,
      attack_power: 180,
      defense: 90,
      xp: 1500,
      color: "#7F1D1D",
      zone: :dragon_lair_core
    }
  ]

  # Test NPCs — fixed positions around the player's spawn (512, 384) so
  # they are always inside the AOI grid window (~160 px radius) and
  # visible to a player that just landed at the default spawn. These
  # Fixed positions around the default player spawn at (2048, 2048) in
  # `:town_center`. Anchored to the player's spawn zone/area so they are
  # visible on first mount (camera viewport is 1024×768). NPC IDs are
  # prefixed with `test_` to coexist with the `@roster` NPC types in the
  # same zone without colliding on NPCRegistry keys.
  @test_npcs [
    %{
      id: "test_goblin",
      name: "Test Goblin",
      hp: 60,
      attack_power: 12,
      defense: 5,
      xp: 28,
      color: "#84CC16",
      zone: :town_center,
      x: 2120.0,
      y: 2048.0
    },
    %{
      id: "test_wolf",
      name: "Test Wolf",
      hp: 80,
      attack_power: 14,
      defense: 4,
      xp: 35,
      color: "#94A3B8",
      zone: :town_center,
      x: 2048.0,
      y: 2120.0
    },
    %{
      id: "test_slime",
      name: "Test Slime",
      hp: 25,
      attack_power: 5,
      defense: 2,
      xp: 8,
      color: "#7BD389",
      zone: :town_center,
      x: 1976.0,
      y: 2048.0
    }
  ]

  @doc "Spawn the demo NPC roster. Idempotent — already-started NPCs are skipped."
  def seed! do
    spawn_roster()
    spawn_test_npcs!()
    :ok
  end

  defp spawn_roster do
    for npc_template <- @roster do
      pos = spawn_pos_for(npc_template.zone)

      args =
        npc_template
        |> Map.put(:x, pos.x)
        |> Map.put(:y, pos.y)
        |> Enum.map(fn {k, v} -> {k, v} end)

      case NPC.start_link(args) do
        {:ok, _pid} -> :ok
        {:error, {:already_started, _pid}} -> :ok
      end
    end
  end

  @doc """
  Spawn the 3 test NPCs (fixed positions near the default player spawn
  at (512, 384) in `:west_road`). Idempotent — already-started NPCs are
  skipped. Safe to call from IEx without restarting the server.
  """
  def spawn_test_npcs! do
    for npc_template <- @test_npcs do
      args = Enum.map(npc_template, fn {k, v} -> {k, v} end)

      case NPC.start_link(args) do
        {:ok, _pid} -> :ok
        {:error, {:already_started, _pid}} -> :ok
      end
    end

    :ok
  end

  @doc "Number of NPCs in the roster (for tests)."
  def roster_size, do: length(@roster)

  @doc "Return the roster for inspection (tests / docs)."
  def roster, do: @roster

  @doc "Roster filtered by zone."
  def roster_for_zone(zone_id) do
    Enum.filter(@roster, &(&1.zone == zone_id))
  end

  defp spawn_pos_for(zone_id) do
    case ZoneRegistry.get(zone_id) do
      nil ->
        # Default fallback — world centre.
        %{x: 2048.0, y: 2048.0}

      zone ->
        # Place near zone centre with a small random offset.
        # Jitter is kept under ~256 px so the NPC always lands
        # within the central AOI cell — callers that look at the
        # AOIGrid via `nearby/2` will find it.
        {cx, cy} = L1jCore.World.Zone.centre(zone)
        jitter_x = (:rand.uniform() - 0.5) * 96.0
        jitter_y = (:rand.uniform() - 0.5) * 96.0
        %{x: cx + jitter_x, y: cy + jitter_y}
    end
  end
end
