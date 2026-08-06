defmodule L1jCore.World.ZonePresets do
  @moduledoc """
  Default zone layout. World is 4096×4096, divided into 9 zones
  (3×3 grid, each 1365×1365).

  Zones are inserted into the registry at boot by
  `L1jCore.Application.start_phase(:zones, ...)`.
  """

  alias L1jCore.World.Zone

  @spec list() :: [Zone.t()]
  def list do
    [
      %Zone{
        id: :town_center,
        name: "Talking Island — Town",
        x: 1365,
        y: 1365,
        w: 1365,
        h: 1365,
        safe: true,
        pvp: false,
        min_level: 1,
        max_level: 99,
        adjacent: [:starter_field, :west_road]
      },
      %Zone{
        id: :starter_field,
        name: "Starter Field",
        x: 0,
        y: 1365,
        w: 1365,
        h: 1365,
        safe: false,
        pvp: false,
        min_level: 1,
        max_level: 9,
        adjacent: [:town_center]
      },
      %Zone{
        id: :west_road,
        name: "West Road",
        x: 0,
        y: 0,
        w: 1365,
        h: 1365,
        safe: false,
        pvp: false,
        min_level: 1,
        max_level: 14,
        adjacent: [:town_center, :west_forest]
      },
      %Zone{
        id: :west_forest,
        name: "West Forest",
        x: 0,
        y: 2730,
        w: 1365,
        h: 1366,
        safe: false,
        pvp: true,
        min_level: 8,
        max_level: 24,
        adjacent: [:west_road, :west_marsh]
      },
      %Zone{
        id: :west_marsh,
        name: "West Marsh",
        x: 1365,
        y: 0,
        w: 1365,
        h: 1365,
        safe: false,
        pvp: true,
        min_level: 14,
        max_level: 30,
        adjacent: [:west_forest]
      },
      %Zone{
        id: :north_steppe,
        name: "North Steppe",
        x: 1365,
        y: 2730,
        w: 1365,
        h: 1366,
        safe: false,
        pvp: true,
        min_level: 16,
        max_level: 36,
        adjacent: [:west_forest, :dragon_lair_outer]
      },
      %Zone{
        id: :dragon_lair_outer,
        name: "Dragon Lair — Outer",
        x: 2730,
        y: 0,
        w: 1366,
        h: 1365,
        safe: false,
        pvp: true,
        min_level: 24,
        max_level: 45,
        adjacent: [:west_marsh, :dragon_lair_core]
      },
      %Zone{
        id: :dragon_lair_core,
        name: "Dragon Lair — Core",
        x: 2730,
        y: 1365,
        w: 1366,
        h: 1365,
        safe: false,
        pvp: true,
        min_level: 36,
        max_level: 99,
        adjacent: [:dragon_lair_outer]
      },
      %Zone{
        id: :desert_outpost,
        name: "Desert Outpost",
        x: 2730,
        y: 2730,
        w: 1366,
        h: 1366,
        safe: true,
        pvp: false,
        min_level: 1,
        max_level: 99,
        adjacent: [:north_steppe, :dragon_lair_core]
      }
    ]
  end

  @spec install_all() :: :ok
  def install_all do
    for zone <- list(), do: L1jCore.World.ZoneRegistry.put(zone)
    :ok
  end

  @spec default_spawn() :: Zone.t()
  def default_spawn, do: L1jCore.World.ZoneRegistry.get(:town_center)
end
