# Mix ensures the application is started by `:test` mode, but
# LiveView tests may run before that hook completes. Forcing the
# boot here is idempotent and surfaces boot failures early.
{:ok, _} = Application.ensure_all_started(:l1j_core)

ExUnit.start()
