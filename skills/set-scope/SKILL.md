---
name: set-scope
description: Use when the user gives you a bug bounty program scope as free text or a pasted scope sheet (e.g. a YesWeHack / HackerOne / Bugcrowd program's in-scope and out-of-scope assets and rules) and wants it turned into the active machine-readable scope. Parses it, shows it for confirmation, validates it, and installs it for the scope guard.
allowed-tools: Bash(python3 /opt/bounty/scripts/scope-set.py *, python3 /opt/bounty/scripts/scope-guard.py *, cat *)
metadata:
  hermes:
    tags: [bugbounty, scope, configuration, safety]
    category: security
    requires_toolsets: [terminal]
---

# Set Scope from a Program Sheet

The user will give you a program's scope as free text — often pasted straight
from YesWeHack / HackerOne / Bugcrowd. Turn it into the **active** scope that the
scope guard enforces — safely, with the user confirming first.

## Why this matters
`scope.yaml` is the single source of truth for what may be touched. A mistake here
risks testing out-of-scope assets (no reward + possible ban). So: extract
carefully, show your work, get confirmation, and let the validator reject
anything dangerous.

## Procedure

### 1. Extract the scope into this YAML shape
From the user's text, identify:
- **program**: a short name for the program.
- **platform**: yeswehack / hackerone / bugcrowd / other.
- **in_scope**: every domain/host explicitly in scope. Use `*.example.com` for
  "all subdomains of example.com"; use the exact host otherwise.
- **out_of_scope**: anything explicitly excluded (these always win).
- **limits.rate_limit**: requests/sec if the program states one; otherwise omit
  (a safe default is applied).

Map "wildcard" / "all subdomains" language to `*.domain`. Map a single host to the
exact host. Do NOT invent assets that are not in the text. Do NOT use bare-TLD
wildcards (`*.com`) — the validator rejects them.

### 2. Validate and show it (do NOT write yet)
```bash
cat <<'YAML' | python3 /opt/bounty/scripts/scope-set.py --check
program: "<name>"
platform: "<platform>"
in_scope:
  - "*.example.com"
out_of_scope:
  - "blog.example.com"
limits:
  rate_limit: 30
YAML
```
If it prints errors, fix your extraction and retry. If it prints the validated
scope, present that to the user in plain language and **ask them to confirm** it
matches the program — especially the out-of-scope list.

### 3. Install it (only after the user confirms)
Re-run the exact same command **without** `--check` to write the live scope:
```bash
cat <<'YAML' | python3 /opt/bounty/scripts/scope-set.py
...same YAML...
YAML
```

### 4. Confirm what is now active
```bash
python3 /opt/bounty/scripts/scope-guard.py --program
python3 /opt/bounty/scripts/scope-guard.py --roots
```
Report the active program and in-scope roots back to the user. The scope is now
enforced for the recon, scan, and blackbox-web-bounty skills.

## Pitfalls
- Never write the scope without showing it and getting confirmation first (unless
  the user explicitly tells you to set it directly).
- If the text is ambiguous about a host, ask the user rather than guessing.
- The validator forces `dos_forbidden: true` and caps the rate limit — intentional.
- The previous scope is backed up to `scope.yaml.bak` on every write.
