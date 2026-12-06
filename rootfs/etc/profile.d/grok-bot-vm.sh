export PATH="/usr/local/go/bin:$PATH"
[ -z "${CLIPROXY_API_KEY:-}" ] && [ -r "$HOME/.cliproxy.env" ] && . "$HOME/.cliproxy.env"
true
