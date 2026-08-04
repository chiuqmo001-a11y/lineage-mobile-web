import Config

# Ecto Repo configuration (PostgreSQL)
# Override `DATABASE_URL` env var, or set up per-env in dev.exs/test.exs/runtime.exs
if config_env() in [:dev, :test, :prod] do
  config :l1j_persistence, L1jPersistence.Repo,
    database: String.to_atom(System.get_env("DB_NAME", "l1j_web_dev")),
    username: System.get_env("DB_USER", "postgres"),
    password: System.get_env("DB_PASSWORD", "postgres"),
    hostname: System.get_env("DB_HOST", "localhost"),
    pool_size: String.to_integer(System.get_env("DB_POOL_SIZE", "10"))
end
