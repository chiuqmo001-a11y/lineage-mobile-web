import Config

# Application generator config (phx.new generators)
config :l1j_live,
  generators: [context_app: :l1j_core]

# Phoenix endpoint
config :l1j_live, L1jLive.Endpoint,
  url: [host: "localhost"],
  adapter: Bandit.PhoenixAdapter,
  render_errors: [
    formats: [json: L1jLive.ErrorJSON],
    layout: false
  ],
  pubsub_server: L1j.PubSub,
  live_view: [signing_salt: "aKhNitm/"]

# Persistence — Ecto Repo
import_config "persistence.exs"

# Tell ecto where to find Repos
config :l1j_persistence, ecto_repos: [L1jPersistence.Repo]

# Cluster topology (libcluster)
import_config "cluster.exs"

if config_env() == :dev do
  config :esbuild,
    version: "0.25.0",
    default: [
      args: ~w(js/app.js --bundle --target=es2020 --outdir=../priv/static/assets),
      cd: Path.expand("../apps/l1j_live/assets", __DIR__),
      env: %{NODE_PATH: Path.expand("../deps", __DIR__)}
    ]

  # file_system (live-reload) needs inotify-tools on Linux.
  # Disable in dev if it's not available to avoid noise.
  if System.find_executable("inotifywait") == nil do
    # Use System.cmd to avoid IO.warn side-effects during compile.
    System.cmd("sh", [
      "-c",
      "echo '[l1j-web] inotify-tools not installed — Phoenix live-reload disabled.'"
    ])

    config :phoenix_live_reload, disabled: true
  end
end

# Configure Elixir's Logger
config :logger, :default_formatter,
  format: "$time $metadata[$level] $message\n",
  metadata: [:request_id]

# Use Jason for JSON parsing in Phoenix
config :phoenix, :json_library, Jason

# Game loop tick (50ms = 20Hz)
config :l1j_core, :tick_ms, 50

# Import environment specific config. This must remain at the bottom
# of this file so it overrides the configuration defined above.
import_config "#{config_env()}.exs"
