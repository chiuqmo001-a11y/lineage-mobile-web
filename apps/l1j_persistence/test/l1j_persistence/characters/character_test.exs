defmodule L1jPersistence.Characters.CharacterTest do
  use ExUnit.Case, async: true

  alias L1jPersistence.Characters.Character

  @valid_attrs %{
    name: "Adventurer",
    user_id: "00000000-0000-0000-0000-000000000001",
    level: 1,
    hp: 100
  }

  test "valid changeset" do
    changeset = Character.changeset(%Character{}, @valid_attrs)
    assert changeset.valid?
  end

  test "requires name" do
    attrs = Map.delete(@valid_attrs, :name)
    changeset = Character.changeset(%Character{}, attrs)
    refute changeset.valid?
  end

  test "requires user_id" do
    attrs = Map.delete(@valid_attrs, :user_id)
    changeset = Character.changeset(%Character{}, attrs)
    refute changeset.valid?
  end

  test "rejects negative level" do
    attrs = %{@valid_attrs | level: 0}
    changeset = Character.changeset(%Character{}, attrs)
    refute changeset.valid?
  end

  test "rejects negative hp" do
    attrs = %{@valid_attrs | hp: -1}
    changeset = Character.changeset(%Character{}, attrs)
    refute changeset.valid?
  end
end
