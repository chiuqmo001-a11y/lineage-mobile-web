defmodule L1jCore.Application do
  @moduledoc false
  use Application

  @impl true
  def start(_type, _args) do
    base_children = [
      # PubSub — shared instance name `L1j.PubSub` so Phoenix LiveView
      # and Channels can subscribe too. Uses PG adapter for sharded
      # partitions; one for now.
      {Phoenix.PubSub, name: L1j.PubSub, adapter: Phoenix.PubSub.PG2},
      # Per-zone world registry (in-memory)
      L1jCore.World.Registry,
      # NPC name table (Registry) — used by NPC via-tuple
      L1jCore.NPCRegistry,
      # Character name table (Registry) — used by Character via-tuple
      L1jCore.CharacterRegistry,
      # Zone registry GenServer — zone descriptors.
      L1jCore.World.ZoneRegistry,
      # Party registry GenServer — shared XP / chat groups.
      L1jCore.Party,
      # AOI Grid — entity spatial partitioning (32px cells).
      L1jCore.World.AOIGrid,
      # Game loop ticker — drives all simulation steps
      L1jCore.World.Ticker
    ]

    children =
      case Application.get_env(:l1j_core, :cluster_topology, []) do
        [] -> base_children
        topology -> [{Cluster.Supervisor, topology} | base_children]
      end

    opts = [strategy: :one_for_one, name: L1jCore.Supervisor]
    Supervisor.start_link(children, opts)
  end

  # After start, optionally seed the demo NPC roster.
  # Skipped in :test to keep test runs deterministic.
  def start_phase(:seed_npcs, :ok) do
    if Application.get_env(:l1j_core, :seed_npcs, false) do
      L1jCore.World.Seeder.seed!()
    end

    :ok
  end

  # Install default zone layout. Always runs.
  def start_phase(:zones, :ok) do
    L1jCore.World.ZonePresets.install_all()
    :ok
  end

  def start_phase(_, _), do: :ok
end
