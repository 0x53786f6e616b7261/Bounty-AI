---
name: scan
description: Run nuclei vulnerability templates against the in-scope live hosts discovered by the recon skill, honoring the program's rate limit and safety constraints. Use after recon to find candidate vulnerabilities.
version: 1.0.0
platforms: [linux]
metadata:
  hermes:
    tags: [scanning, nuclei, bugbounty]
    category: security
    requires_toolsets: [terminal]
---

# Scan

## When to use
After the `recon` skill has produced `live.txt`, to look for known vulnerabilities
and misconfigurations with nuclei.

## Hard rule — scope & safety
Scanning runs ONLY against `scan-targets.txt`, which is `live.txt` re-filtered
through `scope-guard.py`. The rate limit and "no DoS / no destructive verbs"
constraints come from `config/scope.yaml`. Never bypass these.

## Procedure
1. Run the vetted scan pipeline:
   ```bash
   /opt/bounty/scripts/scan.sh
   ```
2. Read findings from `/opt/data/loot/<program>/nuclei.jsonl` (one JSON object per
   line: `template-id`, `info.severity`, `matched-at`, ...).
3. Group by severity. Do NOT report anything yet — every finding must go through
   the `validate` skill first to rule out false positives.

## Pitfalls
- nuclei flags many low/info findings that are not real bugs. Triage hard.
- If `scan-targets.txt` is empty, recon found no in-scope live hosts — re-run recon.

## Verification
Each finding to be escalated must have a concrete `matched-at` URL that is in
scope. Hand the deduplicated, in-scope findings to the `validate` skill.
