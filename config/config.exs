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
