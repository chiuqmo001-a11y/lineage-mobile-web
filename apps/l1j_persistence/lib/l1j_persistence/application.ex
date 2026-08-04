defmodule L1jPersistence.Application do
  @moduledoc false
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      # Repo intentionally NOT started here. The Repo only needs to
      # be running for `mix ecto.*` tasks or runtime query usage.
      # Tests that don't touch the DB avoid the connection-refused
      # boot. Call `L1jPersistence.Repo` (which auto-starts) or
      # add it to a supervisor when you actually need the pool.
    ]

    opts = [strategy: :one_for_one, name: L1jPersistence.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
