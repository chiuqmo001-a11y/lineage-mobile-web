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
      mod: {L1jCore.Application, []},
      # Start phases — run sequentially after the supervision tree is
      # up. `:zones` MUST run before any spawn code that looks up zones
      # (`ZoneRegistry.get/1`); without it `default_spawn_xy/0` falls
      # back to a hard-coded (512, 384) and the NPC seeder places mobs
      # at (2048, 2048) — leaving the player ~1500 px from any NPC.
      # `:seed_npcs` then populates the demo roster once zones exist.
      # The corresponding callbacks live in `L1jCore.Application.start_phase/2`.
      start_phases: [{:zones, []}, {:seed_npcs, []}]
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
