# Sourced by the base entrypoint as root. `container exec` and the desktop
# inherit CLIPROXY_API_KEY from `container run -e`; SSH login shells do not,
# so keep a copy only cua can read, which /etc/profile.d/grok-bot-vm.sh loads.
if [ -n "${CLIPROXY_API_KEY:-}" ]; then
    install -m 0600 -o cua -g cua /dev/null /home/cua/.cliproxy.env
    printf 'export CLIPROXY_API_KEY=%q\n' "$CLIPROXY_API_KEY" >/home/cua/.cliproxy.env
fi
