#!/usr/bin/env bash
# Container entrypoint. Seeds config, applies model settings from the environment
# (no secrets in committed files), then runs the Hermes gateway in foreground
# (Telegram + cron scheduler + skills).
set -euo pipefail

DATA="${HERMES_HOME:-$HOME/.hermes}"
mkdir -p "$DATA" "$DATA/loot" "$DATA/skills"

# Seed config.yaml on first run (persists in the mounted volume afterwards).
if [ ! -f "$DATA/config.yaml" ] && [ -f /opt/bounty/config/config.yaml ]; then
  cp /opt/bounty/config/config.yaml "$DATA/config.yaml"
  echo "[entrypoint] seeded config.yaml"
fi

# Seed scope.yaml from a user-provided config/scope.yaml on first run (optional;
# the live scope can also be set at runtime via the set-scope skill).
if [ ! -f "$DATA/scope.yaml" ] && [ -f /opt/bounty/config/scope.yaml ]; then
  cp /opt/bounty/config/scope.yaml "$DATA/scope.yaml"
  echo "[entrypoint] seeded scope.yaml"
fi

# Apply non-secret model settings from the environment.
[ -n "${HERMES_MODEL_PROVIDER:-}" ] && hermes config set model.provider "$HERMES_MODEL_PROVIDER" || true
[ -n "${HERMES_MODEL:-}" ]          && hermes config set model.default  "$HERMES_MODEL"          || true
[ -n "${HERMES_MODEL_BASE_URL:-}" ] && hermes config set model.base_url "$HERMES_MODEL_BASE_URL" || true

echo "[entrypoint] starting Hermes gateway (Telegram + cron + skills)"
exec hermes gateway run
