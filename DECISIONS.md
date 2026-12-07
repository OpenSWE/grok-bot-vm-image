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

## Q6 — interactive/claude-native-install — deviation

**Question:** Which user runs Claude Code's native installer, and where does the binary go?
**Options considered:** as cua into /home/cua/.local/bin (the native layout, self-update works) / as root, then copied to /usr/local/bin (like gh, bun, uv; self-update cannot work)
**Chosen:** As cua into /home/cua/.local/bin. That folder is added to `ENV PATH` and to the login-shell PATH in `rootfs/etc/profile.d/grok-bot-vm.sh`.
**Decided-by:** human
**Justification:** The native build expects its own per-user layout, so this avoids install-method and PATH warnings. It replaces the npm global install.
**Outcome:** applied
**Ref:** (pending)

## Q7 — interactive/claude-native-install — gate-resolution

**Question:** Which release channel does the installer take?
**Options considered:** latest / stable / an exact version
**Chosen:** latest
**Decided-by:** human
**Justification:** Keeps the Monday rebuild picking up the newest release, as the npm `latest` tag did.
**Outcome:** applied
**Ref:** (pending)

## Q8 — interactive/claude-native-install — tradeoff

**Question:** Is `curl | bash` with no checksum on install.sh acceptable in the build?
**Options considered:** accept / pin and verify the script
**Chosen:** Accept.
**Decided-by:** human
**Justification:** The installer checks the binary against its manifest. Unchecked script is no weaker than the unpinned npm install it replaces.
**Outcome:** applied
**Ref:** (pending)

## Q9 — interactive/claude-native-install — tradeoff

**Question:** Should Claude Code update itself inside running containers?
**Options considered:** leave on (default) / off with DISABLE_AUTOUPDATER=1
**Chosen:** Leave on; no config.
**Decided-by:** human
**Justification:** Long-running containers stay current between rebuilds; the image sets only the starting version.
**Outcome:** applied
**Ref:** (pending)

## Q10 — interactive/claude-native-install — gate-resolution

**Question:** How do the installer's writes to ~/.claude.json fit with the committed rootfs/home/cua/.claude.json?
**Options considered:** run the installer after the COPY so it merges its keys / keep the order and copy its keys into the committed file by hand
**Chosen:** A separate RUN after `COPY rootfs/home/cua/`, as cua via `runuser`. The npm line keeps the other four CLIs where it was.
**Decided-by:** human
**Justification:** No guessing at Claude Code's internal key names, which may change.
**Outcome:** applied
**Ref:** (pending)

## Q11 — interactive/claude-native-install — gate-resolution

**Question:** Does checks.sh need a check that the native binary is the claude on PATH?
**Options considered:** keep `claude --version` only / add a `command -v claude` path check
**Chosen:** Keep `claude --version` only.
**Decided-by:** human
**Justification:** Nothing else in the image installs a claude binary any more, so no other one can shadow it.
**Outcome:** applied
**Ref:** (pending)

## Q12 — interactive/claude-native-install — gate-resolution

**Question:** Is reading install.sh enough, or must the native install be tested in a real build before the commit?
**Options considered:** commit after reading install.sh / a local arm64 build plus checks.sh (no gateway key) and `claude --version` in a `sudo -iu cua` login shell, then commit
**Chosen:** A local arm64-only build under a task-specific image name, checks.sh unchanged and run without a key, plus `claude --version` through `sudo -iu cua`. Commit only after these pass.
**Decided-by:** advisor
**Justification:** Reading install.sh does not test the RUN step or the runtime PATH. One platform only, because both-platform builds once filled this disk.
**Outcome:** applied
**Ref:** (pending)

## Q13 — interactive/claude-native-install — deviation

**Question:** The installer bakes a userID and machineID into /home/cua/.claude.json at build time. Keep them or remove them?
**Options considered:** keep (every container from the image shares one identity) / remove both at the end of the install RUN (each container makes its own on first run)
**Chosen:** Remove `userID` and `machineID` with jq at the end of the same RUN, after the installer and `claude --version`. jq writes a temporary file, and the original is replaced only when jq succeeds. Every other key and the cua ownership stay.
**Decided-by:** advisor
**Justification:** The local arm64 build (Q12) showed both keys in the merged file. Claude Code 2.1.337 uses a stored 64-hex userID as it is, so the published image would give every container the same ID. With the key absent, it makes and saves a new one.
**Outcome:** applied
**Ref:** (pending)
