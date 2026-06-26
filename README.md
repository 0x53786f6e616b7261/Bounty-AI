# Bug Bounty AI

Autonomous reconnaissance & vulnerability triage for **authorized** bug bounty
programs, built on [Hermes Agent](https://github.com/nousresearch/hermes-agent)
(Nous Research) and the ProjectDiscovery toolchain. The agent maps your in-scope
attack surface, runs nuclei, drafts findings for your review, and can run on a
schedule — driving everything from Telegram.

> ⚠️ **Authorized use only.** This tool is for security testing of assets you are
> explicitly permitted to test (e.g. a bug bounty program you are enrolled in on
> YesWeHack / HackerOne / Bugcrowd, within its stated scope, respecting its rules).
> Scanning systems without authorization is illegal. You are responsible for
> staying in scope — `scope.yaml` + `scope-guard.py` help enforce it, but the
> legal responsibility is yours.

## How it works

```
Telegram  ──►  Hermes gateway  ──►  skills (recon / scan / validate)
                   │  (cron, 60s tick)        │
                   │                          ▼
              state.db (FTS5)        vetted pipelines (recon.sh / scan.sh)
                                              │
                                              ▼
                                   scope-guard.py  ◄── config/scope.yaml
                                              │  (drops every out-of-scope host)
                                              ▼
                            subfinder · dnsx · httpx · katana · nuclei
```

The agent never calls the offensive tools directly — it calls vetted pipeline
scripts, and **every** candidate host is filtered through `scope-guard.py` first.
Even if the model "decides" to go out of scope, the wrapper refuses (fail-closed).

## Quick start

```bash
git clone <your-repo-url> bounty_ai && cd bounty_ai

cp .env.example .env                              # fill: model (OpenAI-compatible) + Telegram token
cp config/scope.example.yaml config/scope.yaml    # fill your AUTHORIZED program scope

docker compose build
docker compose up -d
```

Then message your Telegram bot: say hello, then e.g. *"Run the recon skill."*

### Scheduling (cron, natural language)

In Telegram: *"Every night at 02:00, run the recon skill. If new live hosts
appear, run the scan skill. Send me a summary at 08:00."* Hermes persists the job
and its gateway ticks the scheduler every 60 seconds.

### Reading findings

Recon/scan output lives in the `bounty-data` volume at `/opt/data/loot/<program>/`:

```bash
docker compose exec bounty-hermes ls /opt/data/loot
docker compose exec bounty-hermes cat /opt/data/loot/<program>/nuclei.jsonl
```

## Configuration

| File | Purpose | Committed? |
|------|---------|------------|
| `.env` | Secrets: model API key, Telegram token | ❌ (`.env.example` is) |
| `config/scope.yaml` | **Source of truth** for in/out-of-scope + limits | ❌ (`scope.example.yaml` is) |
| `config/config.yaml` | Hermes config (model block, skills dir, gateway) | ✅ (no secrets) |
| `skills/*/SKILL.md` | recon / scan / validate procedures | ✅ |
| `scripts/*` | scope-guard + vetted pipelines | ✅ |

### Setting the scope (paste it to the bot)

The live scope lives in the `bounty-data` volume at `/opt/data/scope.yaml` and is
enforced by `scope-guard.py`. Two ways to set it:

- **Paste it to the bot** (easiest): send your program's scope sheet (in-scope /
  out-of-scope assets + rules) in chat and ask to set the scope. The `set-scope`
  skill parses it, shows it back for confirmation, validates it (rejecting unsafe
  patterns like bare-TLD wildcards, forcing `dos_forbidden`), then installs it.
- **Hand-edit** (advanced): create `config/scope.yaml` from `scope.example.yaml`;
  it is seeded into the volume on first boot.

### Model (any OpenAI-compatible provider)

Set in `.env` — works for OpenAI, DeepSeek, OpenRouter, or a local vLLM/Ollama
endpoint:

```
HERMES_MODEL_PROVIDER=custom
HERMES_MODEL=your-model
HERMES_MODEL_BASE_URL=https://api.provider.com/v1
OPENAI_API_KEY=...
OPENAI_BASE_URL=https://api.provider.com/v1
```

### Web browsing (Playwright MCP)

Hermes can drive a real headless browser via the bundled `@playwright/mcp` MCP
server (configured in `config/config.yaml` under `mcp_servers.playwright`): open
pages, click, read the DOM, screenshot — useful for JS-heavy apps and manual PoC
validation. Chromium + its system libraries are baked into the image.

> Scope note: the browser is a general navigation tool and is **not** hard-scoped
> like the recon/scan pipelines. When using it to validate a finding, only point
> it at in-scope URLs (check with `scope-guard.py`). Changing the browser setup
> requires an image rebuild.

## Isolation & safety

This container is built to coexist with unrelated services on the same host
without touching them:

- **Bridge network** — it cannot reach the host's `localhost` services.
- **No published ports** — Telegram is outbound (long-poll).
- **Resource caps** — `mem_limit`, `cpus`, `pids_limit` so it can't starve neighbors.
- **`restart: "no"`** — never auto-starts on reboot (flip to `unless-stopped` on a
  dedicated box).
- **Non-root**, `no-new-privileges`.

> For real/active hunting, deploy on a **dedicated VPS**, not a shared box —
> active scanning can get the host IP blacklisted and may violate a provider's ToS.

## Repo layout

```
bounty_ai/
├── Dockerfile            # Hermes + recon/scan toolchain
├── docker-compose.yml    # isolated service definition
├── .env.example
├── config/
│   ├── config.yaml
│   └── scope.example.yaml
├── scripts/
│   ├── scope-guard.py    # the only authority on scope (fail-closed)
│   ├── recon.sh
│   ├── scan.sh
│   └── entrypoint.sh
└── skills/
    ├── blackbox-web-bounty/SKILL.md  # end-to-end recon→scan→validate orchestrator
    ├── recon/SKILL.md
    ├── scan/SKILL.md
    └── validate/SKILL.md
```

## Status

First-build validation pending on the build host. If the Hermes installer rejects
the `--skip-browser` flag, remove it in the `Dockerfile` (noted inline).

## License

MIT — see [LICENSE](LICENSE).
