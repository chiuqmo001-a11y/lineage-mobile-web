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

ARG APP_NAME=l1j_live
ARG MIX_ENV=prod

ENV APP_NAME=${APP_NAME} \
    MIX_ENV=${MIX_ENV} \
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
RUN npm install --no-audit --no-fund

WORKDIR /app

RUN mix compile

# build release
RUN mix release ${APP_NAME}

# ─── Runner ─────────────────────────────────────────────────────────────────
FROM ${RUNNER_IMAGE} AS runner

ARG APP_NAME=l1j_live
ARG MIX_ENV=prod

ENV APP_NAME=${APP_NAME} \
    LANG=C.UTF-8 \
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

COPY --from=builder --chown=appuser:appuser /app/_build/${MIX_ENV}/rel/${APP_NAME} ./

USER appuser

ENV HOME=/app

EXPOSE 4000

CMD ["sh", "-c", "exec bin/${APP_NAME} start"]