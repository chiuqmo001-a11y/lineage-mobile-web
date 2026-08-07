defmodule L1jCore.Persistence do
  @moduledoc """
  Persistence boundary for character state.

  Today this uses an in-memory ETS table; switching to Ecto + Postgres
  is a matter of replacing the adapter functions (or moving to
  `L1jPersistence.CharacterStore`, which already has the schema).

  Every function is async-safe: read returns `:not_found` instead of
  raising; write is idempotent on the same `id`.
  """

  @table :l1j_character_persistence

  @doc "Bootstrap the ETS table. Safe to call multiple times."
  def init do
    if :ets.whereis(@table) == :undefined do
      :ets.new(@table, [:set, :public, :named_table, read_concurrency: true])
    end

    :ok
  end

  @doc "Save a character snapshot (id-keyed, last-write-wins)."
  def save(character) do
    init()
    :ets.insert(@table, {character.id, snapshot(character)})
    # Stash a separate "last_player_pos" entry so a fresh mount
    # can spawn at the player's last known world position even
    # when the WebSocket id changes between sessions.
    :ets.insert(@table, {"last_player_pos", %{x: character.x, y: character.y}})
    :ok
  end

  @doc "Load the most recent player world position."
  def load_last_pos do
    init()

    case :ets.lookup(@table, "last_player_pos") do
      [{"last_player_pos", %{x: x, y: y}}] -> {:ok, {x, y}}
      _ -> :not_found
    end
  end

  @doc "Load a character snapshot, or `:not_found`."
  def load(id) do
    init()

    case :ets.lookup(@table, id) do
      [{^id, snapshot}] -> {:ok, snapshot}
      [] -> :not_found
    end
  end

  @doc "Drop a character snapshot (idempotent)."
  def delete(id) do
    init()
    :ets.delete(@table, id)
    :ok
  end

  @doc "Return all stored character ids."
  def all_ids do
    init()
    :ets.select(@table, [{{:"$1", :_}, [], [:"$1"]}])
  end

  # Internal: convert a GenServer state into a plain map.
  defp snapshot(%L1jCore.Character{} = c) do
    %{
      id: c.id,
      name: c.name,
      x: c.x,
      y: c.y,
      hp: c.hp,
      max_hp: c.max_hp,
      mp: c.mp,
      max_mp: c.max_mp,
      level: c.level,
      inventory: c.inventory
    }
  end

  defp snapshot(other) when is_map(other), do: other
end
