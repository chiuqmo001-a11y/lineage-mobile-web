defmodule L1jPersistence.Characters.Character do
  @moduledoc """
  Persisted player character. Runtime state (position, hp) is
  in-memory in `L1jCore.Character`; this schema is the
  saved-to-database form.
  """

  use Ecto.Schema
  import Ecto.Changeset

  @primary_key {:id, :binary_id, autogenerate: true}
  @foreign_key_type :binary_id

  schema "characters" do
    field(:name, :string)
    field(:level, :integer, default: 1)
    field(:xp, :integer, default: 0)
    field(:hp, :integer, default: 100)
    field(:max_hp, :integer, default: 100)
    field(:mp, :integer, default: 50)
    field(:max_mp, :integer, default: 50)
    field(:zone_id, :string, default: "starting")
    field(:x, :float, default: 512.0)
    field(:y, :float, default: 384.0)
    field(:inventory_json, :map, default: %{})
    field(:last_seen_at, :utc_datetime)

    belongs_to(:user, L1jPersistence.Accounts.User)

    timestamps()
  end

  def changeset(character, attrs \\ %{}) do
    character
    |> cast(attrs, [
      :name,
      :user_id,
      :level,
      :xp,
      :hp,
      :max_hp,
      :mp,
      :max_mp,
      :zone_id,
      :x,
      :y,
      :inventory_json,
      :last_seen_at
    ])
    |> validate_required([:name, :user_id])
    |> validate_number(:level, greater_than_or_equal_to: 1)
    |> validate_number(:hp, greater_than_or_equal_to: 0)
    |> unique_constraint(:name)
    |> foreign_key_constraint(:user_id)
  end
end
