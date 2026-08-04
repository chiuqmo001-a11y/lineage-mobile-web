defmodule L1jPersistence.Repo do
  @moduledoc """
  Ecto Repo backed by PostgreSQL.

  Connection settings come from `config :l1j_persistence, L1jPersistence.Repo`
  (see `config/persistence.exs`) and can be overridden by the standard
  `DATABASE_URL` environment variable when running in release mode.
  """

  use Ecto.Repo,
    otp_app: :l1j_persistence,
    adapter: Ecto.Adapters.Postgres
end
