defmodule L1jPersistence.Repo.Migrations.CreateCharacters do
  use Ecto.Migration

  def change do
    create table(:characters, primary_key: false) do
      add :id, :binary_id, primary_key: true
      add :name, :string, null: false
      add :level, :integer, default: 1, null: false
      add :xp, :integer, default: 0, null: false
      add :hp, :integer, default: 100, null: false
      add :max_hp, :integer, default: 100, null: false
      add :mp, :integer, default: 50, null: false
      add :max_mp, :integer, default: 50, null: false
      add :zone_id, :string, default: "starting", null: false
      add :x, :float, default: 512.0, null: false
      add :y, :float, default: 384.0, null: false
      add :inventory_json, :map, default: %{}
      add :last_seen_at, :utc_datetime

      add :user_id, references(:users, type: :binary_id, on_delete: :delete_all), null: false

      timestamps(type: :utc_datetime)
    end

    create unique_index(:characters, [:name])
    create index(:characters, [:user_id])
    create index(:characters, [:zone_id])
  end
end