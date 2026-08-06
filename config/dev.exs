import Config

# For development, we disable any cache and enable
# debugging and code reloading.
config :l1j_live, L1jLive.Endpoint,
  http: [ip: {127, 0, 0, 1}],
  check_origin: false,
  code_reloader: true,
  debug_errors: true,
  secret_key_base: "7wQBdc0wjVMkuKsOQHZCsI1vYjaHC3PcuLnNaCvs5ev2I3YNmKpSDxvzP54GHUT4",
  watchers: []

config :l1j_live, dev_routes: true

config :logger, :default_formatter, format: "[$level] $message\n"

config :phoenix, :plug_init_mode, :runtime
config :phoenix, :stacktrace_depth, 20

# Game-loop cadence
config :l1j_core, :tick_ms, 50
config :l1j_core, :npc_tick_ms, 1000

# Demo helpers
config :l1j_core, :seed_npcs, true
