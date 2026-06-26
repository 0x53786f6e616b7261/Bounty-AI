#!/usr/bin/env python3
"""Validate and install a bug bounty scope from agent-extracted YAML.

The agent (e.g. the set-scope skill) parses a pasted program scope sheet into a
YAML document and pipes it here. We VALIDATE strictly (fail-closed) and only then
write it to the live scope file that scope-guard.py reads. This is the safety
gate: even if the LLM mis-parses, dangerous patterns are rejected.

Usage:
  ... | scope-set.py            # validate and WRITE the live scope file (with backup)
  ... | scope-set.py --check    # validate and print normalized scope; DO NOT write
"""
import argparse
import os
import re
import sys

try:
    import yaml
except ImportError:
    sys.exit("scope-set: PyYAML not available (apt install python3-yaml)")

MAX_RATE_LIMIT = 150
DEFAULT_RATE_LIMIT = 50
DEFAULT_FORBIDDEN = ["DELETE", "PUT"]

# domain or *.domain with >= 2 labels, or an exact host; lowercase.
DOMAIN_RE = re.compile(r"^(?:\*\.)?(?:[a-z0-9_-]+\.)+[a-z]{2,}$")


def scope_path():
    env = os.environ.get("SCOPE_FILE")
    if env:
        return env
    base = os.environ.get("HERMES_HOME") or os.path.expanduser("~/.hermes")
    return os.path.join(base, "scope.yaml")


def clean_patterns(items, field, errors):
    out, seen = [], set()
    for raw in items or []:
        p = str(raw).strip().lower().rstrip(".")
        if not p:
            continue
        if not DOMAIN_RE.match(p):
            errors.append(f"{field}: invalid/too-broad pattern: {raw!r}")
            continue
        if p.startswith("*.") and p[2:].count(".") < 1:  # e.g. *.com
            errors.append(f"{field}: wildcard too broad (bare TLD): {raw!r}")
            continue
        if p not in seen:
            seen.add(p)
            out.append(p)
    return out


def normalize(data):
    errors = []
    if not isinstance(data, dict):
        return None, ["root must be a mapping (program / in_scope / ...)"]

    program = str(data.get("program", "")).strip()
    if not program:
        errors.append("program: required, non-empty")

    in_scope = clean_patterns(data.get("in_scope"), "in_scope", errors)
    if not in_scope:
        errors.append("in_scope: at least one valid domain/host required")

    out_scope = clean_patterns(data.get("out_of_scope"), "out_of_scope", errors)

    raw_limits = data.get("limits") or {}
    try:
        rl = int(raw_limits.get("rate_limit", DEFAULT_RATE_LIMIT))
    except (TypeError, ValueError):
        rl = DEFAULT_RATE_LIMIT
    rl = max(1, min(rl, MAX_RATE_LIMIT))

    try:
        conc = int(raw_limits.get("max_concurrency", 25))
    except (TypeError, ValueError):
        conc = 25

    forbidden = raw_limits.get("forbidden_methods") or DEFAULT_FORBIDDEN
    forbidden = [str(m).strip().upper() for m in forbidden if str(m).strip()]

    normalized = {
        "program": program,
        "platform": str(data.get("platform", "")).strip() or "unspecified",
        "in_scope": in_scope,
        "out_of_scope": out_scope,
        "limits": {
            "rate_limit": rl,
            "max_concurrency": max(1, conc),
            "forbidden_methods": forbidden,
            "dos_forbidden": True,  # always enforced, regardless of input
        },
    }
    return (normalized if not errors else None), errors


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument("--check", action="store_true",
                    help="validate and print only; do not write")
    args = ap.parse_args()

    try:
        data = yaml.safe_load(sys.stdin.read())
    except yaml.YAMLError as exc:
        sys.exit(f"scope-set: input is not valid YAML: {exc}")

    normalized, errors = normalize(data)
    if errors:
        print("scope-set: REJECTED — scope NOT written:", file=sys.stderr)
        for err in errors:
            print(f"  - {err}", file=sys.stderr)
        sys.exit(1)

    rendered = yaml.safe_dump(normalized, sort_keys=False, allow_unicode=True)

    if args.check:
        print("# validated scope (NOT written — review, then re-run without --check)")
        print(rendered, end="")
        return

    path = scope_path()
    os.makedirs(os.path.dirname(path) or ".", exist_ok=True)
    if os.path.exists(path):
        try:
            os.replace(path, path + ".bak")
        except OSError:
            pass
    tmp = path + ".tmp"
    with open(tmp, "w", encoding="utf-8") as fh:
        fh.write("# Managed by scope-set.py — live scope read by scope-guard.py.\n")
        fh.write(rendered)
    os.replace(tmp, path)

    print(f"scope-set: scope written -> {path}")
    print(f"  program: {normalized['program']}")
    print(f"  in_scope: {len(normalized['in_scope'])} pattern(s)")
    print(f"  out_of_scope: {len(normalized['out_of_scope'])} pattern(s)")
    print(f"  rate_limit: {normalized['limits']['rate_limit']}/s (dos_forbidden=true)")


if __name__ == "__main__":
    main()
