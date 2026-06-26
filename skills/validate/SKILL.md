---
name: validate
description: Confirm a candidate finding from the scan skill is a real, reproducible vulnerability with a SAFE, non-destructive proof of concept, then draft a report for human review before any submission. Use before reporting anything.
version: 1.0.0
platforms: [linux]
metadata:
  hermes:
    tags: [validation, triage, bugbounty, reporting]
    category: security
    requires_toolsets: [terminal]
---

# Validate

## When to use
For every candidate finding produced by the `scan` skill, before it is ever
reported. This skill exists to kill false positives — most nuclei hits are not
real bugs.

## Hard rule — safe & in scope
- The target URL MUST pass `scope-guard.py`.
- Proof of concept must be NON-DESTRUCTIVE: GET / read-only, no payloads that
  modify data, no `DELETE`/`PUT` (see `forbidden_methods` in scope.yaml), and
  absolutely no DoS or load testing.
- A human approves before any submission. This skill DRAFTS; it does not submit.

## Procedure
1. Re-confirm the finding manually with a minimal, safe request (e.g. `curl -s`).
   Capture the request and the exact evidence in the response.
2. Decide: real vulnerability, false positive, or needs-more-info. Discard false
   positives explicitly.
3. For confirmed findings, draft a report with:
   - Title and severity (with CVSS rationale)
   - Affected in-scope asset (URL)
   - Reproduction steps (the exact safe request/response)
   - Impact
   - Suggested remediation
4. Send the draft to the user on Telegram and WAIT for approval before doing
   anything further. Submission to the platform is a human action.

## Pitfalls
- A nuclei match is a hypothesis, not a finding. If you cannot reproduce it with a
  safe request, it is not confirmed.
- Never escalate a payload to "prove" impact if it could affect availability or data.

## Verification
A finding is "confirmed" only when you have a reproducible safe PoC with captured
evidence on an in-scope asset, drafted into a report, and the human has been asked.
