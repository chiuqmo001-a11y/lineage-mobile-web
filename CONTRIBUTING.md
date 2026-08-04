# Contributing to l1j-web

Thanks for your interest! 🐉

## Local setup

```bash
# 1. Install Elixir 1.18+ / OTP 27 / Node 20+
elixir --version
node --version

# 2. Clone & install
git clone https://github.com/mikichat/l1j-web.git
cd l1j-web
mix setup

# 3. Build client bundle
cd apps/l1j_live/assets
npm install
npm run build
cd ../../..

# 4. Run the server
mix phx.server
```

Open <http://localhost:4000>.

## Quality gates (run before opening a PR)

```bash
mix format --check-formatted    # formatter
mix compile --warnings-as-errors
mix credo                       # lint
mix test                        # tests
```

## Project structure

```
apps/
├── l1j_core/         # Domain (Phoenix-free)
│   ├── world/         # Ticker, Registry, AOIGrid
│   └── npc.ex         # NPC GenServer
├── l1j_persistence/  # Ecto stub (Postgres later)
└── l1j_live/          # Phoenix endpoint + LiveView + Channels
    ├── live/          # GameLive, HomeLive
    └── controllers/   # ApiController (fallback), PageController
```

## Design rules

1. **No Phoenix in l1j_core.** Game logic stays pure OTP.
2. **Server-authoritative.** Clients never own state.
3. **Use PubSub, not direct process calls** for cross-zone notifications.
4. **AOI Grid for spatial fan-out.** Direct zone broadcasts don't scale beyond ~200 entities.
5. **Tests for every public function.** We rely on `mix test` to catch regressions.

## Coding style

- Format with `mix format`.
- Document all public functions with `@doc`.
- Prefer pattern matching over `case` / `cond`.
- Use `alias` at the top of each module; no fully-qualified names in function bodies.
- Credo is enabled; run `mix credo` and address findings.

## Submitting a PR

1. Branch from `main`: `git checkout -b feat/your-thing`
2. Commit with a clear message (no `WIP`, no drive-by formatting).
3. Push and open a PR with the template filled out.
4. CI must be green before merge.

## Need help?

- Open an issue: <https://github.com/mikichat/l1j-web/issues>
- See `ARCHITECTURE.md` for the design intent.