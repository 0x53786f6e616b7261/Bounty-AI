#!/usr/bin/env bash
# Active scan. Runs nuclei over IN-SCOPE live hosts only, honoring the rate limit
# and safety constraints from scope.yaml. No destructive verbs, no DoS.
set -euo pipefail

GUARD="/opt/bounty/scripts/scope-guard.py"
LOOT_ROOT="${LOOT_DIR:-${HERMES_HOME:-$HOME/.hermes}/loot}"
PROGRAM="$(python3 "$GUARD" --program)"
OUT="$LOOT_ROOT/$PROGRAM"
RL="$(python3 "$GUARD" --rate-limit)"

if [ ! -s "$OUT/live.txt" ]; then
  echo "[scan] no live.txt — run recon.sh first" >&2
  exit 1
fi

# Defense in depth: re-filter targets through scope-guard.
python3 "$GUARD" < "$OUT/live.txt" > "$OUT/scan-targets.txt"
echo "[scan] targets=$(wc -l < "$OUT/scan-targets.txt") rate-limit=${RL}/s"

nuclei -silent \
  -list "$OUT/scan-targets.txt" \
  -rate-limit "$RL" \
  -severity low,medium,high,critical \
  -jsonl -output "$OUT/nuclei.jsonl" || true

echo "[scan] done -> $OUT/nuclei.jsonl ($(wc -l < "$OUT/nuclei.jsonl" 2>/dev/null || echo 0) findings)"
