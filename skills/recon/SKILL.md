---
name: recon
description: Map the in-scope attack surface (subdomains, live hosts, URLs) for the configured bug bounty program using subfinder, dnsx, httpx and katana. Use at the start of a hunt or on a schedule to discover new assets.
version: 1.0.0
platforms: [linux]
metadata:
  hermes:
    tags: [recon, bugbounty, projectdiscovery]
    category: security
    requires_toolsets: [terminal]
---

# Recon

## When to use
At the start of a bug bounty hunt, or on a cron schedule, to (re)map the
authorized attack surface for the program defined in `config/scope.yaml`.

## Hard rule — scope
NEVER run subfinder / httpx / katana / nuclei directly against a host you typed
yourself. The only authorized targets are those that pass `scope-guard.py`, which
reads `config/scope.yaml`. The pipeline below enforces this for you.

## Procedure
1. Run the vetted pipeline (it filters every host through the scope guard):
   ```bash
   /opt/bounty/scripts/recon.sh
   ```
2. Read the results under `/opt/data/loot/<program>/`:
   - `subdomains.txt` — in-scope subdomains found
   - `live.txt` — responding hosts
   - `urls.txt` — crawled URLs
3. Summarize what is NEW versus the previous run (compare against memory) and
   report the count of new live hosts to the user.

## Pitfalls
- Do not widen scope on your own. If a juicy-looking host is out of scope,
  `scope-guard.py` drops it on purpose — that is correct, not a bug.
- If `recon.sh` exits with "in_scope is empty", `scope.yaml` is not configured.

## Verification
Confirm `live.txt` only contains hosts matching `in_scope` patterns and none from
`out_of_scope` before handing off to the `scan` skill.
