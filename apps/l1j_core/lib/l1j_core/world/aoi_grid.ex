defmodule L1jCore.World.AOIGrid do
  @moduledoc """
  Area-Of-Interest grid partitioning for a zone.

  Splits a rectangular zone into `NxN` cells and lets callers ask which
  entities are visible from a given position. Used to make PubSub
  fan-out scale: a single PC only subscribes to its own cell plus the
  8 adjacent cells instead of the entire zone.

  Each entity has at minimum `{id, x, y}`. Cells are determined by
  `floor(x / cell_size)`, `floor(y / cell_size)`.

  Current implementation is a small in-memory GenServer holding a
  dictionary keyed by cell coordinate. For 5,000+ entities per zone
  swap to ETS for non-blocking reads.
  """

  use GenServer

  @default_cell_size 32

  # Server ----------------------------------------------------------------

  def start_link(opts \\ []) do
    cell_size = Keyword.get(opts, :cell_size, @default_cell_size)
    GenServer.start_link(__MODULE__, %{cell_size: cell_size, cells: %{}}, name: __MODULE__)
  end

  @impl true
  def init(state), do: {:ok, state}

  @impl true
  def handle_call({:put, entity}, _from, state) do
    cells = put_entity(state.cells, state.cell_size, entity)
    {:reply, :ok, %{state | cells: cells}}
  end

  def handle_call({:delete, id}, _from, state) do
    cells = delete_entity(state.cells, id)
    {:reply, :ok, %{state | cells: cells}}
  end

  def handle_call({:nearby, x, y}, _from, state) do
    {:reply, nearby(state.cells, state.cell_size, x, y), state}
  end

  def handle_call({:cell_of, x, y}, _from, state) do
    {:reply, cell_of(state.cell_size, x, y), state}
  end

  def handle_call(:reset, _from, state) do
    {:reply, :ok, %{state | cells: %{}}}
  end

  # Public API ------------------------------------------------------------

  @doc "Insert or update an entity. Entity must have `:id`, `:x`, `:y`."
  def put(entity), do: GenServer.call(__MODULE__, {:put, entity})

  @doc "Remove an entity by id."
  def delete(id), do: GenServer.call(__MODULE__, {:delete, id})

  @doc "Return entities visible from `(x, y)` (own cell + 8 neighbours)."
  def nearby(x, y), do: GenServer.call(__MODULE__, {:nearby, x, y})

  @doc "Return the cell coordinate for `(x, y)`."
  def cell_of(x, y), do: GenServer.call(__MODULE__, {:cell_of, x, y})

  @doc "Reset the grid (used by tests)."
  def reset, do: GenServer.call(__MODULE__, :reset)

  # Internals -------------------------------------------------------------

  defp put_entity(cells, cell_size, %{id: id, x: x, y: y} = entity) do
    key = cell_of(cell_size, x, y)
    list = Map.get(cells, key, [])

    list =
      case Enum.find_index(list, &(&1.id == id)) do
        nil -> list ++ [entity]
        idx -> List.replace_at(list, idx, entity)
      end

    Map.put(cells, key, list)
  end

  defp delete_entity(cells, id) do
    Enum.reduce(cells, %{}, fn {key, list}, acc ->
      filtered = Enum.reject(list, &(&1.id == id))

      if filtered == [] do
        acc
      else
        Map.put(acc, key, filtered)
      end
    end)
  end

  defp delete_entity(cells, id) do
    Enum.reduce(cells, %{}, fn {key, list}, acc ->
      filtered = Enum.reject(list, &(&1.id == id))

      if filtered == [] do
        acc
      else
        Map.put(acc, key, filtered)
      end
    end)
  end

  defp nearby(cells, cell_size, x, y) do
    {cx, cy} = cell_of(cell_size, x, y)

    for dx <- -1..1, dy <- -1..1, reduce: [] do
      acc -> acc ++ Map.get(cells, {cx + dx, cy + dy}, [])
    end
  end

  defp cell_of(cell_size, x, y) do
    {trunc(Float.floor(x / cell_size)), trunc(Float.floor(y / cell_size))}
  end
end
