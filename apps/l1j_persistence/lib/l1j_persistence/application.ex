defmodule L1jPersistence.Application do
  @moduledoc false
  use Application

  @impl true
  def start(_type, _args) do
    children = [
      L1jPersistence.Repo
    ]

    opts = [strategy: :one_for_one, name: L1jPersistence.Supervisor]
    Supervisor.start_link(children, opts)
  end
end
