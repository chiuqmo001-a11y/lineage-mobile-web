# Changelog

All notable changes to **l1j-web** are documented here.
This project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- Phoenix 1.8 umbrella scaffold (`apps/l1j_core`, `apps/l1j_persistence`, `apps/l1j_live`).
- Server-authoritative 20 Hz game ticker (`L1jCore.World.Ticker`).
- In-memory entity registry (`L1jCore.World.Registry`) — PCs + NPCs.
- **AOI Grid (`L1jCore.World.AOIGrid`)** — 32px cell partitioning for
  PubSub fan-out scaling. `put/1`, `delete/1`, `nearby/2`, `cell_of/2`,
  `reset/0`. Includes tests.
- Shared `Phoenix.PubSub` instance `L1j.PubSub` (PG2 adapter).
- `GameLive` canvas demo: 1024×768 grid + dot + keyboard movement.
- `HomeLive` landing page with live UTC clock + push-navigate to /game.
- `GameChannel` for high-frequency 60 Hz hot path.
- `UserSocket` exposing `game:zone:*` channels.
- `ApiController` with `POST /api/move` fallback endpoint (204) for
  environments where LiveView's auto-channel does not attach. JSON
  parser wired into `:api` pipeline.
- Tailwind-light hand-rolled minimal CSS (no Tailwind build pipeline).
- esbuild client bundle (`phoenix`, `phoenix_html`, `phoenix_live_view`).
- Fallback canvas + keyboard handler (`assets/app.js`) for headless
  browser environments that do not auto-attach LiveView hooks.
- GitHub Actions CI: format check, compile with warnings-as-errors,
  test, mix.lock-cached deps.
- GitHub issue templates (bug, feature) and PR template.
- `.credo.exs` config (Credo 1.7-compatible).
- `CHANGELOG.md`.
- `README.md`, `ARCHITECTURE.md`, `LICENSE` (GPL-2.0).

### Changed
- Pipeline split in `L1jLive.Router`: controllers use
  `:browser_with_layout`; LiveView routes use `:browser` only.
  (Avoids the root layout being rendered twice.)
- `L1jCore.World.Registry.list_pcs/0` now sends `{:list_pcs}` (was `:list_pcs`).
- `L1jCore.World.Registry` gained `lookup_npc/1`.
- `Phoenix.PubSub.PG2` adapter is used (PG adapter module was absent
  in phoenix_pubsub 2.x).
- esbuild version pinned to 0.25.0 in `config/config.exs`.
- inotify-tools absent: live-reload disabled (warned once).

### Fixed
- `L1jPubSub` no longer registered by both `l1j_core` and the endpoint
  (lives only in `l1j_core.Application` now).

## [0.1.0-alpha] — 2026-08-04

Initial greenfield scaffold. Boots, renders `/`, `/game`, and serves a
working canvas demo. Distributed under GPL-2.0.