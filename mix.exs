defmodule L1j.Umbrella.MixProject do
  use Mix.Project

  def project do
    [
      app: :l1j_live,
      version: "0.1.0",
      description: "Lineage 1 inspired browser-based MMORPG on Elixir + Phoenix LiveView.",
      source_url: "https://github.com/mikichat/l1j-web",
      homepage_url: "https://github.com/mikichat/l1j-web",
      docs: [
        main: "readme",
        extras: ["CHANGELOG.md", "ARCHITECTURE.md", "CONTRIBUTING.md"]
      ],
      apps_path: "apps",
      start_permanent: Mix.env() == :prod,
      deps: deps(),
      releases: [l1j_live: [applications: [l1j_live: :permanent, l1j_core: :permanent, l1j_persistence: :permanent]]],
      aliases: aliases(),
      listeners: [Phoenix.CodeReloader]
    ]
  end

  def cli do
    [
      preferred_envs: [precommit: :test]
    ]
  end

  defp deps do
    [
      # Cross-cutting tooling
      {:credo, "~> 1.7", only: [:dev, :test], runtime: false},
      {:dialyxir, "~> 1.4", only: [:dev], runtime: false},
      {:ex_doc, "~> 0.34", only: :dev, runtime: false}
    ]
  end

  defp aliases do
    [
      setup: ["cmd mix setup"],
      precommit: ["compile --warnings-as-errors", "deps.unlock --unused", "format", "test"]
    ]
  end
end
