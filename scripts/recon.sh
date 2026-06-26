#!/usr/bin/env bash
# Recon pipeline. Every candidate host is filtered through scope-guard BEFORE any
# active probing. Never call the tools directly — always go through this script.
set -euo pipefail

GUARD="/opt/bounty/scripts/scope-guard.py"
LOOT_ROOT="${LOOT_DIR:-${HERMES_HOME:-$HOME/.hermes}/loot}"
PROGRAM="$(python3 "$GUARD" --program)"
OUT="$LOOT_ROOT/$PROGRAM"
mkdir -p "$OUT"

echo "[recon] program=$PROGRAM out=$OUT"

# 1. Subdomain enumeration for each in-scope root, then HARD scope filter.
: > "$OUT/subdomains.txt"
while read -r root; do
  [ -n "$root" ] || continue
  echo "[recon] subfinder -d $root"
  subfinder -silent -d "$root" || true
done < <(python3 "$GUARD" --roots) | sort -u | python3 "$GUARD" > "$OUT/subdomains.txt"
echo "[recon] in-scope subdomains: $(wc -l < "$OUT/subdomains.txt")"

# 2. Resolve.
dnsx -silent -l "$OUT/subdomains.txt" -o "$OUT/resolved.txt" || true

# 3. Probe live hosts (re-filtered for defense in depth).
if [ -s "$OUT/resolved.txt" ]; then
  httpx -silent -l "$OUT/resolved.txt" | python3 "$GUARD" > "$OUT/live.txt" || true
fi
echo "[recon] live hosts: $(wc -l < "$OUT/live.txt" 2>/dev/null || echo 0)"

# 4. Crawl live hosts for URLs (filtered).
if [ -s "$OUT/live.txt" ]; then
  katana -silent -list "$OUT/live.txt" 2>/dev/null | python3 "$GUARD" > "$OUT/urls.txt" || true
fi

echo "[recon] done -> $OUT"
