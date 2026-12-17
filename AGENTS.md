# Muber Agent Guide

Muber is a standalone World of Warcraft Classic addon for Mage portal services.
Keep the project dependency-free: vanilla Lua 5.1, the WoW Forever addon API,
and the addon's own namespace only.

This file is the single steering document for all coding agents working in this
repository (Qwen4/OpenCode, or anything else). There is intentionally one file,
not per-agent duplicates: read it fully before changing code.

## Product behavior

- MUBER is a Mage portal/teleport services addon for WoW Forever (Interface
  16001; Classic content on the modern Midnight-engine client), published
  under GPL-3.0-only.
- MUBER is an independent addon. It must not read, write, depend on, or
  coordinate with Wuber at runtime. The MUBER wire prefix, hidden channel
  (`MuberNet`), and saved variables (`MuberDB`) are deliberately distinct from
  Wuber's (`WUBER`, `WuberNet`, `WuberDB`).
- MUBER whispers gossip, offers, and booking traffic through the player's own
  client; it never automates the player.
- The addon must remain playable under combat lockdown. While locked, it must
  not create, show, hide, raise, move, resize, anchor, or otherwise modify
  frames, and must never call `SetOwner`, `SetParent`, `SetPoint`,
  `EnableMouse`, or `RegisterForDrag`.

## Repository map

| Path | Role |
| --- | --- |
| `Muber.toc` | Interface, saved variables, and load order. The TOC is the single load-order source of truth; tests and tools read it. |
| `Core/Module.lua` | Tiny dependency registry (`NS.Module` / `NS.Mod`). |
| `Core/Constants.lua` | Constants: network pacing/cooldown budgets, listing TTLs, heartbeats, portals, DB defaults. |
| `Core/Util.lua` | Shared sanitizers and helpers. |
| `Core/Database.lua` | `MuberDB` defaults and migration. |
| `Core/Protocol.lua` | MUBER codec; every addon message stays within 250 bytes. |
| `Core/Net/Transport.lua` | Outbox pacing, channel checks, whisper traffic; the only file with combat/chat lockdown deferrals. |
| `Core/Net/Presence.lua` | Hello/goodbye, heartbeats, offline tracking. |
| `Core/Net/Discovery.lua` | Production discovery pipeline (drivers, riders, queries). |
| `Core/Net/Bootstrap.lua` | First-load bootstrap and channel join. |
| `Services/PortalServices.lua` | Learned spells, offers, listings, bookings. |
| `Core/Net/Beacons.lua` | Periodic beacon traffic. |
| `Core/Net/Inbox.lua` | Incoming MUBER packet routing. |
| `Core/Net/Diagnostics.lua` | Debug dumps and counters. |
| `Core/WhoDiscovery.lua` | Disposable WHO-list experiment; no production coupling. |
| `UI/MainFrame.lua` | The one UI frame; refresh functions are called directly from network events. |
| `Core/Commands.lua` | Slash commands. |
| `Muber.lua` | Lifecycle and event wiring; handlers protected at the boundary. |
| `tests/harness.lua` | Fake WoW environment (Lua 5.1 only, no WoW client). |
| `tests/run.lua` | Test runner. |
| `tools/check.lua` | Static checks: parse, TOC vs modules, load-time API access, sizes, pkgmeta coverage. |
| `tools/package.lua` | Builds the runtime release zip from the TOC file list; used by the release workflow. |
| `.pkgmeta` | CurseForge automatic-packaging config. `tools/check.lua` fails when a new top-level path is neither runtime content nor listed under `ignore:`. |
| `.github/workflows/release.yml` | Tag-triggered release: gates, package, publish the GitHub release that the CurseForge webhook imports. |
| `.agents/skills/muber-addon-workflow/` | Agent workflow skill and copied external references (see its `references/README.md` for attribution). |
| `.agents/skills/muber-release/` | Release cockpit skill: version bump, gates, tagging, push, and `gh` verification around the release workflow. |

## Hard rules

1. Ask, do not guess. If an instruction is ambiguous, contradicts an
   earlier statement or an existing rule, or admits several plausible
   readings with materially different outcomes, stop and ask the user
   before doing the work. When there are options, present them concisely,
   rate each 1-10 against the user's stated goals and this document,
   recommend one, and wait for a decision before anything user-facing or
   irreversible (pushes, tags, releases, deletions). Never make ungrounded
   assumptions about intent, environment, or earlier decisions; an unasked
   question costs one exchange, a wrong guess costs a retraction.
2. Use Lua 5.1 syntax only. No LuaJIT-only or Lua 5.2+ features.
3. Keep the addon dependency-free: no external libraries, no Ace3 or similar
   frameworks, no network access.
4. Never call live WoW API during file load. Put live reads inside functions
   or guarded initialization. `tools/check.lua` fails on load-time access to
   known WoW globals (see its `LOAD_TIME_GLOBALS` list).
5. Guard every optional modern API with a type check. Never assume an API
   exists.
6. Do not assume UI mutations are combat-gated: `UI/MainFrame.lua` has no
   combat gating. The only lockdown deferrals in the codebase are in
   `Core/Net/Transport.lua` (channel slot swaps behind `InCombatLockdown()`,
   chat/whisper sends behind `C_ChatInfo.InChatMessagingLockdown()`); follow
   that pattern for any new lockdown-sensitive call. Measured client behavior
   and diagnostics (taintLog, `ADDON_ACTION_BLOCKED`): see
   `.agents/skills/muber-addon-workflow/references/taint-and-combat.md`.
7. If aura data is ever needed, prefer modern `C_UnitAuras` / `AuraUtil`
   helpers over legacy `UnitAura` index polling, and confirm each function
   exists on the supported client before use (guard with a type check, as in
   rule 5). Measured secret-value behavior on the live client: see
   `.agents/skills/muber-addon-workflow/references/secret-values.md`.
8. Keep MUBER independent from Wuber. Do not import Wuber code or identifiers,
   and do not add runtime references to Wuber.
9. `Core/WhoDiscovery.lua` is a disposable WHO-list experiment: keep it
   separate from the production discovery pipeline, do not let it drive
   production behavior, and do not edit it unless the task is explicitly about
   the WHO experiment.
10. Keep addon messages within 250 bytes; the codec in `Core/Protocol.lua`
    enforces this.
11. Respect the network pacing/cooldown constants in `Core/Constants.lua`
    (`NS.Network`). Do not add timers or traffic that ignore them.
12. Never write em dashes (U+2014) in any Muber text: code, comments,
    docs, specs, changelogs, skills, or agent instructions. Use a
    regular dash (hyphen) or rephrase. There is no automated scan for
    this; every agent enforces the rule by writing correct text.

## Module rules

- Every file after `Core/Module.lua` declares its module via
  `NS.Module("Path.From.Toc", { "dependencies" })` with load-time dependencies
  that match the TOC order. `Core/Module.lua` itself never declares a module.
- Files receive `ADDON_NAME, NS` via `...` and fall back to `_G.Muber`.
- Add new files to `Muber.toc` after their dependencies. The TOC is the only
  load order; do not maintain a second list.
- Namespace everything through the module table. Do not create new globals;
  `tools/check.lua` fails the build on new global writes.
- Keep saved variables under `MuberDB` (SavedVariablesPerCharacter). Use
  `Core/Database.lua` defaults and migration for new fields.

## Testing rules

- Tests run under plain Lua 5.1 against `tests/harness.lua`, which fakes the
  WoW environment. No WoW client is needed.
- Tests must not require a running game, network, or live Blizzard APIs.
- Every new bug fix gets a regression test that fails before the fix.
- Every new behavior gets a test. Prefer testing through the module boundary
  (`NS.Protocol`, `NS.Transport`, etc.) rather than reaching into internals.
- Use the helper-table interface from `tests/harness.lua`:
  `T.test`, `T.eq`, `T.ok`, `T.newWorld()`, `world:addClient(name, opts)`,
  `T.settle(world)`, `T.clean(world)`, `world:visibleTexts()`.
- Do not add test-only branches to production code.
- Gate methodology prior art (offline checks, negative tests, stub harness):
  see `.agents/skills/muber-addon-workflow/references/testing-gates.md`.

## Commands

```bash
lua5.1 tools/check.lua              # static checks
lua5.1 tests/run.lua                # all tests
lua5.1 tests/run.lua "<filter>"     # tests whose file name contains the filter
lua5.1 tools/package.lua [label]    # build dist/Muber-<label>.zip; label defaults to the TOC version
```

Both gates must pass before a change is considered done. `tests/run.lua` derives
its file list from `Muber.toc`, so a file missing from the TOC is never tested.

## Release process

The `muber-release` agent skill (`.agents/skills/muber-release/`) implements
these steps with `gh` monitoring and verification; the tag-triggered workflow
remains the single publisher.

1. Bump `## Version:` in `Muber.toc` and `NS.Version` in `Core/Constants.lua`
   together (the version-sync check enforces this) and add a `## <version>`
   section to `CHANGELOG.md`; the release workflow uses that section as the
   release body. During prereleases both carry the full suffix (Policy B:
   `0.11.0-beta.5`, not `0.11.0`), so the in-game version print shows it;
   the final release drops the suffix.
2. Commit and push `main`.
3. Tag and push: `git tag vX.Y.Z && git push origin vX.Y.Z`. The tag version
   must match the TOC version exactly (suffix included); a prerelease suffix
   such as `-alpha`, `-beta.2` or `-rc1` marks the GitHub release as a
   prerelease. Each new prerelease for the same base version takes the next
   suffix number (`-beta` → `-beta.2`); published prereleases are never
   re-cut.
4. The release workflow (`.github/workflows/release.yml`) then verifies the
   tag, runs both gates, packages the TOC-listed runtime files with
   `tools/package.lua` into `dist/Muber-<tag-version>.zip` (so a beta and
   the final release never share a file name), and publishes the GitHub
   release with the zip.
5. CurseForge imports the release automatically through its repository webhook
   (project Settings → Webhooks); it packages the repository per `.pkgmeta`,
   so anything dev-only must stay listed under `ignore:` there.

## Git rules

- One logical change per commit; do not commit unrelated churn.
- Update `CHANGELOG.md` under a version heading when behavior changes.
- Do not commit generated artifacts or anything under a local scratch
  directory.
- Git transport is SSH: `origin` is `git@github.com:Nookyx/muber.git`,
  authenticated by the ssh-agent holding the maintainer's key. If the
  ssh-agent is not running or the key is not loaded (`ssh-add -l` lists
  nothing), ask the user to load it via their `sshkey` alias
  (`ssh-add ~/.ssh/id_ed25519`) before pushing. The `muber-release` skill
  §3 carries the full push procedure.