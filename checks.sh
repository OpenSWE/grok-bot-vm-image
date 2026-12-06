#!/usr/bin/env bash
# Runs inside a started grok-bot-vm-image container as cua:
#   <runtime> exec -i -u cua <container> bash -s < checks.sh
# With CLIPROXY_BASE_URL set, it checks the CLI configs point there; with
# CLIPROXY_API_KEY also set, it makes one real call through the gateway with
# claude and codex.
set -u
export HOME=/home/cua  # the image's HOME is /root; `exec -u cua` keeps it
cd "$HOME"
fail=0
check() {
  if out=$("$@" 2>&1); then echo "ok   $*"; else echo "FAIL $*"; printf '%s\n' "$out" | tail -n 8; fail=1; fi
}
# By command line, not name: under Rosetta every process is named rosetta.
running() { pgrep -f "(^|/)$1( |\$)" >/dev/null; }
stopped() { ! running "$1"; }

# The desktop and noVNC come up under supervisord after start (slowly under Rosetta).
for _ in $(seq 1 120); do
  curl -fs -o /dev/null http://localhost:6080/vnc.html && running xfwm4 && break
  sleep 1
done
check curl -fsS -o /dev/null http://localhost:6080/vnc.html
check xdpyinfo -display :1
check running x11vnc
# Default VNC_LISTEN=localhost: no 5900 listener beyond loopback, IPv6 included.
check sh -c '! ss -ltnH "sport = :5900" | grep -vE "127\.0\.0\.1:|\[::1\]:"'
check running xfwm4

for cmd in claude codex opencode pi agent-browser tailscale chromium google-chrome node gh bun uv; do
  check "$cmd" --version
done
check go version
check pgrep -f "gnome-keyring-daemon.*secrets"
check sh -c '[ "$(date +%Z)" = PST ] || [ "$(date +%Z)" = PDT ]'
check stopped tailscaled

check agent-browser open https://example.com
check sh -c '[ "$(agent-browser get title)" = "Example Domain" ]'
agent-browser close >/dev/null 2>&1 || true

if [ -n "${CLIPROXY_BASE_URL:-}" ]; then
  check sh -c '! grep -l @CLIPROXY_BASE_URL@ .claude/settings.json .codex/config.toml .config/opencode/opencode.json .pi/agent/models.json'
fi
if [ -n "${CLIPROXY_API_KEY:-}" ]; then
  check sh -c 'claude -p "Reply with the single word OK." | grep -q OK'
  check sh -c 'codex exec --skip-git-repo-check "Reply with the single word OK." | grep -q OK'
else
  echo "skip gateway calls: CLIPROXY_API_KEY is not set"
fi

exit "$fail"
