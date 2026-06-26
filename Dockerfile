# Bug Bounty AI — Hermes Agent + recon/scan toolchain
#
# Self-contained image: installs Hermes Agent (Nous Research) and the
# ProjectDiscovery toolchain on top of Debian, and runs the gateway
# (Telegram + cron + skills) as a non-root user.
#
# NOTE: first-build validation is pending on the build host. If the Hermes
# installer rejects the `--skip-browser` flag, remove it (marked below).

FROM debian:13.4-slim

ARG BOUNTY_USER=bounty
ARG BOUNTY_UID=10001

ENV DEBIAN_FRONTEND=noninteractive \
    PATH="/home/${BOUNTY_USER}/.local/bin:/usr/local/go/bin:/usr/local/bin:${PATH}" \
    GOPATH="/root/go"

# --- system dependencies ---
RUN apt-get update && apt-get install -y --no-install-recommends \
      ca-certificates curl git xz-utils \
      build-essential python3 python3-yaml \
      ripgrep ffmpeg \
      sqlmap \
      golang-go \
      nodejs npm \
      iputils-ping dnsutils \
    && rm -rf /var/lib/apt/lists/*

# --- recon/scan toolchain (Go binaries) -> /usr/local/bin ---
RUN GOBIN=/usr/local/bin go install github.com/projectdiscovery/subfinder/v2/cmd/subfinder@latest && \
    GOBIN=/usr/local/bin go install github.com/projectdiscovery/httpx/cmd/httpx@latest && \
    GOBIN=/usr/local/bin go install github.com/projectdiscovery/dnsx/cmd/dnsx@latest && \
    GOBIN=/usr/local/bin go install github.com/projectdiscovery/katana/cmd/katana@latest && \
    GOBIN=/usr/local/bin go install github.com/projectdiscovery/nuclei/v3/cmd/nuclei@latest && \
    GOBIN=/usr/local/bin go install github.com/ffuf/ffuf/v2@latest && \
    rm -rf /root/go /root/.cache

# --- Playwright MCP browser (chromium + system libs) ---
# Browsing is provided to Hermes via the @playwright/mcp MCP server (see
# config.yaml). Install the browser + its apt deps as root now so the non-root
# runtime user can launch chromium without needing apt at run time.
ENV PLAYWRIGHT_BROWSERS_PATH=/ms-playwright
RUN npm install -g @playwright/mcp@latest playwright@latest \
    && playwright install --with-deps chromium \
    && chmod -R a+rX /ms-playwright \
    && npm cache clean --force

# --- non-root user + writable state dir (separate from code; mounted as a volume) ---
RUN useradd -m -u ${BOUNTY_UID} -s /bin/bash ${BOUNTY_USER} \
    && mkdir -p /opt/data && chown ${BOUNTY_USER}:${BOUNTY_USER} /opt/data
USER ${BOUNTY_USER}
WORKDIR /home/${BOUNTY_USER}

# --- Hermes Agent (per-user install, no sudo) ---
# `--skip-browser` avoids the heavy browser/playwright stack we do not need.
# If the installer rejects this flag, drop the `-s -- --skip-browser` part.
RUN curl -fsSL https://hermes-agent.nousresearch.com/install.sh | bash -s -- --skip-browser

# Relocate Hermes STATE to a dedicated dir, separate from the installed code
# (~/.hermes/hermes-agent), so the mounted volume never masks the code.
ENV HERMES_HOME=/opt/data
VOLUME ["/opt/data"]

# --- nuclei templates (best-effort; can also refresh at runtime) ---
RUN nuclei -update-templates -silent || true

# --- project files (also mounted read-only by compose; baked in for portability) ---
COPY --chown=${BOUNTY_USER}:${BOUNTY_USER} config  /opt/bounty/config
COPY --chown=${BOUNTY_USER}:${BOUNTY_USER} skills  /opt/bounty/skills
COPY --chown=${BOUNTY_USER}:${BOUNTY_USER} scripts /opt/bounty/scripts
RUN chmod +x /opt/bounty/scripts/*.sh /opt/bounty/scripts/*.py 2>/dev/null || true

ENTRYPOINT ["/opt/bounty/scripts/entrypoint.sh"]
