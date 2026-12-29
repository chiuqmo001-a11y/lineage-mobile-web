# syntax=docker/dockerfile:1.7
# Multi-stage build for l1j-web Phoenix umbrella.
#
# Stage 1 (builder): compile Elixir + esbuild assets into a release.
# Stage 2 (runtime): minimal image that copies the release + assets.

ARG ELIXIR_VERSION=1.18.3
ARG OTP_VERSION=27.3.4.3
ARG DEBIAN_VERSION=bookworm-20250929

ARG BUILDER_IMAGE="hexpm/elixir:${ELIXIR_VERSION}-erlang-${OTP_VERSION}-debian-${DEBIAN_VERSION}"
ARG RUNNER_IMAGE="debian:bookworm-slim"

# ─── Builder ────────────────────────────────────────────────────────────────
FROM ${BUILDER_IMAGE} AS builder

ARG MIX_ENV=prod

ENV MIX_ENV=${MIX_ENV} \
    LANG=C.UTF-8

WORKDIR /app

RUN apt-get update -y && \
    apt-get install -y --no-install-recommends \
      build-essential \
      git \
      ca-certificates \
      curl \
      nodejs \
      npm && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

# install hex + rebar
RUN mix local.hex --force && \
    mix local.rebar --force

# deps
COPY mix.exs mix.lock ./
COPY apps apps
COPY config config

RUN mix deps.get --only ${MIX_ENV}
RUN mix deps.compile

# assets
WORKDIR /app/apps/l1j_live/assets
RUN npm install --include=dev --no-audit --no-fund
RUN npm run build && test -s ../priv/static/assets/app.js && test -s ../priv/static/assets/app.css

WORKDIR /app

RUN mix compile

# Digest the generated assets from the Phoenix web application before release.
RUN cd apps/l1j_live && mix phx.digest && test -s priv/static/cache_manifest.json

# build release
RUN mix release l1j_live

# ─── Runner ─────────────────────────────────────────────────────────────────
FROM ${RUNNER_IMAGE} AS runner

ARG MIX_ENV=prod

ENV LANG=C.UTF-8 \
    REPLACE_OS_VARS=true

WORKDIR /app

RUN apt-get update -y && \
    apt-get install -y --no-install-recommends \
      ca-certificates \
      libssl3 \
      libstdc++6 \
      ncurses-bin \
      openssl && \
    apt-get clean && \
    rm -rf /var/lib/apt/lists/*

RUN useradd -r -u 1000 -m appuser

COPY --from=builder --chown=appuser:appuser /app/_build/${MIX_ENV}/rel/l1j_live ./

USER appuser

ENV HOME=/app

EXPOSE 4000

CMD ["bin/l1j_live", "start"]