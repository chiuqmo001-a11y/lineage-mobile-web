# Changelog

All notable changes to **l1j-web** are documented here.
This project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- **NPC AI FSM (`L1jCore.NPC.AI`)** — finite state machine:
  `idle → patrol → aggro → combat → flee → dead`. Implements aggro
  radius, flee HP threshold, patrol radius, and combat damage roll.
- **`L1jCore.NPC` extended** with FSM integration, `damage/2` API,
  `:dead` state, patrol home coordinates, speed field.
- **`L1jCore.Combat`** — pure damage formula module
  (attack_power − defense/2 + variance, 10% crit ×2).
- **`L1jCore.Inventory`** — slot-based inventory (13 slots:
  head/body/weapon/shield/amulet/ring/belt + 6 bags), `equip/2`,
  `unequip/2`, `attack_power/1`, `defense/1`. Publishes derived
  attack/defense to AOI Grid.
- **`L1jCore.Character`** — Player character GenServer. `move/3`,
  `damage/2`, `equip/2`, `set_target/2`. Maintains AOIGrid sync,
  broadcasts spawn/leave/damage/inventory events.
- **`L1jCore.CharacterRegistry`** — Elixir `Registry` for PC via-tuple.
- **HUD enhancements** in `GameLive`:
  - Level badge (`Lv 1`).
  - Animated HP bar (`@hp / @max_hp`, width %).
  - Subscribes to `world:pc_moves`, `world:pc_damage`,
    `world:npc_damage`.
  - `attack` event handler — sets Character target.
- **`L1jCore.NPC.AITest`** — 5 unit tests covering idle/aggro/
  combat/flee/dead transitions.
- **`L1jCore.CombatTest`** — 5 unit tests covering damage, variance,
  crit, death.
- **`L1jCore.InventoryTest`** — 6 unit tests for slot/equip/unequip/
  attack/defense sums.
- **`L1jCore.CharacterTest`** — 5 unit tests for spawn/move/equip/
  damage/terminate.
- **`L1jCore.World.RegistryTest`** — fixed test isolation (resets
  registered PCs at setup).
- **Libcluster** dependency added to `l1j_core`. Conditional
  `Cluster.Supervisor` starts only when `:cluster_topology` is set
  (i.e., in `:prod` with `CLUSTER_NODES=host1,host2,host3`).
- `config/cluster.exs` — EPMD-based topology spec for prod.
- **AOI benchmark** — `AOIGridBenchTest` prints throughput:
  5,000 puts ≈ 13 ms, 1,000 nearby queries ≈ 27 ms.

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