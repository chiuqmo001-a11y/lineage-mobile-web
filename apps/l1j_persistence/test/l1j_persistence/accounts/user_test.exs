defmodule L1jPersistence.Accounts.UserTest do
  use ExUnit.Case, async: true

  alias L1jPersistence.Accounts.User

  @valid_attrs %{
    email: "user@example.com",
    username: "alice",
    password_hash: String.duplicate("x", 60)
  }

  test "valid changeset" do
    changeset = User.changeset(%User{}, @valid_attrs)
    assert changeset.valid?
  end

  test "requires email" do
    attrs = Map.delete(@valid_attrs, :email)
    changeset = User.changeset(%User{}, attrs)
    refute changeset.valid?
    assert %{email: ["can't be blank"]} = errors_on(changeset)
  end

  test "validates email format" do
    attrs = %{@valid_attrs | email: "not-an-email"}
    changeset = User.changeset(%User{}, attrs)
    refute changeset.valid?
  end

  test "validates username length" do
    attrs = %{@valid_attrs | username: "ab"}
    changeset = User.changeset(%User{}, attrs)
    refute changeset.valid?
  end

  defp errors_on(changeset) do
    Ecto.Changeset.traverse_errors(changeset, fn {msg, _opts} -> msg end)
  end
end
