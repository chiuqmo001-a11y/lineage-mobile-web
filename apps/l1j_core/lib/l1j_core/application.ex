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
        topology ->
          [{Cluster.Supervisor, [topology, [name: L1jCore.ClusterSupervisor]]} | base_children]
      end

    opts = [strategy: :one_for_one, name: L1jCore.Supervisor]

    # Start phases are declared in `mix.exs`'s `application/0` callback
    # (the canonical location since Elixir 1.6). Returning them from
    # `Application.start/2` directly is supported but secondary — if
    # they disagree, mix.exs wins. Keep these in sync.
    Supervisor.start_link(children, opts)
  end

  # After start, optionally seed the demo NPC roster.
  # Skipped in :test to keep test runs deterministic.
  #
  # NOTE: OTP's application_starter invokes `start_phase/3`
  # (phase, type, args), NOT `start_phase/2`. The previous 2-arity
  # definitions never matched the runtime call (which passes
  # `[:zones, :normal, []]`), so the OTP starter raised `:undef` and
  # the whole supervision tree crashed silently — no zones, no NPCs.
  @impl true
  def start_phase(:seed_npcs, _type, _args) do
    if Application.get_env(:l1j_core, :seed_npcs, false) do
      L1jCore.World.Seeder.seed!()
    end

    :ok
  end

  # Install default zone layout. Always runs.
  @impl true
  def start_phase(:zones, _type, _args) do
    L1jCore.World.ZonePresets.install_all()
    :ok
  end

  @impl true
  def start_phase(_phase, _type, _args), do: :ok
end
