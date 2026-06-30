# 🛡️ Bounty-AI

**Autonomous reconnaissance & vulnerability triage for _authorized_ bug bounty programs.**

Bounty-AI packages [Hermes Agent](https://github.com/nousresearch/hermes-agent)
(Nous Research) with the ProjectDiscovery toolchain inside one hardened Docker
container. You drive it from **Telegram**; it runs on a **schedule** (native
cron), maps your in-scope attack surface, scans it, validates findings, and
drafts reports — while a **hard scope guard** keeps it inside the assets you are
allowed to test.

> ⚠️ **Authorized use only.** Use this exclusively against assets you are
> explicitly permitted to test (e.g. a bug bounty program you are enrolled in on
> YesWeHack / HackerOne / Bugcrowd, within its stated scope and rules). Scanning
> systems without authorization is illegal — you are responsible for staying in
> scope.

---

## ✨ Features

- **One-command deploy** — `docker compose up -d`. Hermes + `subfinder`, `httpx`,
  `dnsx`, `katana`, `nuclei`, `ffuf`, `sqlmap` baked in.
- **Telegram-native** — chat with the agent; it answers, runs skills, sends reports.
- **24/7 cron** — *"every night at 2am, recon then scan, summarize at 8am."*
- **Hard scope guard** — every active command is filtered through `scope-guard.py`
  (fail-closed). The model *cannot* go out of scope, even if it tries.
- **Paste-a-scope** — drop a program's scope sheet in chat; the `set-scope` skill
  parses, validates and installs it.
- **Headless browser** — the `@playwright/mcp` MCP lets the agent navigate
  JS-heavy apps, read the DOM, screenshot, and validate findings.
- **Any LLM** — Anthropic, OpenAI, Gemini, OpenRouter, DeepSeek, local vLLM/Ollama…
  set one key in `.env`.
- **Self-improving** — Hermes persists skills + FTS5 memory across runs.

## 🧠 How it works

```
        Telegram ⇄ Hermes gateway ⇄ skills ──────────────┐
                       │ (cron, 60s)        │            │
                  state.db (FTS5)    set-scope skill   playwright MCP
                                            │          (headless browser)
                                            ▼
                                    /opt/data/scope.yaml
                                            ▲
                                            │ enforced by
  recon / scan / blackbox skills ─► recon.sh / scan.sh ─► scope-guard.py (fail-closed)
                                            │
                                            ▼
                     subfinder · dnsx · httpx · katana · nuclei · ffuf
```

The agent never calls the offensive tools freely — it calls vetted pipeline
scripts, and every candidate host passes `scope-guard.py` first.

## 🚀 Quick start

```bash
git clone https://github.com/0x53786f6e616b7261/Bounty-AI.git bounty_ai
cd bounty_ai

cp .env.example .env          # fill: your LLM key + Telegram bot token
docker compose up -d          # builds the image on first run
```

Then on Telegram: say hi to your bot, paste your program scope (*"set the
scope"*), and run `blackbox-web-bounty` on an in-scope domain.

## ⚙️ Configuration

### LLM provider
Set the active model in `.env` and fill the matching key:
```
HERMES_MODEL_PROVIDER=anthropic
HERMES_MODEL=claude-sonnet-4-6
ANTHROPIC_API_KEY=sk-ant-...
```
`.env.example` lists keys for all major providers (Anthropic, OpenAI, Gemini,
OpenRouter, DeepSeek, xAI, Mistral, Groq, NVIDIA, Cohere, …) and local models
(vLLM/Ollama via `HERMES_MODEL_PROVIDER=custom` + `HERMES_MODEL_BASE_URL`).

### Telegram
Create a bot with [@BotFather](https://t.me/BotFather), then in `.env`:
```
TELEGRAM_BOT_TOKEN=...
TELEGRAM_ALLOWED_USERS=<your numeric id>   # lock the bot to you
TELEGRAM_HOME_CHANNEL=<chat id for cron reports>
```

### Scope (the safety core)
The live scope is `/opt/data/scope.yaml`, enforced by `scope-guard.py`. Set it
two ways:
- **Paste to the bot** — send your program's in-scope / out-of-scope list; the
  `set-scope` skill parses → shows it → validates (rejects bare-TLD wildcards,
  forces no-DoS) → installs.
- **Hand-edit** — copy `config/scope.example.yaml` → `config/scope.yaml`; it is
  seeded on first boot.

## 🧩 Skills

| Skill | What it does |
|-------|--------------|
| `set-scope` | Turn a pasted program sheet into the active, validated scope |
| `recon` | `subfinder → dnsx → httpx → katana`, scope-filtered, into the loot dir |
| `scan` | `nuclei` over in-scope live hosts, at the program's rate limit |
| `validate` | Reproduce a finding with a safe PoC; draft a report; **wait for approval** |
| `blackbox-web-bounty` | End-to-end recon → scan → validate orchestrator for one target |
| `yeswehack-report` | Draft a submission-ready YesWeHack report from a validated finding |

Invoke in chat: *"Run the recon skill"* · *"Lance blackbox-web-bounty sur api.example.com"*.

## 🌐 Web browsing (Playwright MCP)
Hermes drives a headless chromium via `@playwright/mcp` (config
`mcp_servers.playwright`). Reload MCP servers without a restart with `/reload-mcp`.
The browser is general-purpose and **not** hard-scoped — keep it on in-scope URLs
when validating a finding.

## 🗓️ Automation (cron)
In chat: *"Every night at 02:00 run recon on the scope; if new live hosts appear,
scan them; send me a summary at 08:00."* Hermes persists the job and its gateway
ticks the scheduler every 60 seconds.

## 🔒 Isolation & safety
- Bridge network (cannot reach the host's `localhost` services); **no published
  ports** (Telegram is outbound long-poll).
- Resource caps (`mem_limit`, `cpus`, `pids_limit`, `shm_size`), non-root
  (uid 10001), `no-new-privileges`.
- `restart: "no"` — never auto-starts on a shared host.
- Findings persist in the `bounty-data` volume at `/opt/data/loot/<program>/`
  (read with `docker compose exec bounty-hermes ls /opt/data/loot`).

> For live hunting, deploy on a **dedicated VPS** (not a box you care about, and
> not your home IP) — active scanning can blacklist the IP and may breach a
> host's ToS.

## 📁 Repo layout

```
bounty_ai/
├── Dockerfile            # Hermes + recon/scan toolchain + chromium
├── docker-compose.yml    # isolated, resource-capped service
├── .env.example          # model keys (all major providers) + Telegram
├── config/
│   ├── config.yaml       # Hermes config (model, skills, gateway, MCP)
│   └── scope.example.yaml
├── scripts/
│   ├── scope-guard.py    # reads/enforces scope (fail-closed)
│   ├── scope-set.py      # validates + installs scope from pasted text
│   ├── recon.sh · scan.sh · entrypoint.sh
└── skills/
    └── set-scope · recon · scan · validate · blackbox-web-bounty · yeswehack-report
```

## 📜 License
MIT — see [LICENSE](LICENSE). Use responsibly, and only where you are authorized.
