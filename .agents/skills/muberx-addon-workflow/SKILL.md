---
name: "muberx-addon-workflow"
description: "Read before building, fixing, testing or reviewing the MuberX addon (a WoW Classic Mage portal-services addon): how to prove a bug with a failing test first, what the offline fake-game harness can and cannot prove, the fix-round procedure, and the in-game proof steps for the maintainer."
---

# MuberX addon workflow

This file is the method. The rules for code live in `AGENTS.md` at the
repository root.

## 0. Before touching the addon

- Read `AGENTS.md` fully; it is the single source of truth. This skill adds
  method only.
- Work on one issue or task at a time.
- **Lua 5.1 only**, standard library only. LuaJIT is not a substitute
  (different table order and random numbers).

## 1. Build, test, check

- There is no CI here; the local run is the gate (`AGENTS.md` §Commands).

## 2. Hard rules

- The code rules live in `AGENTS.md` §Hard rules; read them there, this
  skill does not restate them. The UI layout rules (the header-to-first-row
  gap, icon/text alignment, gold text, hover on selectable rows) live in
  `AGENTS.md` §UI layout rules.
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

## 4. A change round (fix or new feature)

0. Apply the trigger test in `AGENTS.md` §Diagnostics upkeep and
   housekeeping before coding: only when the change hits a trigger (new
   wire kind, new state, timer/retry/back-off, new traffic, or a failure
   the UI does not surface) settle the `/muberx debug` surface in the spec
   or tracker row first. Presentational work needs no decision or record.
1. For a bug fix, reproduce the finding as a failing test against today's
   code. If no test can fail, it is not a bug yet - say so.
2. Grep every helper and API you plan to call before writing it; confirm it
   exists in the fake and in the real API surface.
3. Make the change minimal and local. Do not fix adjacent things in the same
   change.
4. Audit `/muberx debug` in both directions, per `AGENTS.md`
   §Diagnostics upkeep and housekeeping: add a surface when a trigger
   applies, and delete or update any line or counter the change removes,
   changes, or feeds. Pin the result with a test.
5. Run `lua5.1 tools/check.lua` and the affected tests; then the full suite.
6. If the change alters player-visible behavior, update `CHANGELOG.md` under
   the next version heading.
7. Summarize: what changed, what the failing test now proves, and what still
   needs in-game verification.

## 5. In-game proof (the maintainer)

- Only the maintainer runs MuberX in the real game. When a change needs
  in-game proof, give a short numbered list of exactly the steps needed, each
  with the question that step answers (e.g., "does the hello arrive on
  /reload", "is the offer whisper text correct"). The standing checklist for
  network and UI changes is `docs/VERIFICATION.md`.
- Periodic state must survive a `/reload` without double-firing: state in
  the summary which state lives in `MuberXDB`.
- New files in the TOC need a full game restart; other changes work with
  `/reload`. Say which in the summary.

## 6. Versions and release

- Use the `muberx-release` skill (`.agents/skills/muberx-release/SKILL.md`):
  version bump, CHANGELOG section, gates, tagging, push, and `gh`
  verification. Wire-format compatibility across releases is AGENTS.md hard
  rule 13. Pre-release review prior art:
  `references/review-checklist.md`.

## 7. Porting patterns from other addons

When adapting a pattern from Wuber or another addon: read the original
behavior, rewrite it against MuberX's modules and identifiers, drop anything
specific to the source's infrastructure (CI, roles, localization, sites), and
add or update a test that pins the new behavior. Do not copy harness code
blindly - MuberX's harness is smaller and covers exactly MuberX's API surface.