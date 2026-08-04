defmodule L1jCore.Application do
  @moduledoc false
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # PubSub — shared instance name `L1j.PubSub` so Phoenix LiveView
      # and Channels can subscribe too. Uses PG adapter for sharded
      # partitions; one for now.
      {Phoenix.PubSub, name: L1j.PubSub, adapter: Phoenix.PubSub.PG2},
      # Per-zone world registry (in-memory)
      L1jCore.World.Registry,
      # NPC name table (Registry) — used by NPC via-tuple
      L1jCore.NPCRegistry,
      # AOI Grid — entity spatial partitioning (32px cells).
      L1jCore.World.AOIGrid,
      # Game loop ticker — drives all simulation steps
      L1jCore.World.Ticker
    ]

    opts = [strategy: :one_for_one, name: L1jCore.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
