defmodule L1jPersistence.MixProject do
  use Mix.Project

  def project do
    [
      app: :l1j_persistence,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.18",
      start_permanent: Mix.env() == :prod,
      aliases: aliases(),
      deps: deps()
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {L1jPersistence.Application, []}
    ]
  end

  defp deps do
    [
      {:ecto, "~> 3.13"},
      {:ecto_sql, "~> 3.13"},
      {:postgrex, "~> 0.20"},
      {:telemetry, "~> 1.0"}
    ]
  end

  defp aliases do
    [
      setup: ["deps.get"],
      "ecto.setup": ["ecto.create", "ecto.migrate", "run priv/repo/seeds.exs"],
      "ecto.reset": ["ecto.drop", "ecto.setup"],
      # `test` does NOT auto-`ecto.create`. Tests that touch the DB
      # should run `mix ecto.create && mix ecto.migrate` first, or
      # use the `db:test` alias (below) which does both.
      test: ["test"],
      "db:test": ["ecto.create --quiet", "ecto.migrate --quiet", "test"]
    ]
  end
end
