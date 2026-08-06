# Changelog

All notable changes to **l1j-web** are documented here.
This project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [Unreleased]

### Added
- **`L1jCore.Party`** — chat-party module with ETS-backed storage
  and a counter GenServer. `create/1`, `join/2`, `leave/1`,
  `party_for/1`, `other_members/1`. Auto-leader rotation on
  leader-leave. Added to Application supervision tree.
  PartyTest (7 tests).
- **`L1jCore.Element`** — fire/water/wind/earth resistance system.
  `apply/3` reduces damage by resistance (clamped 0..2).
  `strong_against/1` / `weak_against/1` cycle. ElementTest (7).
- **`L1jCore.LevelCurve`** — XP-to-next-level curve (polynomial
  level*50 + level^2/4). `cumulative/1`, `stats_for_level/1`.
  LevelCurveTest (4).
- **`L1jCore.Loot`** — per-NPC drop tables. `drops_for/1`,
  `roll/1` (random), `roll_deterministic/2`. 12 monster types
  with realistic drop chances (slime_jelly, orc_fang,
  hp_potion_minor/greater, mp_potion, antidote, bread,
  town_scroll, gold). LootTest (4).
- **Character.gain_xp/2** — adds XP, levels up repeatedly if
  XP crosses multiple thresholds. Broadcasts `world:pc_xp`.
- **NPC death broadcast** — when an NPC dies, broadcasts
  `world:npc_died` with drops + xp_reward. GameLive subscribes
  and awards XP to the local player if within 1,500 px.
- **GameLive entity broadcast** — on each `world_tick`,
  re-push the entities snapshot so wandering NPCs enter view.
  On mount, initialise entities from the AOIGrid.
- **Log panel** — bottom-center gold-framed panel that shows
  the last 5 system messages (NPC kills, drops, XP gains).
- **Default spawn at town_center centre** — first-mount
  camera frames the city; NPCs are visible from the start.

### Changed
- `L1jCore.NPC` struct adds `attack_power`, `defense`,
  `xp_reward`, `color`, `aggro_radius`, `zone`.
- AI reads per-NPC combat stats instead of module-level
  constants.
- AOI Grid `nearby/2` widened from 3×3 to 5×5 cells (~160 px
  radius) so spawn jitter doesn't drop NPCs outside view.
- ZoneRegistryTest uses very-large coordinates to avoid
  colliding with the default 3×3 grid of preset zones.
- **`L1jCore.World.Zone` / `ZoneRegistry` / `ZonePresets`** —
  `centre/1`, `contains?/3`. GenServer-backed registry with ETS storage,
  `put/get/all/zone_at/delete` API. Nine presets installed at boot via
  `Application.start_phase(:zones, ...)`: `town_center`,
  `starter_field`, `west_road`, `west_forest`, `west_marsh`,
  `north_steppe`, `dragon_lair_outer`, `dragon_lair_core`,
  `desert_outpost`. ZoneTest + ZoneRegistryTest.
- **NPC roster expansion (5 → 12)** — 12 monsters across 6 zones with
  per-NPC `attack_power`, `defense`, `xp_reward`, `color`,
  `aggro_radius`, `zone` fields. From `slime_green` (Lv 1) to
  `dragon_boss` (Lv 36+, boss with hp 4000 / xp 1500). The NPC
  GenServer struct grew 6 new fields. AI now reads `attack_power`,
  `defense`, `xp_reward`, `aggro_radius` from the NPC struct
  rather than module attributes.
- **Inventory.stack/3** — stackable item placement with `stack_size`
  cap, bag-slot reuse, automatic merging into existing stacks,
  and `count_of/2` aggregate lookup.
- **Inventory.use/2** — consumable use decrements count by 1 and
  clears the slot at 0.
- **Items catalog extension** — 4 equipment + 6 consumables
  (`hp_potion_minor`, `hp_potion_greater`, `mp_potion`, `antidote`,
  `bread`, `town_scroll`) + 2 drop materials (`slime_jelly`,
  `orc_fang`) + 1 currency (`gold`). Each consumable carries an
  `effect: %{type: ..., amount: ...}` payload.
- **AI combat resolution** uses `L1jCore.Combat.resolve/2` so the
  same damage formula (attack − defense/2 + variance, 10% crit)
  handles every attack path consistently. AI now passes
  `defender: %{defense, hp}` to `Combat.resolve` so the death check
  works against AOIGrid entities.
- **AOI Grid nearby widened** from 3×3 to 5×5 cells (~160 px radius)
  so spawn jitter (~100 px) lands entities inside the visible
  window on first render.
- **Seeder refactor** — `@roster` entries now declare a `zone:`
  field and `spawn_pos_for/1` looks up the zone centre from the
  registry (with a tight 96-px jitter) instead of hard-coded
  coords. SeederTest covers zone assignment and AOIGrid placement.

### Changed
- `L1jCore.NPC` struct: added `attack_power`, `defense`, `xp_reward`,
  `color`, `aggro_radius`, `zone`.
- `L1jCore.NPC.AI.combat/3` returns `Combat.resolve/2`'s 4-tuple
  and broadcasts the damage value.
- `L1jCore.NPC.AI.aggro/3` emits `{:set_target, ...}` events
  (was `{:target, ...}`).
- `L1jCore.NPC.AI.dead/3` keeps emitting a `:still_dead` heartbeat
  broadcast so observers can confirm corpse retention.

### Fixed
- `Combat.resolve/2` now safely handles `defender` maps that lack
  `hp` (defaults to 100).
- ZoneRegistry test isolation: unique zone IDs per test so cross-
  test contamination from previous runs is impossible.

### Removed
- Hardcoded NPC spawn positions in `Seeder` — derived from zone
  centres instead.
- **`L1jCore.World.CameraTest`** — 6 unit tests covering world
  bounds clamping, follow, world↔screen round-trip,
  `in_viewport?/3`.
- **`L1jLive.HUDComponent`** — top-bar player status HUD: character
  name, level orb, HP / MP / EXP bars with gold-frame styling.
- **`L1jLive.StatusWindowComponent`** — bottom-left status window:
  Lawful alignment orb (SVG ring + filled disc), AC / MR mini-bars,
  16-slot equipment grid.
- **`L1jLive.HotkeyBarComponent`** — bottom-right F1~F12 hotkey
  bar (4×3 grid, gold-text buttons).
- **`L1jLive.ChatBarComponent`** — bottom-centre chat input with
  Lawful / Text Field tabs. Placeholder "캐릭터 또는 단어 내리티다...".
- **`L1jLive.MinimapComponent`** — top-right minimap. Shows the
  world as a 128×128 minimap with a gold camera-viewport
  rectangle and the player dot. Updated dynamically from
  `character.x / character.y`.
- **Procedural game assets** — 7 SVGs under
  `apps/l1j_live/priv/static/images/{tiles,ui}/`:
  - `tiles/dirt.svg` (procedural dirt/grass background tile)
  - `ui/hp_mp_bar.svg` (gold-framed HP/MP/EXP bars)
  - `ui/level_orb.svg` (round level orb with gold rim)
  - `ui/equipment_slot.svg` (16×16 equipment slot frame)
  - `ui/minimap.svg` (static zone layout background)
  - `ui/chat_tab.svg` (chat-mode tab background)
  - `ui/chatbox_bg.svg` (chat input background)
- **`build_css.py`** — helper script that inlines the SVGs as
  data-URIs into `app.css` so esbuild's static URL analyser
  doesn't choke. Re-runnable; safe on already-inlined files.
- **`Character.move/2`** now moves `24 px` per call (was `1 px`) so
  the camera scroll is visible without holding a key.
- **GameLive mount** now `push_event("camera", …)` immediately so
  the canvas hook centres the camera on the spawn position
  before any user input.

### Changed
- **GameLive render** — replaced the slate-950 sidebar layout with
  a Lineage-1-style full-frame layout: top HUD bar, centered canvas
  on dirt-tile background, bottom HUD strip with status window +
  chat + hotkeys + inventory.
- **GameCanvas JS hook** — added `this.camera = { x, y }` state,
  `toScreen(wx, wy)` world→screen transform, camera-relative tile
  background, camera-relative grass tufts and stones, off-screen
  entity culling.
- **MinimapComponent** — replaced static SVG with dynamic world
  position: gold viewport rectangle + green player dot.
- **ChatBarComponent** — `handle_info` removed (LiveComponent
  callbacks do not allow it). The parent LiveView owns the
  message stream; the component just renders the assign.
- **`L1jCore.Character.move/2`** now moves `24 px` per call.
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