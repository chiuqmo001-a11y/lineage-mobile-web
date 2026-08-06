# Changelog

All notable changes to **l1j-web** are documented here.
This project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- **`L1jCore.Persistence`** — ETS-backed persistence boundary for
  character snapshots. `L1jCore.Character.terminate/2` now calls
  `Persistence.save/1` automatically.
- **`L1jCore.Items`** — starter item fixtures (Iron Sword, Leather
  Armor, Wood Shield, Ring of Minor Power).
- **`L1jCore.Inventory.slot_names/0`** — public list of all
  slot atoms. Used by `L1jLive.GameLive` for safe slot
  validation before `String.to_existing_atom/1`.
- **`L1jLive.AccountsController`** + `signup.html.heex` — sign-up
  form with Ecto-backed changeset validation. POST `/signup`
  currently no-ops the persistence insert (placeholder until
  Ecto.Repo is wired into the supervision tree).
- **`L1jLive.CharacterSelectLive`** — character picker at
  `/characters` (placeholder roster; will load from Ecto).
- **`L1jLive.InventoryComponent`** (LiveComponent) — slot grid UI
  with click-to-equip/unequip. Mounted on `GameLive` next to the
  canvas. Shows AP / DEF totals.
- **`L1jLive.WebRTCController`** — minimal `/api/webrtc/offer|
  answer|ice` signaling endpoint. Each endpoint PubSub-broadcasts
  to the recipient's `webrtc:<id>` topic for client-side P2P
  negotiation.
- **`L1jCore.World.Seeder`** — `seed!/1` spawns 5 demo NPCs
  (slimes, goblin, wolf, orc) near the spawn point. Gated by
  `config :l1j_core, :seed_npcs` and runs as a `start_phase/2`
  callback.
- **NPC Seeder test** — covers roster contents + spawn round-trip.
- **Persistence test** — covers save/load/delete/all_ids +
  idempotent re-save.
- **Inventory slot_names test**.
- **`loadtest/locustfile.py`** + `requirements.txt` — Locust-based
  load test driver (HTTP-level; ~1k RPS target on a single node).
- **docker-compose.yaml** — Postgres 17 + web service with healthcheck.
- **`mix.exs` `Phoenix.CodeReloader` listener** — fix dev-mode
  hot-reload warning.

### Changed
- `L1jLive.GameLive.mount/3` now boots a real `L1jCore.Character`
  GenServer (instead of a stub map).
- GameLive now subscribes to `world:pc_moves`, `world:pc_damage`,
  `world:npc_damage` and renders NPC damage events.
- `L1jCore.NPC.AI` factored out `handle_idle_wander/2` to reduce
  cyclomatic complexity.
- `L1jCore.NPC.maybe_apply_attack/2` split into `find_attack_event/1`
  + `route_attack/2` helpers.
- `L1jCore.Inventory` deduplicates the equip/defense stat
  computation via private `compute_stat/3`.

### Fixed
- Router pipelines split so the root layout isn't rendered twice.
- `L1jLive.AccountsHTML.error_message/1` handles Ecto.Changeset's
  `{msg, opts}` 2-tuple correctly (was raising `Protocol.UndefinedError`).
- Tests no longer need live Postgres — the `Repo` is intentionally
  not started by `l1j_persistence` so the umbrella boots for
  pure-domain tests.
- `L1jCore.NPC` via-tuple points at `Elixir.Registry`, not the
  umbrella's `L1jCore.World.Registry` (which is a GenServer, not
  an Elixir.Registry).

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