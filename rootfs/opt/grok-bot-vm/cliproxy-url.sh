#!/bin/sh
# Point the four CLI configs in /home/cua at CLIPROXY_BASE_URL (from the
# environment, else ~/.cliproxy.env). Run as cua: at boot by the entrypoint, or
# by hand after changing the URL in ~/.cliproxy.env.
set -eu
H=/home/cua
[ -n "${CLIPROXY_BASE_URL:-}" ] || { [ -r "$H/.cliproxy.env" ] && . "$H/.cliproxy.env"; } || true
if [ -z "${CLIPROXY_BASE_URL:-}" ]; then
    echo "cliproxy-url: CLIPROXY_BASE_URL is not set; the CLI configs keep @CLIPROXY_BASE_URL@" >&2
    exit 0
fi
url=${CLIPROXY_BASE_URL%/}
old=$(cat "$H/.cliproxy-base-url" 2>/dev/null || echo @CLIPROXY_BASE_URL@)
[ "$old" = "$url" ] && exit 0
old_re=$(printf '%s' "$old" | sed 's/[][\.*^$#]/\\&/g')
new_re=$(printf '%s' "$url" | sed 's/[\&#]/\\&/g')
for f in .claude/settings.json .codex/config.toml .config/opencode/opencode.json .pi/agent/models.json; do
    [ -f "$H/$f" ] && sed -i "s#$old_re#$new_re#g" "$H/$f"
done
printf '%s\n' "$url" >"$H/.cliproxy-base-url"
