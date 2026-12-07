<!-- AI-maintained, append-only -->

## Q1 — interactive/toolchain-versions — deviation

**Question:** Should NODE_VERSION, GH_VERSION, GO_VERSION, BUN_VERSION and UV_VERSION still mirror the Grok Bot VM inventory, or track upstream?
**Options considered:** track latest (Node on newest Active LTS) / keep the VM's release lines, newest patch only / newest release of everything, non-LTS Node included
**Chosen:** Track latest: Node follows the newest Active LTS line (26 on 2026-12-06); gh, Go, bun and uv follow their latest stable release.
**Decided-by:** human
**Justification:** The user asked for latest stable or LTS. This drops the look-alike rule for these five tools, so the Node major moves from 24 to 26.
**Outcome:** applied
**Ref:** (pending)

## Q2 — interactive/toolchain-versions — tradeoff

**Question:** How do the five versions stay current?
**Options considered:** bump script + scheduled PR workflow / Renovate regex manager / resolve "latest" at build time / one-time manual bump
**Chosen:** Resolve "latest" at build time and drop the hardcoded pins and per-arch checksum tables.
**Decided-by:** human
**Justification:** No upkeep, and each CI build (push, Monday cron, manual run) picks up new releases. The cost: builds are no longer reproducible, and a checksum fetched from the same origin no longer pins the bytes.
**Outcome:** applied
**Ref:** (pending)

## Q3 — interactive/toolchain-versions — tradeoff

**Question:** With versions resolved at build time, should downloads still be checked against upstream checksum files?
**Options considered:** verify against each upstream checksum file / drop `sha256sum -c` entirely
**Chosen:** Drop checksum verification for Node, gh, Go, bun and uv.
**Decided-by:** human
**Justification:** A checksum from the same origin gives no protection against tampering. The user accepted losing the check for corrupt or truncated downloads (curl -f still fails on HTTP errors, and tar/unzip fail on broken archives).
**Outcome:** applied
**Ref:** (pending)

## Q4 — interactive/toolchain-versions — deviation

**Question:** Keep NODE_VERSION, GH_VERSION, GO_VERSION, BUN_VERSION and UV_VERSION as optional build-args, or remove them?
**Options considered:** ARGs with empty default meaning latest / remove the names completely
**Chosen:** Remove the names completely. The build always takes latest, and it has no override to pin a version.
**Decided-by:** human
**Justification:** User choice. Nothing reads the variables at run time (checked rootfs, checks.sh, smoke-test.sh, CI).
**Outcome:** applied
**Ref:** (pending)

## Q5 — interactive/toolchain-versions — tradeoff

**Question:** Accept that local rebuilds reuse a cached toolchain layer and keep old versions?
**Options considered:** accept and document `--no-cache` / add a cache-bust ARG
**Chosen:** Accept it, and add one README line about `--no-cache`.
**Decided-by:** human
**Justification:** CI builders have no layer cache, so published images always get latest. A cache-bust ARG would slow every local rebuild.
**Outcome:** applied
**Ref:** (pending)
