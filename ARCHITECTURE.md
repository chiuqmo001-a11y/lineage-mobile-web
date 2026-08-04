# Architecture

## 목표

- **클라이언트 설치 없이** 브라우저에서 MMORPG 플레이
- **서버 권위적 (server-authoritative)** — 클라는 입력 + 렌더링만
- **단일 zone에서 2,000+ entity** 처리
- **전체 월드에서 100,000+ 동접** 처리

## 기술 스택

| 영역 | 선택 | 이유 |
|---|---|---|
| 언어 | Elixir 1.18+ | BEAM VM, lightweight process, 가비지 컬렉션 정지 없음 |
| Web | Phoenix 1.8 | 실시간 UI에 가장 적합한 풀스택 옵션 |
| UI | Phoenix LiveView | HUD, 인벤토리, 채팅 — 저빈도 UI는 HEEx로 |
| 핫패스 | Phoenix Channels | 60Hz 게임 틱은 LiveView 오버헤드 회피 |
| 데이터 | Postgres (예정) | 영구 캐릭터, 인벤토리, 길드 |
| 캐시 | Redis (예정) | 세션, GEO 인덱스 |
| 클라이언트 | HTML5 Canvas + WebGL | 설치 불필요, 60fps 인스턴싱 렌더링 |

## 디렉토리 구조

```
l1j-web/
├── apps/
│   ├── l1j_core/             # 도메인 코어 (Phoenix 의존 없음)
│   ├── l1j_persistence/      # Ecto (Postgres 도입 시 활성화)
│   └── l1j_live/             # Phoenix endpoint + LiveView + Channels
├── config/                   # umbrella 공유 config
├── deps/, _build/            # Mix artifacts
└── assets/                   # (각 앱 내부 assets/)
```

### 의존성 방향

```
l1j_live ──▶ l1j_core ──▶ l1j_persistence
     └────────▶─────────────┘
```

Phoenix는 게임 도메인에 의존하지만, 게임 도메인은 Phoenix를 모름.

## 게임 루프 흐름

```
┌──────────────────┐    20Hz     ┌──────────────────┐
│ L1jCore.World    │ ──────────▶ │ Phoenix.PubSub   │
│ .Ticker          │             │ "world:tick"     │
│ (GenServer)      │             └──────────────────┘
└──────────────────┘                     │
                                        │ subscribe
                                        ▼
                              ┌──────────────────┐
                              │ L1jLive.GameLive │
                              │ (per connection) │
                              └──────────────────┘
```

1. `L1jCore.World.Ticker`가 50ms마다 `:world_tick` 이벤트를 PubSub에 broadcast
2. `L1jLive.GameLive`가 mount 시 `world:tick` 구독 → 매 50ms마다 `push_event(:tick)`로 클라이언트에 알림
3. 클라이언트 키보드 입력 → `phx-hook="CharInput"` → `pushEvent("move", {dx, dy})`
4. 서버 `handle_event("move", ...)` → 좌표 갱신 → PubSub broadcast → 다른 LiveView도 push_event
5. 클라이언트 `GameCanvas` 훅이 새 entity 좌표를 받아 canvas 다시 그림

## AOI Grid (영향권 격자)

`L1jCore.World.AOIGrid` — 32px cell 단위로 entity를 분할.
각 PC는 자기 cell + 인접 8 cell만 구독하여 PubSub fan-out을 O(N)에서 O(N/cells)로 절감.

```elixir
AOIGrid.put(%{id: "pc_1", x: 100, y: 200, hp: 100})
AOIGrid.put(%{id: "npc_42", x: 110, y: 200, hp: 50})

AOIGrid.nearby(100, 200)
#=> [%{id: "pc_1", ...}, %{id: "npc_42", ...}]

AOIGrid.cell_of(100, 200)
#=> {3, 6}
```

자세한 사용법은 `apps/l1j_core/test/l1j_core/world/aoi_grid_test.exs` 참조.

## 현재 한계 (1 zone demo)

- 1 zone = 1024×768 캔버스 한 개
- entity는 자기 자신 + 다른 viewer (모두 같은 zone)
- 위치만 sync, HP/MP/전투 미구현
- 영속화 없음 (재시작 시 모든 entity 소멸)

## 확장 계획

### Phase 1 — Foundation (현재)
- [x] Phoenix umbrella 골격
- [x] 20Hz ticker
- [x] LiveView + Canvas 훅
- [x] PubSub 위치 broadcast
- [ ] 캐릭터 영속 (Ecto)
- [ ] HP/MP 시스템
- [ ] 인벤토리 (드래그앤드롭)

### Phase 2 — Multi-player
- [ ] AOI Grid (16×16 cell, 인접 cell만 구독)
- [ ] NPC 몹 + AI tick
- [ ] 전투 공식
- [ ] 채팅

### Phase 3 — Scale-out
- [ ] Libcluster + 다중 노드
- [ ] PostgreSQL streaming replica
- [ ] Zone 분할 (World Shard)
- [ ] API Gateway 분산

### Phase 4 — 100k+
- [ ] 50 zones × 2,000 entity
- [ ] Edge layer (Cloudflare)
- [ ] Delta compression
- [ ] WebRTC P2P (같은 AOI 내)

## 성능 노트

### 왜 BEAM이 MMO에 강한가

- **Per-process GC**: 한 GenServer가 GC해도 다른 GenServer는 영향 없음
- **N million processes**: BEAM은 64-bit에서 268 million process 한계
- **No stop-the-world**: Java GC의 100–500ms 정지 없음

### LiveView vs Channel trade-off

| 빈도 | 권장 |
|---|---|
| 1Hz 이하 | LiveView (훌륭함) |
| 1–10Hz | LiveView (좋음) |
| 10–30Hz | Channel + LiveView hybrid |
| 60Hz+ | Channel 단독 |

현재 20Hz는 LiveView로 충분하지만, AOI 등 추가 시 Channel 분리 검토.

## 라이선스

GPL-2.0 (원본 l1j-en과 호환)