---
name: yeswehack-report
description: Use when a finding has been validated and you need to draft a clean, submission-ready vulnerability report for a YesWeHack program. Produces a structured report (title, scope, CWE, CVSS, reproduction, PoC, impact, remediation) and waits for human approval before any submission.
allowed-tools: Bash(python3 /opt/bounty/scripts/scope-guard.py *, cat *)
metadata:
  hermes:
    tags: [bugbounty, reporting, yeswehack, triage]
    category: security
    requires_toolsets: [terminal]
---

# YesWeHack Report

Turn a *validated* finding into a clean, submission-ready report for a YesWeHack
program. This skill writes the report; **a human reviews and submits it** — never
auto-submit.

## When to use
After the `validate` skill (or the validation phase of `blackbox-web-bounty`) has
confirmed a finding with a safe, reproducible PoC. Never report an unconfirmed
finding.

## Before writing — sanity checks
- The affected asset MUST be in scope:
  `echo "<url>" | python3 /opt/bounty/scripts/scope-guard.py`
- Respect the program's rules (rate limits, no DoS, designated test accounts).
- Write in the program's expected language (usually English on YesWeHack).

## Report structure
Produce the report in this shape, ready to paste into the YWH submission form:

- **Title** — concise: `[Vulnerability type] on [asset] via [vector]`
- **Scope / Asset** — the exact in-scope URL/endpoint affected.
- **Vulnerability type (CWE)** — e.g. CWE-79 (XSS), CWE-89 (SQLi), CWE-918 (SSRF).
- **Severity (CVSS 3.1)** — vector string + base score + rating, with a one-line
  justification.
- **Summary** — 2-3 sentences: what the bug is and why it matters here.
- **Steps to reproduce** — numbered, exact, copy-pasteable (requests / curl).
- **Proof of Concept** — minimal, non-destructive evidence (request + the part of
  the response that proves it). Redact any real user data encountered.
- **Impact** — what an attacker realistically achieves on THIS asset.
- **Remediation** — concrete, actionable fix guidance.
- **Notes** — test account used, timestamps, anything the triager needs.

## Rules
- One vulnerability per report (split chained issues unless the impact needs the chain).
- Evidence over adjectives: show the request/response, don't just assert severity.
- Non-destructive PoC only — no data exfiltration beyond a harmless marker.
- The skill outputs the draft and asks the user to review; **submission is a human
  action.**

## Output
Print the full report in markdown so the user can review it and paste it into
YesWeHack.
