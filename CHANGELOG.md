# Changelog

All notable changes to **l1j-web** are documented here.
This project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- **NPC GenServer (`L1jCore.NPC`)** — one lightweight process per NPC.
  `start_link/1`, `step/2`, `get/1`, integrated with AOI Grid + PubSub.
  Idle jitter so mobs don't look frozen. Terminates cleanly via
  `terminate/2` callback.
- **NPC Registry (`L1jCore.NPCRegistry`)** — Elixir `Registry` for fast
  `:via` lookup and `Registry.select/2` enumeration by the ticker.
- **NPC AI tick** — `L1jCore.World.Ticker` now fires a 1 Hz cadence
  (`npc_tick_ms`) that fans out `L1jCore.NPC.step/2` to every registered
  NPC. Existing 20 Hz world tick is unchanged.
- **AOI Grid (`L1jCore.World.AOIGrid`)** — 32px cell partitioning for
  PubSub fan-out scaling. `put/1`, `delete/1`, `nearby/2`, `cell_of/2`,
  `reset/0`. Includes tests + benchmark.
- **AOI benchmark** — `AOIGridBenchTest` prints throughput:
  5,000 puts ≈ 13 ms, 1,000 nearby queries ≈ 27 ms.
- `GameLive` now subscribes to `"world:npc_moves"` and renders NPCs
  as orange dots distinct from PCs.
- GitHub Actions CI: format check, compile with warnings-as-errors,
  test, mix.lock-cached deps.
- GitHub issue templates (bug, feature) and PR template.
- `.credo.exs` config (Credo 1.7-compatible).
- **`Dockerfile`** multi-stage build (hexpm/elixir builder →
  debian-slim runtime, non-root user).
- `.dockerignore`.
- `CONTRIBUTING.md` with setup, gates, and design rules.
- `mix.exs` package metadata: `description`, `source_url`, `homepage_url`,
  ex_doc config.
- Logger JSON formatter + request metadata in `prod.exs`.
- `CHANGELOG.md`.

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