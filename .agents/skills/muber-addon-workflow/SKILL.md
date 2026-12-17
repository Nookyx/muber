---
name: "muber-addon-workflow"
description: "Read before building, fixing, testing or reviewing the Muber addon (a WoW Classic Mage portal-services addon): how to prove a bug with a failing test first, what the offline fake-game harness can and cannot prove, the fix-round procedure, and the in-game proof steps for the maintainer."
---

# Muber addon workflow

This file is the method. The rules for code live in `AGENTS.md` at the
repository root; read it fully first. There is one steering file for all
agents (Qwen4/OpenCode or otherwise); do not create per-agent duplicates.

## 0. Before touching the addon

- Read `AGENTS.md` fully. It is the single source of truth for product
  behavior, repository map, hard rules, module rules, testing rules, and
  commands; this skill adds method only.
- Work on one issue or task at a time on its own branch.
- **Lua 5.1 only**, standard library only. LuaJIT is not a substitute
  (different table order and random numbers).

## 1. Build, test, check

- There is no CI here; the local run is the gate. After every change both
  commands in AGENTS.md §Commands must pass (`tools/check.lua`, then
  `tests/run.lua`); while working, the filtered form
  (`tests/run.lua "<filter>"`) runs one test file.

## 2. Hard rules

- The code rules live in `AGENTS.md` §Hard rules: load-time API access,
  type-check guards, combat lockdown, the trust boundary, aura APIs, the
  250-byte limit, network pacing, and the em-dash rule. Read them there;
  this skill does not restate them.
- Measured client behavior behind the lockdown and secret-value rules:
  `references/taint-and-combat.md` and `references/secret-values.md`. The
  `references/` copies are external reading material, not additional rules.

## 3. Offline testing: the fake game

- `tests/harness.lua` is a Lua 5.1 fake of the WoW API (frames, timers,
  addon messages, chat, saved variables, a manual clock) that loads every
  TOC module headless. The testing rules and helper interface live in
  `AGENTS.md` §Testing rules.
- Test both sides of every yes/no check (a switch on and off, a channel
  joined and not, a packet valid and rejected).
- For anything networked (channel discovery, hello/goodbye, booking
  round-trips), use the two-client scenario: two clients in one world
  exchange addon messages and chat; assert on what each side sees.
- **The fake game is a guess.** A feature can pass every offline test and
  fail in the first minute in the real game (frame anchoring, channel
  behavior, and timing quirks are the classic misses). Never call a UI or
  network change done before it has been seen working in game.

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
  /reload", "is the offer whisper text correct"). The standing checklist for
  network and UI changes is `VERIFICATION.md` at the repository root.
- Periodic state must survive a `/reload` without double-firing: state in
  the summary which state lives in `MuberDB`.
- New files in the TOC need a full game restart; other changes work with
  `/reload`. Say which in the summary.

## 6. Versions and release

- Use the `muber-release` skill (`.agents/skills/muber-release/SKILL.md`):
  version bump, CHANGELOG section, gates, tagging, push, and `gh`
  verification. Wire-format compatibility across releases is AGENTS.md hard
  rule 14. Pre-release review prior art:
  `references/review-checklist.md`.

## 7. Porting patterns from other addons

When adapting a pattern from Wuber or another addon: read the original
behavior, rewrite it against Muber's modules and identifiers, drop anything
specific to the source's infrastructure (CI, roles, localization, sites), and
add or update a test that pins the new behavior. Do not copy harness code
blindly - Muber's harness is smaller and covers exactly Muber's API surface.