defmodule L1jCore.World.ZoneRegistryTest do
  use ExUnit.Case, async: false

  alias L1jCore.World.Zone
  alias L1jCore.World.ZoneRegistry

  setup do
    # Make sure the registry is running.
    case Process.whereis(ZoneRegistry) do
      nil -> {:ok, _} = ZoneRegistry.start_link([])
      _ -> :ok
    end

    # Tests use unique zone ids so they don't collide with the
    # application-level presets or with each other.
    :ok
  end

  defp test_zone(id, x, y) do
    %Zone{id: id, name: Atom.to_string(id), x: x, y: y, w: 100, h: 100}
  end

  test "put/1 and get/1 roundtrip" do
    z = test_zone(:zr_put_get_roundtrip, 100_000, 100_000)
    :ok = ZoneRegistry.put(z)
    assert ZoneRegistry.get(:zr_put_get_roundtrip) == z
  end

  test "get/1 returns nil for unknown" do
    assert ZoneRegistry.get(:zr_unknown_zone_xyz) == nil
  end

  test "zone_at/2 finds the zone for a coord" do
    # Use very large coordinates that won't collide with the
    # default 3×3 grid of preset zones (which spans 0..4096).
    :ok = ZoneRegistry.put(test_zone(:zr_a, 100_000, 100_000))
    :ok = ZoneRegistry.put(test_zone(:zr_b, 200_000, 200_000))

    assert ZoneRegistry.zone_at(100_050, 100_050).id == :zr_a
    assert ZoneRegistry.zone_at(200_050, 200_050).id == :zr_b
    assert ZoneRegistry.zone_at(500_000, 500_000) == nil
  end
end
