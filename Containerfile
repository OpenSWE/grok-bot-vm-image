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
    PATH=/usr/local/go/bin:/usr/local/sbin:/usr/local/bin:/usr/sbin:/usr/bin:/sbin:/bin \
    AGENT_BROWSER_EXECUTABLE_PATH=/usr/bin/chromium \
    AGENT_BROWSER_HEADED=1

# Toolchain versions from the cloud VM (2026-12-06 inventory).
ENV NODE_VERSION=24.22.1 \
    GH_VERSION=2.103.0 \
    GO_VERSION=1.27.3 \
    BUN_VERSION=1.4.4 \
    UV_VERSION=0.13.9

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

# Official Node, gh, Go, bun and uv binaries, selected by TARGETARCH.
# Checksums verified against upstream SHA256 files (2026-12-06).
RUN set -eux; \
    case "${TARGETARCH}" in \
      amd64) \
        node_arch=x64; \
        bun_arch=x64; \
        uv_arch=x86_64-unknown-linux-gnu; \
        node_sha=6c172a9ab6718f7b801fb5a7bd486af2ee5e32758086a04b84fcce2aa77095e6; \
        gh_sha=fdd768eb70f6409f80fcfa9f3a1c0adf0fc98d827ab3ce0bed2ac22762c5d786; \
        go_sha=65efbc80fdc1fa2cd2631cad5b481777a68e8725f34e89f50fc6ac714e379b40; \
        bun_sha=bf8ccbfb2b0b80159e0f9a6d15c55317add8077534dbc6130a3edb52fccb395c; \
        uv_sha=a7fbaff2b9a271d85c1bdb540941090fd1ce011797b4abeb48e4dcd39c2471d5; \
        ;; \
      arm64) \
        node_arch=arm64; \
        bun_arch=aarch64; \
        uv_arch=aarch64-unknown-linux-gnu; \
        node_sha=dbabf7a1cbf947e6059ffad2c27b80041db97dea1e553b62afdee7f13fca336e; \
        gh_sha=7f322df34e624d14f5ec0c4acb121fd6dfa14392fdbbd1066aa8e0a05ac3721e; \
        go_sha=a06e99309dbcbdca1a8ccd2282c3ee146e55930886e26b4f1193269587165f49; \
        bun_sha=baa6bb36f51d6e58561e02bbea825038a9df454f673d6d776e8bbf86f8c7850e; \
        uv_sha=0797542018e541a9288855df555c8077eed06f7a47d206362030480e8ecc9f3d; \
        ;; \
      *) echo "unsupported TARGETARCH=${TARGETARCH} (use amd64 or arm64)" >&2; exit 1 ;; \
    esac; \
    tmp="$(mktemp -d)"; \
    cd "$tmp"; \
    curl -fsSL "https://nodejs.org/dist/v${NODE_VERSION}/node-v${NODE_VERSION}-linux-${node_arch}.tar.xz" \
      -o node.tar.xz; \
    echo "${node_sha}  node.tar.xz" | sha256sum -c -; \
    tar -C /usr/local --strip-components=1 --exclude=CHANGELOG.md --exclude=LICENSE --exclude=README.md \
      -xJf node.tar.xz; \
    curl -fsSL "https://github.com/cli/cli/releases/download/v${GH_VERSION}/gh_${GH_VERSION}_linux_${TARGETARCH}.tar.gz" \
      -o gh.tar.gz; \
    echo "${gh_sha}  gh.tar.gz" | sha256sum -c -; \
    tar -xzf gh.tar.gz; \
    install -m 0755 "gh_${GH_VERSION}_linux_${TARGETARCH}/bin/gh" /usr/local/bin/gh; \
    curl -fsSL "https://go.dev/dl/go${GO_VERSION}.linux-${TARGETARCH}.tar.gz" \
      -o go.tar.gz; \
    echo "${go_sha}  go.tar.gz" | sha256sum -c -; \
    rm -rf /usr/local/go; \
    tar -C /usr/local -xzf go.tar.gz; \
    curl -fsSL "https://github.com/oven-sh/bun/releases/download/bun-v${BUN_VERSION}/bun-linux-${bun_arch}.zip" \
      -o bun.zip; \
    echo "${bun_sha}  bun.zip" | sha256sum -c -; \
    unzip -q bun.zip; \
    install -m 0755 "bun-linux-${bun_arch}/bun" /usr/local/bin/bun; \
    ln -sf bun /usr/local/bin/bunx; \
    curl -fsSL "https://github.com/astral-sh/uv/releases/download/${UV_VERSION}/uv-${uv_arch}.tar.gz" \
      -o uv.tar.gz; \
    echo "${uv_sha}  uv.tar.gz" | sha256sum -c -; \
    tar -xzf uv.tar.gz; \
    install -m 0755 "uv-${uv_arch}/uv" /usr/local/bin/uv; \
    if [ -f "uv-${uv_arch}/uvx" ]; then install -m 0755 "uv-${uv_arch}/uvx" /usr/local/bin/uvx; fi; \
    cd /; \
    rm -rf "$tmp"; \
    corepack enable; \
    node --version; npm --version; gh --version; go version; bun --version; uv --version

# Unpinned on purpose: these ship weekly, and each build should get the latest.
# agent-browser drives the base's Chromium (AGENT_BROWSER_EXECUTABLE_PATH), so
# `agent-browser install` is not run: that Chromium already has its libraries.
RUN set -eux; \
    npm install -g @anthropic-ai/claude-code @openai/codex opencode-ai \
      @earendil-works/pi-coding-agent agent-browser; \
    npm cache clean --force; \
    claude --version; codex --version; opencode --version; pi --version; agent-browser --version

COPY rootfs/etc/ /etc/
COPY rootfs/opt/ /opt/
COPY --chown=1000:1000 rootfs/home/cua/ /home/cua/
RUN chmod 755 /opt/grok-bot-vm/x11vnc.sh /opt/grok-bot-vm/cliproxy-url.sh; \
    printf '\n[include]\nfiles = /etc/supervisor/conf.d/*.conf\n' >> /etc/supervisor/supervisord.conf

EXPOSE 5900 6080
