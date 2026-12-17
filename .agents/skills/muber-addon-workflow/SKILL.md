---
name: "muber-addon-workflow"
description: "Read before building, fixing, testing or reviewing the Muber addon (a WoW Classic Mage portal-services addon): the build/test/check commands, how to prove a bug with a failing test first, what the offline fake-game harness can and cannot prove, and the release checklist for the maintainer."
---

# Muber addon workflow

This file is the method. The rules for code live in `AGENTS.md` at the
repository root; read it fully first. There is one steering file for all
agents (Qwen4/OpenCode or otherwise); do not create per-agent duplicates.

## 0. Before touching the addon

- Read `AGENTS.md`. It is the single source of truth for product behavior,
  repository map, hard rules, module rules, and commands.
- Work on one issue or task at a time on its own branch.
- Muber targets WoW Forever (Interface 16001, Classic content on the modern
  Midnight-engine client): **Lua 5.1 only**, standard library only, no
  external frameworks. LuaJIT is not a substitute (different table order and
  random numbers).
- MUBER is independent from Wuber: never import, copy at runtime, or reference
  Wuber identifiers (`WUBER`, `WuberNet`, `WuberDB`) in Muber code. When
  adapting a Wuber pattern (this file's origin), rewrite identifiers and
  assumptions for Muber.
- Muber never automates the player: no auto-casting portals, no protected
  actions from code. Chat and whisper traffic is initiated by the player.

## 1. Build, test, check

- Lua 5.1 only.
- After every change: `lua5.1 tools/check.lua` (parse, local limits, globals,
  load-time WoW API access, TOC vs module declarations, file sizes).
- While working: `lua5.1 tests/run.lua "<filter>"` runs only tests whose file
  name contains the filter.
- The runner derives its file list from `Muber.toc`; a file missing from the
  TOC is never loaded and never tested. If you add a file, add it to the TOC
  after its dependencies.
- Both commands must pass before a change is considered done. There is no CI
  here; the local run is the gate.

## 2. Addon hard rules (details in AGENTS.md)

- Never call live WoW API at file load time. Live reads go inside functions or
  guarded initialization; `tools/check.lua` fails on load-time access to known
  WoW globals.
- Guard every optional modern API with a type check before calling it.
- Combat lockdown: no frame creation, show/hide, move, anchor, or property
  change while locked. `UI/MainFrame.lua` has no combat gating; the only
  lockdown deferrals in the codebase are in `Core/Net/Transport.lua`
  (`InCombatLockdown()` for channel slot swaps,
  `C_ChatInfo.InChatMessagingLockdown()` for chat sends) - follow that
  pattern for new lockdown-sensitive calls.
- Addon messages stay within 250 bytes through the single paced outbox in
  `Core/Net/Transport.lua`. Never bypass the network pacing/cooldown
  constants in `Core/Constants.lua`.
- Trust only the sender of an event, never a name embedded in a payload.
- Event handlers run under pcall at the boundary in `Muber.lua`.
- If aura data is ever needed, prefer modern `C_UnitAuras` / `AuraUtil`
  helpers over legacy `UnitAura` index polling, and confirm each function
  exists on the supported client before use (measured client behavior:
  `references/secret-values.md`; taint and lockdown diagnostics:
  `references/taint-and-combat.md`).
- `Core/WhoDiscovery.lua` is a disposable experiment: do not let it drive
  production behavior, and do not edit it unless the task is about the WHO
  experiment.
- `references/` next to this file holds copied external reference docs
  (MIT-licensed, attribution in `references/README.md`). They are reading
  material for the rules above, not additional rules.

## 3. Offline testing: the fake game

- `tests/harness.lua` is a Lua 5.1 fake of the WoW API (frames, timers, addon
  messages, chat, saved variables, a manual clock) that loads every TOC module
  headless. Tests build worlds with `T.newWorld()`, add clients with
  `world:addClient(name, opts)`, drain timers with `T.settle(world)`, and read
  output with `T.clean(world)` / `world:visibleTexts()`.
- **Every fix gets a test that fails before the fix and passes after.** Write
  and run the proof test before touching addon code, and keep the test with
  the fix. A test must assert the promise, not the symptom.
- Test both sides of every yes/no check (a switch on and off, a channel joined
  and not, a packet valid and rejected).
- For anything networked (channel discovery, hello/goodbye, booking
  round-trips), use the two-client scenario: two clients in one world exchange
  addon messages and chat; assert on what each side sees.
- Test through the module boundary (`NS.Protocol`, `NS.Transport`,
  `NS.Net.Presence`, ...) rather than reaching into file internals.
- **The fake game is a guess.** A feature can pass every offline test and fail
  in the first minute in the real game (frame anchoring, channel behavior, and
  timing quirks are the classic misses). Never call a UI or network change
  done before it has been seen working in game.
- For gate methodology prior art (static checks, negative tests, a stub-based
  fake API), see `references/testing-gates.md`.

## 4. A fix round

1. Reproduce the finding as a failing test against today's code. If no test
   can fail, it is not a bug yet - say so.
2. Grep every helper and API you plan to call before writing it; confirm it
   exists in the fake and in the real API surface.
3. Make the fix minimal and local. Do not fix adjacent things in the same
   change.
4. Run `lua5.1 tools/check.lua` and the affected tests; then the full suite.
5. If the change alters player-visible behavior, update `CHANGELOG.md` under
   the next version heading.
6. Summarize: what changed, what the failing test now proves, and what still
   needs in-game verification.

## 5. In-game proof (the maintainer)

- Only the maintainer runs Muber in the real game. When a change needs
  in-game proof, give a short numbered list of exactly the steps needed, each
  with the question that step answers (e.g., "does the hello arrive on
  /reload", "is the offer whisper text correct").
- Anything periodic (beacons, heartbeats, discovery retries) must respect the
  pacing/cooldown constants in `Core/Constants.lua` and must survive a
  `/reload` without double-firing: state in the summary which state lives in
  `MuberDB`.
- New files in the TOC need a full game restart; other changes work with
  `/reload`. Say which in the summary.

## 6. Versions and release (the maintainer's)

- Bump the version in `Muber.toc` and update `CHANGELOG.md` in the same
  change; never reuse a released number.
- A release needs: full suite green, `tools/check.lua` with 0 failures, a
  changelog that covers everything since the last release players got, and a
  read of the diff for anything that talks to other players (wire format,
  payloads).
- Wire-format changes must stay compatible with the previous version for one
  release cycle when possible; say so explicitly when they are not.
- Pre-release review gate prior art: see
  `.agents/skills/muber-addon-workflow/references/review-checklist.md`.

## 7. Porting patterns from other addons

When adapting a pattern from Wuber or another addon: read the original
behavior, rewrite it against Muber's modules and identifiers, drop anything
specific to the source's infrastructure (CI, roles, localization, sites), and
add or update a test that pins the new behavior. Do not copy harness code
blindly - Muber's harness is smaller and covers exactly Muber's API surface.