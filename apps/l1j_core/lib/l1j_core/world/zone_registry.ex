defmodule L1jCore.World.ZoneRegistry do
  @moduledoc """
  Registry of zones by id.

  Zones are static game data — defined at boot and read-only
  afterward. The registry holds them in an ETS table-backed
  map for O(1) lookup.
  """

  use GenServer

  alias L1jCore.World.Zone

  @table :l1j_zones

  # ----- client API -----

  def start_link(_opts \\ []), do: GenServer.start_link(__MODULE__, :ok, name: __MODULE__)

  @doc "Insert (or replace) a zone."
  def put(zone), do: GenServer.call(__MODULE__, {:put, zone})

  @doc "Delete a zone by id."
  def delete(id), do: GenServer.call(__MODULE__, {:delete, id})

  @doc "Fetch a zone by id (or `nil`)."
  def get(id) do
    case :ets.lookup(@table, id) do
      [{_, zone}] -> zone
      [] -> nil
    end
  end

  @doc "All zones, sorted by id."
  def all, do: :ets.tab2list(@table) |> Enum.map(fn {_, z} -> z end)

  @doc "Find the zone that contains the given world coord."
  def zone_at(x, y) do
    Enum.find(all(), &Zone.contains?(&1, x, y))
  end

  # ----- server -----

  @impl true
  def init(:ok) do
    :ets.new(@table, [:set, :named_table, :public, read_concurrency: true])
    {:ok, %{}}
  end

  @impl true
  def handle_call({:put, zone}, _from, state) do
    :ets.insert(@table, {zone.id, zone})
    {:reply, :ok, state}
  end

  @impl true
  def handle_call({:delete, id}, _from, state) do
    :ets.delete(@table, id)
    {:reply, :ok, state}
  end
end
