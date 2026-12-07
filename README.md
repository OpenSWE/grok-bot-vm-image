# grok-bot-vm-image

A container image that looks like the Grok Bot cloud VM. It runs on Apple's
[`container`](https://github.com/apple/container) CLI (and Docker) on
`linux/arm64` and `linux/amd64`. It contains:

- An XFCE desktop on Xvfb at 1920x1200, which you view in a browser with noVNC
  or with any VNC client.
- Chromium 156, which also answers to `google-chrome`, `google-chrome-stable`
  and `chromium-browser`.
- The VM's toolchain: the newest Node LTS, and the latest gh, Go, bun and uv
  (unpinned: each build takes the newest release),
  Python 3, Rust, LibreOffice, ffmpeg, postgresql-client, ripgrep, tmux.
- The AI coding CLIs: Claude Code (the native build, in `/home/cua/.local/bin`,
  which updates itself), Codex, opencode and pi. Each one talks to a
  [CLIProxyAPI](https://github.com/router-for-me/CLIProxyAPI) gateway at
  `CLIPROXY_BASE_URL`, which you set at run time.
- [agent-browser](https://github.com/vercel-labs/agent-browser), which drives the
  image's own Chromium in a visible window.
- Tailscale, installed but not started.

The image is built on
[`ghcr.io/trycua/linux:24.04-slim`](https://github.com/trycua/cua) (Ubuntu
24.04). That base already runs the desktop under supervisord, as the user `cua`
(passwordless sudo). This repo adds the rest. It is not a bit-for-bit clone of
the VM: it has no proprietary box daemons, credentials, browser profiles or
Tailscale state.

## Run

```bash
container run -d --name grok-bot-vm --memory 4g -p 6080:6080 \
  -e CLIPROXY_API_KEY="$CLIPROXY_API_KEY" \
  -e CLIPROXY_BASE_URL=http://192.168.64.1:8317 \
  ghcr.io/openswe/grok-bot-vm-image
open http://localhost:6080/vnc.html
```

To get a shell as `cua`, where every CLI is ready:

```bash
container exec -it grok-bot-vm sudo -iu cua
claude        # or: codex, opencode, pi
```

`--memory 4g` matters: Apple `container` gives 1 GB by default, which is too
little for the desktop plus Chromium.

`sudo -iu cua` gives a login shell, which loads the gateway key and URL from
`~/.cliproxy.env`. A plain `container exec -u cua` keeps the image's
`HOME=/root`; add `-e HOME=/home/cua` if you use it.

`192.168.64.1` is the Mac host as Apple `container` sees it, so this URL
works on the host that runs the gateway. With Docker, use the same flags with
the gateway's address as Docker sees it.

### Settings

| Variable | Default | Effect |
|---|---|---|
| `CLIPROXY_API_KEY` | none | The gateway key. It is read at run time and is never stored in the image. |
| `CLIPROXY_BASE_URL` | none | The gateway URL, such as `http://192.168.64.1:8317`. At start, the CLI configs are pointed at it. Without it they keep the placeholder `@CLIPROXY_BASE_URL@` and cannot reach a gateway. |
| `VNC_LISTEN` | `localhost` | The address x11vnc (port 5900) binds to. `localhost` means only noVNC inside the container can reach it. `0.0.0.0` lets a VNC client such as `vnc://<container-ip>:5900` connect directly. |
| `VNC_PASSWORD` | none | When set, both x11vnc and noVNC ask for this password. |
| `CUA_RESOLUTION` | `1920x1200` | The size of the desktop. |

Without `VNC_PASSWORD`, anyone who can reach port 6080 gets the desktop. Set
a password before you publish 6080 beyond your own machine.

## Gateway

Each CLI reads the base URL from its own config file in `/home/cua` and the
key from `CLIPROXY_API_KEY`. The image ships the configs with the placeholder
`@CLIPROXY_BASE_URL@`. At each start, `/opt/grok-bot-vm/cliproxy-url.sh`
replaces it (or the URL it set before) with `CLIPROXY_BASE_URL`:

| CLI | Config | Default model |
|---|---|---|
| Claude Code | `~/.claude/settings.json` (`ANTHROPIC_BASE_URL`, `apiKeyHelper`) | `claude-opus-5-5` |
| Codex | `~/.codex/config.toml` (`model_providers.cliproxy`, `env_key`) | `gpt-6.2-astra` |
| opencode | `~/.config/opencode/opencode.json` (`{env:CLIPROXY_API_KEY}`) | `deepseek-v4.1-flash` |
| pi | `~/.pi/agent/models.json` (`$CLIPROXY_API_KEY`) | `deepseek-v4.1-flash` |

All four approve tool calls without asking. Where you cannot pass `-e` (a
VM, an SSH host), write both variables to `/home/cua/.cliproxy.env` (mode
0600, owned by `cua`), then run `/opt/grok-bot-vm/cliproxy-url.sh` as `cua`.
Run it again after you change the URL there.

## Build and test

```bash
container build --arch arm64 --arch amd64 -t grok-bot-vm-image .
CLIPROXY_API_KEY=... CLIPROXY_BASE_URL=http://192.168.64.1:8317 ./smoke-test.sh   # builds, then tests both platforms
```

A local rebuild reuses the cached toolchain layer. Add `--no-cache` to pick up
new Node, gh, Go, bun and uv releases.

`smoke-test.sh` starts each platform's image and runs `checks.sh` inside it.
`checks.sh` checks that:

- noVNC, Xvfb, x11vnc and xfwm4 are up;
- every CLI and tool runs;
- the timezone is Pacific and `tailscaled` is not running;
- agent-browser can open a page;
- the CLI configs point at `CLIPROXY_BASE_URL`;
- one real gateway call each through `claude -p` and `codex exec` works.

CI (`.github/workflows/publish.yml`) builds each platform on a native runner.
It runs `checks.sh` without a key, so it skips the gateway calls. Then it
pushes `ghcr.io/openswe/grok-bot-vm-image` with three tags: `latest`,
`YYYYMMDD` and `sha-<commit>`. It runs on each push to `main`, every Monday
(the toolchain and the CLIs are unpinned, so each build picks up new versions), and by hand.

## Layout

```
Containerfile                     the image
rootfs/etc/supervisor/conf.d/     x11vnc and noVNC programs
rootfs/opt/grok-bot-vm/x11vnc.sh  VNC_LISTEN / VNC_PASSWORD handling
rootfs/opt/cua/entrypoint.d/      saves the gateway key for login shells
rootfs/etc/xdg/.../xfwm4.xml      compositing off, as on the VM
rootfs/home/cua/                  the four CLI configs
checks.sh, smoke-test.sh          tests
```

## License

MIT
