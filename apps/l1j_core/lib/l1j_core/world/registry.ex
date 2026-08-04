defmodule L1jCore.World.Registry do
  @moduledoc """
  In-memory registry of all live entities (PCs + NPCs) keyed by entity id.

  Replaces the global mutable maps in the original l1j-en Java server.
  Each entity is its own process (Character/Npc gen_servers), so this
  registry is a thin `:via` lookup. In production, swap with
  `Registry` (distributed) or `L1j.EntityRegistry` sharded variant.
  """

  use GenServer

  @name __MODULE__

  def start_link(_), do: GenServer.start_link(__MODULE__, %{}, name: @name)

  @impl true
  def init(_), do: {:ok, %{pcs: %{}, npcs: %{}}}

  @impl true
  def handle_call({:register_pc, id, pid}, _from, state) do
    {:reply, :ok, put_in(state, [:pcs, id], pid)}
  end

  def handle_call({:register_npc, id, pid}, _from, state) do
    {:reply, :ok, put_in(state, [:npcs, id], pid)}
  end

  def handle_call({:unregister_pc, id}, _from, state) do
    {:reply, :ok, update_in(state, [:pcs], &Map.delete(&1, id))}
  end

  def handle_call({:unregister_npc, id}, _from, state) do
    {:reply, :ok, update_in(state, [:npcs], &Map.delete(&1, id))}
  end

  def handle_call({:lookup_pc, id}, _from, state) do
    {:reply, Map.get(state.pcs, id), state}
  end

  def handle_call({:lookup_npc, id}, _from, state) do
    {:reply, Map.get(state.npcs, id), state}
  end

  def handle_call({:list_pcs}, _from, state) do
    {:reply, Map.keys(state.pcs), state}
  end

  # Public API
  def register_pc(id, pid), do: GenServer.call(@name, {:register_pc, id, pid})
  def register_npc(id, pid), do: GenServer.call(@name, {:register_npc, id, pid})
  def unregister_pc(id), do: GenServer.call(@name, {:unregister_pc, id})
  def unregister_npc(id), do: GenServer.call(@name, {:unregister_npc, id})
  def lookup_pc(id), do: GenServer.call(@name, {:lookup_pc, id})
  def list_pcs, do: GenServer.call(@name, {:list_pcs})
  def lookup_npc(id), do: GenServer.call(@name, {:lookup_npc, id})
end
