# 🐉 l1j-web

> **Lineage 1 영감을 받은, 브라우저 기반 MMORPG 서버.**
> Elixir + Phoenix LiveView + Phoenix Channels.

[![Elixir](https://img.shields.io/badge/elixir-1.18+-purple.svg)](https://elixir-lang.org/)
[![Phoenix](https://img.shields.io/badge/phoenix-1.8-orange.svg)](https://www.phoenixframework.org/)
[![License: GPL-2.0](https://img.shields.io/badge/license-GPL--2.0-blue.svg)](LICENSE)

기존 [l1j-en](https://github.com/l1j-en/classic) Java 서버의 노하우를 차용하되,
**클라이언트 설치 없이 브라우저만으로 플레이**할 수 있도록 Phoenix LiveView와
Channels로 새로 설계한 그린필드 프로젝트입니다.

## ✨ 왜 Phoenix 인가

| 항목 | l1j-en (Java) | l1j-web (Elixir) |
|---|---|---|
| 클라이언트 | Win32 네이티브 (2009) | **브라우저** |
| 렌더링 | 2D 스프라이트 + DirectX | **HTML5 Canvas / WebGL** |
| 통신 | TCP 바이너리 패킷 | **WebSocket + JSON** |
| 게임 틱 | 클라 루프 | **서버 권위적 20Hz tick** |
| 동시접속 | 80–200 / zone | **1,000–10,000 / zone** (AOI Grid) |
| 클라이언트 배포 | 다운로드 / 설치 | **URL 접속만** |

## 🏛 아키텍처

```
l1j-web/                      ← Phoenix umbrella
├── apps/
│   ├── l1j_core/             # 게임 도메인 (Phoenix 무관)
│   │   ├── World.Ticker      # 20Hz GenServer 게임 루프
│   │   └── World.Registry    # 엔티티 lookup
│   │
│   ├── l1j_persistence/      # Ecto (Postgres 도입 시 활성화)
│   │   └── Repo              # 현재 stub
│   │
│   └── l1j_live/             # Phoenix endpoint + LiveView
│       ├── GameLive          # 메인 게임 화면 (1024×768 canvas)
│       ├── GameChannel       # 60Hz 핫패스용 채널
│       └── UserSocket        # WebSocket entry
│
├── config/                   # umbrella 공유 config
└── assets/                   # 클라이언트 빌드 (esbuild)
```

자세한 설계는 [`ARCHITECTURE.md`](ARCHITECTURE.md) 참조.

## 🚀 빠른 시작

사전 요구:
- Elixir 1.18+
- Erlang/OTP 27
- Node.js 20+ (esbuild용)

```bash
# 의존성 설치
mix setup

# 클라이언트 자산 빌드 (개발 중 한 번만)
cd apps/l1j_live/assets && npm install && npm run build && cd ../../..

# 서버 기동 (포트 4000)
mix phx.server
```

브라우저에서 열기:
- <http://localhost:4000/> — 홈
- <http://localhost:4000/game> — 게임 화면

WASD / 화살표로 자기 캐릭터 이동. 여러 탭을 열면 서로의 위치가 PubSub으로 동기화됩니다.

## 📈 동접 확장 로드맵

| 단계 | 동접 (전체) | 아키텍처 |
|---|---|---|
| **Phase 1** | 1,000 | 단일 노드 (현재) |
| **Phase 2** | 10,000 | AOI Grid + Libcluster |
| **Phase 3** | 100,000 | 8 World Shards + 2 API Gateways |
| **Phase 4** | 500,000+ | Multi-region + WebRTC P2P |

10대 × 듀얼 CPU × 128GB 인프라에서 100k+ 도달 가능.

## 🧪 테스트

```bash
mix test            # 단위 테스트
mix precommit       # 포맷 + 테스트 + dialyzer
```

## 🤝 기여

CONTRIBUTING.md 참조.

## 📄 라이선스

GNU GPL-2.0 — 자세한 내용은 [LICENSE](LICENSE) 참조.
원본 [l1j-en](https://github.com/l1j-en/classic) 프로젝트의 라이선스를 따릅니다.

## 🙏 크레딧

- [l1j-en/classic](https://github.com/l1j-en/classic) — 디자인 영감
- [Phoenix Framework](https://www.phoenixframework.org/)
- [BEAM VM / Erlang OTP](https://www.erlang.org/)