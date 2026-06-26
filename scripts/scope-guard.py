#!/usr/bin/env python3
"""Hard scope guard for Bug Bounty AI.

The ONLY authority on what is in scope. Every host/URL touched by an active tool
MUST pass through here first. A pattern in `out_of_scope` always wins, and an
empty `in_scope` fails closed (nothing is allowed).

Usage:
  scope-guard.py                 # filter hosts/URLs from stdin -> in-scope on stdout
  scope-guard.py --roots         # print in-scope root domains (enumeration seeds)
  scope-guard.py --program       # print sanitized program name (loot subdir)
  scope-guard.py --rate-limit    # print configured rate limit (req/s)

Rejected hosts are logged to stderr; they are never emitted to stdout.
"""
import argparse
import os
import re
import sys
from urllib.parse import urlparse

try:
    import yaml
except ImportError:
    sys.exit("scope-guard: PyYAML not available (apt install python3-yaml)")

def _scope_file():
    env = os.environ.get("SCOPE_FILE")
    if env:
        return env
    base = os.environ.get("HERMES_HOME") or os.path.expanduser("~/.hermes")
    return os.path.join(base, "scope.yaml")


SCOPE_FILE = _scope_file()


def load_scope(path):
    if not os.path.isfile(path):
        sys.exit(f"scope-guard: scope file not found: {path}")
    with open(path, "r", encoding="utf-8") as fh:
        data = yaml.safe_load(fh) or {}
    in_scope = [str(p).strip().lower() for p in (data.get("in_scope") or [])]
    out_scope = [str(p).strip().lower() for p in (data.get("out_of_scope") or [])]
    if not in_scope:
        sys.exit("scope-guard: in_scope is empty — refusing to run (fail closed)")
    return data, in_scope, out_scope


def host_of(token):
    """Extract a bare hostname from a host or URL token."""
    token = token.strip()
    if not token:
        return ""
    if "://" not in token:
        token = "//" + token
    netloc = urlparse(token).netloc or ""
    host = netloc.split("@")[-1].split(":")[0]
    return host.strip().lower().rstrip(".")


def matches(host, pattern):
    if pattern.startswith("*."):
        base = pattern[2:]
        return host == base or host.endswith("." + base)
    return host == pattern


def is_in_scope(host, in_scope, out_scope):
    if not host:
        return False
    if any(matches(host, p) for p in out_scope):
        return False
    return any(matches(host, p) for p in in_scope)


def main():
    ap = argparse.ArgumentParser(add_help=True)
    ap.add_argument("--roots", action="store_true", help="print in-scope root domains")
    ap.add_argument("--program", action="store_true", help="print sanitized program name")
    ap.add_argument("--rate-limit", action="store_true", help="print rate limit (req/s)")
    args = ap.parse_args()

    data, in_scope, out_scope = load_scope(SCOPE_FILE)

    if args.program:
        name = str(data.get("program", "program"))
        print(re.sub(r"[^A-Za-z0-9_.-]", "_", name) or "program")
        return
    if args.rate_limit:
        print(int((data.get("limits") or {}).get("rate_limit", 50)))
        return
    if args.roots:
        roots = sorted({p[2:] if p.startswith("*.") else p for p in in_scope})
        for r in roots:
            print(r)
        return

    # default: filter stdin, preserving full URLs but emitting bare hosts otherwise
    kept = rejected = 0
    for line in sys.stdin:
        raw = line.strip()
        host = host_of(raw)
        if is_in_scope(host, in_scope, out_scope):
            print(raw if "://" in raw else host)
            kept += 1
        else:
            rejected += 1
            if host:
                print(f"scope-guard: REJECTED out-of-scope: {host}", file=sys.stderr)
    print(f"scope-guard: kept={kept} rejected={rejected}", file=sys.stderr)


if __name__ == "__main__":
    main()
