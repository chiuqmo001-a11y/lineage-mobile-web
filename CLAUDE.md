# CLAUDE.md

This file provides guidance to Claude Code (claude.ai/code) when working with code in this repository.

## 개요

`l1j-web` — Lineage 1에서 영감을 받은 브라우저 기반 MMORPG 서버. Elixir 1.18+ / Phoenix 1.8 / LiveView, 채널 + PubSub 기반의 서버 권위적 게임 루프. 자세한 디자인 의도는 [`README.md`](README.md) · [`ARCHITECTURE.md`](ARCHITECTURE.md) · [`CONTRIBUTING.md`](CONTRIBUTING.md) 참조.

## 명령어

```bash
# 의존성 + 자산 설치 (최초 1회)
mix setup
cd apps/l1j_live/assets && npm install && npm run build && cd ../../..

# 개발 서버 (포트 4000) — 페이지: /, /home_live, /characters, /game
mix phx.server

# 자산 watch (esbuild, 핫리로드)
cd apps/l1j_live/assets && npm run watch

# SVG 자산을 CSS data-URI로 인라인 (타일·UI 이미지 변경 후 1회 실행)
python3 build_css.py

# 품질 게이트 (PR 전 필수)
mix precommit                          # compile --warnings-as-errors + format + test
mix format --check-formatted           # 포맷 검사
mix credo                              # 린트
mix dialyzer                           # 타입 분석 (첫 실행은 오래 걸림)
```

### 테스트

```bash
mix test                                                        # 전체
mix test apps/l1j_core/test/l1j_core/character_test.exs        # 단일 파일
mix test apps/l1j_core/test/l1j_core/character_test.exs:42      # 단일 케이스 (라인)
mix test --failed                                               # 직전에 실패한 것만
```

테스트 작성 시: `start_supervised!/1`로 프로세스 시작, `Process.sleep/1` 회피(`Process.monitor/1` + `assert_receive {:DOWN, ...}` 또는 `:sys.get_state/1`로 동기화). 자세한 패턴은 [`AGENTS.md`](AGENTS.md) 참조.

## 아키텍처 — Umbrella 3계층

```
l1j_live  ─▶  l1j_core  ─▶  l1j_persistence
     └────────▶──────────────────┘
```

- **`apps/l1j_core/`** — 순수 Elixir 게임 도메인. **Phoenix 의존 없음.** 모든 GenServer(Character, NPC, World.Ticker, AOIGrid, Registry, ZoneRegistry, Party)와 순수 함수 모듈(Combat, Inventory, Loot, Items, LevelCurve, Element, NPC.AI, PubSub)이 여기 있음. 게임 로직 변경은 여기서.
- **`apps/l1j_persistence/`** — Ecto 스키마(User, Character)와 마이그레이션. 현재 PC 상태는 `L1jCore.Persistence`(ETS 테이블)로 직렬화. Postgres 붙일 때 어댑터 교체 지점.
- **`apps/l1j_live/`** — Phoenix 엔드포인트 + LiveView 페이지 + Channels + 컨트롤러 + 컴포넌트(HUDComponent, InventoryComponent, MinimapComponent, StatusWindowComponent, ChatBarComponent, HotkeyBarComponent, LevelOrbComponent) + esbuild 자산.

### 게임 루프

```
L1jCore.World.Ticker (GenServer, 50ms)
   └─▶ Phoenix.PubSub "world:tick"           (20Hz — 모든 LiveView가 push_event로 캔버스 갱신)
   └─▶ 1Hz: NPCRegistry.select → NPC.step     (각 NPC가 NPC.AI.step으로 FSM 1틱 진행)

L1jCore.Character (per-PC GenServer)
   └─▶ move/damage/gain_xp/equip → AOIGrid.put + PubSub broadcast

L1jCore.NPC (per-NPC GenServer)
   └─▶ step → AI.step → AOIGrid.put + PubSub broadcast
```

PubSub 인스턴스 이름은 **`L1j.PubSub`**(모든 앱 공유, `L1jCore.PubSub.name/0`로 접근).

### AOI Grid

`L1jCore.World.AOIGrid` — 32px cell 단위 공간 분할. `nearby(x, y)`가 5×5 셀 윈도우(±160px)를 반환. PC는 자기 셀 + 인접 셀만 구독하여 fan-out을 O(N) → O(N/cells)로 축소. entity id prefix로 종류 구분(`pc_` / `npc_`).

### 라우트 (`apps/l1j_live/lib/l1j_live/router.ex`)

| 경로 | 핸들러 |
|---|---|
| `/`, `/signup` | `PageController`, `AccountsController` (root layout) |
| `/home_live`, `/characters`, `/game` | LiveView (`HomeLive`, `CharacterSelectLive`, `GameLive`) |
| `/api/move` | `ApiController` (LiveView 훅 미연결 시 fallback) |
| `/api/webrtc/{offer,answer,ice}` | `WebRTCController` (시그널링) |
| `/dev/dashboard` | LiveDashboard (`:dev_routes` 활성 시에만) |

WebSocket은 `UserSocket` → `game:zone:*` 토픽의 `GameChannel` (60Hz 핫패스 escape hatch, 현재는 LiveView가 메인).

### 자산 파이프라인

`apps/l1j_live/assets/app.js`가 LiveSocket + 훅(`GameCanvas`, `CharInput`)을 esbuild로 번들. `app.css`는 `build_css.py`로 SVG를 base64 data-URI로 인라인. LiveView 훅은 `assets/js/hooks/`에 ES 모듈로 추가.

## 설계 규칙 (CONTRIBUTING.md 발췌)

1. **`l1j_core`에 Phoenix 의존 금지.** 게임 로직은 순수 OTP. LiveView/Channel은 `l1j_core`의 GenServer를 호출만 함.
2. **서버 권위적.** 클라이언트는 입력 + 렌더링만. 좌표·HP는 항상 서버.
3. **교차-zone 알림은 PubSub만 사용.** 직접 process 호출 금지.
4. **공간 fan-out은 AOI Grid 경유.** zone 전체 broadcast는 ~200 entity 이상에서 한계.
5. **공개 함수는 모두 테스트.** `mix test`로 회귀 검출.
6. **`mix format` 필수.** PR 전 `mix precommit` 통과해야 함.
7. **zone**은 `L1jCore.World.ZonePresets`에 정의된 9개(3×3 grid, 4096×4096 월드). 부팅 시 `Application.start_phase(:zones, ...)`로 `ZoneRegistry`에 설치됨.

## 코딩 컨벤션 (AGENTS.md 발췌)

- `Enum.at/2` 또는 패턴 매칭 사용 — `mylist[i]` 같은 인덱스 액세스 금지.
- if/case 블록 결과는 변수에 바인딩해서 사용: `socket = if ... do assign(...) end`.
- 같은 파일에 다중 모듈 nesting 금지(순환 의존 위험).
- struct 필드 직접 액세스: `my_struct.field`. `changeset[:field]` 같은 map access는 struct에 금지.
- `String.to_atom/1`에 사용자 입력 금지(메모리 누수).
- 술어 함수명은 `is_` 접두사 금지(가드 전용), `?` 접두사 사용.
- OTP primitives(`DynamicSupervisor`, `Registry`)는 child spec에 `name:` 필수.
- 동시 enumeration은 `Task.async_stream(collection, callback, timeout: :infinity)`.

## 작업 위치 가이드

| 변경 대상 | 파일/모듈 |
|---|---|
| PC 행동/통계 | `apps/l1j_core/lib/l1j_core/character.ex` + `combat.ex` + `inventory.ex` |
| NPC 행동/AI | `apps/l1j_core/lib/l1j_core/npc.ex` + `npc/ai.ex` |
| 드롭 테이블 | `apps/l1j_core/lib/l1j_core/loot.ex` |
| 게임 루프 주기 | `apps/l1j_core/lib/l1j_core/world/ticker.ex` |
| 공간 분할/PubSub 토픽 | `apps/l1j_core/lib/l1j_core/world/aoi_grid.ex`, `pub_sub.ex` |
| Zone 추가 | `apps/l1j_core/lib/l1j_core/world/zone_presets.ex` |
| HUD/인벤토리 UI | `apps/l1j_live/lib/l1j_live/live/*_component.ex` |
| 메인 게임 화면 | `apps/l1j_live/lib/l1j_live/live/game_live.ex` (render + handle_info에 PubSub 핸들러 다수) |
| 캔버스 렌더링 | `apps/l1j_live/assets/js/hooks/game_canvas.js` |
| 키보드 입력 | `apps/l1j_live/assets/js/hooks/char_input.js` |
| WebSocket | `apps/l1j_live/lib/l1j_live/{user_socket,game_channel}.ex` |

## 작업 흐름

- 파일 수정 전 `git pull`, 수정 후 `mix precommit` 통과 확인 → 커밋 메시지 한국어로 → `git push` (사용자 전역 규칙).
- 새 게임 기능 추가 시: `l1j_core`에 도메인 변경 → `GameLive`에서 PubSub 구독/이벤트 핸들러 추가 → 필요한 경우 훅에 `push_event`/`handleEvent` 추가.
- Phase 진행은 [`ARCHITECTURE.md`](ARCHITECTURE.md)의 로드맵(Phase 1~4) 참조.