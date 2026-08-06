defmodule L1jCore.PersistenceTest do
  use ExUnit.Case, async: false

  alias L1jCore.Persistence

  defp char(id),
    do: %L1jCore.Character{id: id, name: "test", x: 1.0, y: 2.0, hp: 100, max_hp: 100}

  test "save and load roundtrip" do
    Persistence.save(char("pc_1"))
    assert {:ok, %{id: "pc_1", x: 1.0, y: 2.0, hp: 100}} = Persistence.load("pc_1")
  end

  test "load returns :not_found for missing ids" do
    assert :not_found == Persistence.load("does_not_exist")
  end

  test "delete removes a snapshot" do
    Persistence.save(char("pc_2"))
    :ok = Persistence.delete("pc_2")
    assert :not_found == Persistence.load("pc_2")
  end

  test "all_ids lists saved ids" do
    Persistence.save(char("a"))
    Persistence.save(char("b"))

    ids = Persistence.all_ids()
    assert "a" in ids
    assert "b" in ids
  end

  test "save is idempotent on the same id" do
    Persistence.save(%{char("pc_3") | hp: 50})
    Persistence.save(%{char("pc_3") | hp: 80})

    {:ok, snapshot} = Persistence.load("pc_3")
    assert snapshot.hp == 80
  end
end
