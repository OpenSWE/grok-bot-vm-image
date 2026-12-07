# Look-alike of the Grok Bot cloud VM: an XFCE desktop on Xvfb, VNC and noVNC,
# Chromium, the VM's toolchain, and the AI coding CLIs wired to a CLIProxyAPI
# gateway. It is not a bit-for-bit clone: no proprietary box daemons, no
# credentials, no browser profiles, no Tailscale state.
#
# The trycua base already runs the desktop under supervisord (Xvfb, a session
# D-Bus, startxfce4, cua-spacesd, cua-env-driver) as the user cua. This file
# adds x11vnc + noVNC, the toolchain and the CLIs. See README.md.

FROM ghcr.io/trycua/linux:24.04-slim

ARG TARGETARCH

LABEL org.opencontainers.image.source="https://github.com/OpenSWE/grok-bot-vm-image" \
      org.opencontainers.image.description="Grok Bot cloud VM look-alike: XFCE, noVNC, Chromium, Claude Code, Codex, opencode, pi" \
      org.opencontainers.image.licenses="MIT"

ENV TZ=America/Los_Angeles \
    CUA_RESOLUTION=1920x1200 \
    NODE_USE_SYSTEM_CA=1 \
    PATH=/home/cua/.local/bin:/usr/local/go/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    AGENT_BROWSER_EXECUTABLE_PATH=/usr/bin/chromium \
    AGENT_BROWSER_HEADED=1

# The VM's packages that the base lacks. Left out on purpose: pulseaudio (the
# base runs PipeWire with pipewire-pulse), and picom, plank and hsetroot (the
# base runs a full XFCE session instead of the VM's bare xfwm4 + panel).
# chromium is listed to take the newest build from the base's XtraDeb PPA, and
# the keyring's secrets service gets XFCE added to its autostart desktops.
RUN set -eux; \
    curl -fsSL https://pkgs.tailscale.com/stable/ubuntu/noble.noarmor.gpg \
      -o /usr/share/keyrings/tailscale-archive-keyring.gpg; \
    curl -fsSL https://pkgs.tailscale.com/stable/ubuntu/noble.tailscale-keyring.list \
      -o /etc/apt/sources.list.d/tailscale.list; \
    apt-get update; \
    apt-get install -y --no-install-recommends \
        x11vnc novnc websockify \
        gnome-keyring gnome-themes-extra dconf-cli \
        fonts-droid-fallback fonts-liberation-sans-narrow fonts-noto-cjk \
        fonts-noto-color-emoji fonts-opensymbol \
        wget git openssh-client \
        python3-pip python3-venv python3-dbus-next \
        tmux ripgrep poppler-utils ffmpeg jq file unzip patch \
        gcc libssl-dev pkg-config rustc cargo \
        postgresql-client \
        libreoffice-writer libreoffice-calc libreoffice-impress \
        tailscale \
        chromium; \
    sed -i 's/^OnlyShowIn=GNOME;Unity;MATE;$/&XFCE;/' /etc/xdg/autostart/gnome-keyring-secrets.desktop; \
    ln -sf /usr/share/zoneinfo/America/Los_Angeles /etc/localtime; \
    echo America/Los_Angeles > /etc/timezone; \
    rm -rf /var/lib/apt/lists/*

# The VM has google-chrome; the base's Chromium answers to its names.
RUN for n in google-chrome google-chrome-stable chromium-browser; do \
      ln -sf /usr/bin/chromium "/usr/local/bin/$n"; \
    done

# Official Node, gh, Go, bun and uv binaries, selected by TARGETARCH. Unpinned
# on purpose: each build takes the newest Node LTS and the latest stable gh, Go,
# bun and uv. github.com's releases/latest redirect needs no API token.
RUN set -eux; \
    case "${TARGETARCH}" in \
      amd64) node_arch=x64; bun_arch=x64; uv_arch=x86_64-unknown-linux-gnu ;; \
      arm64) node_arch=arm64; bun_arch=aarch64; uv_arch=aarch64-unknown-linux-gnu ;; \
      *) echo "unsupported TARGETARCH=${TARGETARCH} (use amd64 or arm64)" >&2; exit 1 ;; \
    esac; \
    node_v="$(curl -fsSL https://nodejs.org/dist/index.json | jq -r '[.[] | select(.lts)][0].version')"; \
    go_v="$(curl -fsSL 'https://go.dev/dl/?mode=json' | jq -r '.[0].version')"; \
    gh_v="$(curl -fsSLI -o /dev/null -w '%{url_effective}' https://github.com/cli/cli/releases/latest)"; gh_v="${gh_v##*/v}"; \
    bun_v="$(curl -fsSLI -o /dev/null -w '%{url_effective}' https://github.com/oven-sh/bun/releases/latest)"; bun_v="${bun_v##*/}"; \
    uv_v="$(curl -fsSLI -o /dev/null -w '%{url_effective}' https://github.com/astral-sh/uv/releases/latest)"; uv_v="${uv_v##*/}"; \
    tmp="$(mktemp -d)"; \
    cd "$tmp"; \
    curl -fsSL "https://nodejs.org/dist/${node_v:?}/node-${node_v}-linux-${node_arch}.tar.xz" -o node.tar.xz; \
    tar -C /usr/local --strip-components=1 --exclude=CHANGELOG.md --exclude=LICENSE --exclude=README.md \
      -xJf node.tar.xz; \
    curl -fsSL "https://github.com/cli/cli/releases/download/v${gh_v:?}/gh_${gh_v}_linux_${TARGETARCH}.tar.gz" -o gh.tar.gz; \
    tar -xzf gh.tar.gz; \
    install -m 0755 "gh_${gh_v}_linux_${TARGETARCH}/bin/gh" /usr/local/bin/gh; \
    curl -fsSL "https://go.dev/dl/${go_v:?}.linux-${TARGETARCH}.tar.gz" -o go.tar.gz; \
    rm -rf /usr/local/go; \
    tar -C /usr/local -xzf go.tar.gz; \
    curl -fsSL "https://github.com/oven-sh/bun/releases/download/${bun_v:?}/bun-linux-${bun_arch}.zip" -o bun.zip; \
    unzip -q bun.zip; \
    install -m 0755 "bun-linux-${bun_arch}/bun" /usr/local/bin/bun; \
    ln -sf bun /usr/local/bin/bunx; \
    curl -fsSL "https://github.com/astral-sh/uv/releases/download/${uv_v:?}/uv-${uv_arch}.tar.gz" -o uv.tar.gz; \
    tar -xzf uv.tar.gz; \
    install -m 0755 "uv-${uv_arch}/uv" /usr/local/bin/uv; \
    if [ -f "uv-${uv_arch}/uvx" ]; then install -m 0755 "uv-${uv_arch}/uvx" /usr/local/bin/uvx; fi; \
    cd /; \
    rm -rf "$tmp"; \
    npm install -g corepack; corepack enable; \
    node --version; npm --version; gh --version; go version; bun --version; uv --version

# Unpinned on purpose: these ship weekly, and each build should get the latest.
# agent-browser drives the base's Chromium (AGENT_BROWSER_EXECUTABLE_PATH), so
# `agent-browser install` is not run: that Chromium already has its libraries.
RUN set -eux; \
    npm install -g @openai/codex opencode-ai @earendil-works/pi-coding-agent agent-browser; \
    npm cache clean --force; \
    codex --version; opencode --version; pi --version; agent-browser --version

COPY rootfs/etc/ /etc/
COPY rootfs/opt/ /opt/
COPY --chown=1000:1000 rootfs/home/cua/ /home/cua/
RUN chmod 755 /opt/grok-bot-vm/x11vnc.sh /opt/grok-bot-vm/cliproxy-url.sh; \
    printf '\n[include]\nfiles = /etc/supervisor/conf.d/*.conf\n' >> /etc/supervisor/supervisord.conf

# Claude Code's native build, also unpinned. Installed as cua into ~/.local,
# where it updates itself. It runs after the COPY so that the installer adds its
# keys to the committed ~/.claude.json instead of being overwritten by it. The
# installer also writes a userID and machineID; they are removed so that each
# container makes its own instead of all sharing the build's.
RUN runuser -u cua -- env HOME=/home/cua bash -c \
      'set -euo pipefail; curl -fsSL https://claude.ai/install.sh | bash -s latest; claude --version; \
       jq "del(.userID, .machineID)" ~/.claude.json > ~/.claude.json.tmp; mv ~/.claude.json.tmp ~/.claude.json'

EXPOSE 5900 6080
