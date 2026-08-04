defmodule L1jCore.MixProject do
  use Mix.Project

  def project do
    [
      app: :l1j_core,
      version: "0.1.0",
      build_path: "../../_build",
      config_path: "../../config/config.exs",
      deps_path: "../../deps",
      lockfile: "../../mix.lock",
      elixir: "~> 1.18",
      start_permanent: Mix.env() == :prod,
      deps: deps()
    ]
  end

  def application do
    [
      extra_applications: [:logger],
      mod: {L1jCore.Application, []}
    ]
  end

  defp deps do
    [
      {:phoenix_pubsub, "~> 2.2"},
      {:libcluster, "~> 3.3"},
      {:l1j_persistence, in_umbrella: true}
    ]
  end
end
