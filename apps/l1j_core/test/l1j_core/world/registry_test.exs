defmodule L1jCore.World.RegistryTest do
  use ExUnit.Case, async: false

  alias L1jCore.World.Registry

  setup do
    {:ok, _} = ensure_started(Registry)
    # World.Registry is a GenServer; reset state by unregistering all PCs.
    Registry.list_pcs() |> Enum.each(&Registry.unregister_pc/1)
    :ok
  end

  defp ensure_started(Registry) do
    case Process.whereis(Registry) do
      nil -> Registry.start_link([])
      pid -> {:ok, pid}
    end
  end

  test "register/lookup/unregister PC roundtrip" do
    fake_pid = spawn(fn -> Process.sleep(:infinity) end)
    assert :ok = Registry.register_pc("pc_1", fake_pid)
    assert ^fake_pid = Registry.lookup_pc("pc_1")
    assert :ok = Registry.unregister_pc("pc_1")
    assert nil == Registry.lookup_pc("pc_1")
    Process.exit(fake_pid, :kill)
  end

  test "register/lookup NPC roundtrip" do
    fake_pid = spawn(fn -> Process.sleep(:infinity) end)
    assert :ok = Registry.register_npc("npc_1", fake_pid)
    assert ^fake_pid = Registry.lookup_npc("npc_1")
    assert :ok = Registry.unregister_npc("npc_1")
    Process.exit(fake_pid, :kill)
  end

  test "list_pcs returns currently registered ids" do
    fake_pid = spawn(fn -> Process.sleep(:infinity) end)
    Registry.register_pc("a", fake_pid)
    Registry.register_pc("b", fake_pid)
    assert ["a", "b"] == Enum.sort(Registry.list_pcs())
    Registry.unregister_pc("a")
    assert ["b"] == Registry.list_pcs()
    Process.exit(fake_pid, :kill)
  end
end
