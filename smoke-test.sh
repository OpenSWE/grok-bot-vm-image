#!/usr/bin/env bash
# Build the image for both platforms with Apple's container CLI, start each,
# and run checks.sh inside it, gateway calls included.
#   CLIPROXY_API_KEY=... ./smoke-test.sh
#   ARCHS=arm64 SKIP_BUILD=1 ./smoke-test.sh   # one platform, existing image
set -euo pipefail
cd "$(dirname "$0")"
: "${CLIPROXY_API_KEY:?export CLIPROXY_API_KEY so the gateway calls can run}"
img="${IMAGE:-grok-bot-vm-image}"
archs="${ARCHS:-arm64 amd64}"

if [ -z "${SKIP_BUILD:-}" ]; then
  args=(); for a in $archs; do args+=(--arch "$a"); done
  container build "${args[@]}" -t "$img" .
fi

rc=0
for a in $archs; do
  name="grok-bot-vm-smoke-$a"
  container rm -f "$name" >/dev/null 2>&1 || true
  container run -d --name "$name" --arch "$a" --memory 4g -e CLIPROXY_API_KEY "$img" >/dev/null
  echo "== $a"
  container exec -i -u cua "$name" bash -s < checks.sh || rc=1
  container rm -f "$name" >/dev/null
done
exit "$rc"
