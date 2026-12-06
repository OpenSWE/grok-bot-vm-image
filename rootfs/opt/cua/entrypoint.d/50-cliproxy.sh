# Sourced by the base entrypoint as root. `container exec` and the desktop
# inherit CLIPROXY_API_KEY and CLIPROXY_BASE_URL from `container run -e`; SSH
# login shells do not, so keep a copy only cua can read, which
# /etc/profile.d/grok-bot-vm.sh loads. Then point the CLI configs at the URL.
if [ -n "${CLIPROXY_API_KEY:-}" ] || [ -n "${CLIPROXY_BASE_URL:-}" ]; then
    install -m 0600 -o cua -g cua /dev/null /home/cua/.cliproxy.env
    for v in CLIPROXY_API_KEY CLIPROXY_BASE_URL; do
        eval "val=\${$v:-}"
        [ -n "$val" ] && printf 'export %s=%q\n' "$v" "$val" >>/home/cua/.cliproxy.env
    done
fi
runuser -u cua -- /opt/grok-bot-vm/cliproxy-url.sh || true
