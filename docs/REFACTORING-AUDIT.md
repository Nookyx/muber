# Refactoring audit

Baseline: commit `d0a0667`, both gates green (`lua5.1 tools/check.lua`:
all checks pass with 4 size warnings; `lua5.1 tests/run.lua`: 448 passed,
0 failed). This document is the complete analysis for a refactoring
pass. It is written so the work can be executed from it alone: every
finding carries file and line evidence, every recommendation carries
exact files and steps, and Appendix A lists the traps that look like
bugs but are not, so they are not "fixed" by mistake. Nothing in this
document changes behaviour by itself. No wire, schema, pacing or
lockdown change is recommended anywhere in it.

Skills loaded for this audit: `implement-unattended`,
`muber-addon-workflow`. Method: full read of every production Lua
file in slices, mechanical export/caller inventory over all 139
tracked files, full read of `tools/`, `tests/run.lua` and the harness
assembly, and git-history growth measurement. Sub-audits of production
code, tools and tests were cross-checked against the main audit; all
findings below survived that cross-check except where Appendix A
records a rejected claim.

## Status

Living status, updated as each finding lands. `done` means the
work is committed and both gates are green; `partial` means part
of the finding is done and the rest is named; `decide` means it
waits on a maintainer decision; `pending` means untouched.

| Phase | Findings | Status |
|---|---|---|
| 0 - test truth | R-01 | done (`ef28867`) |
| 1 - dead code | R-06, R-16, R-22 | done (`34b8fe5`, `8e8aab7`, `51c296d`, `b2c499b`, `d1db8fc`, `c708d9f`, `ea7194d`, `bfa11f6`, `5596c2b`) |
| 2 - helper extraction | R-07, R-08, R-09, R-13, R-23 | done (`3e9074f`, `21bde68`, `b2dfda3`, `2cf582c`, `b601c79`, `adbe142`, `27d25c2`, `4f41eaa`, `0047f2c`, `30f984b`, `eb4f458`) |
| 3 - splits | R-02, R-03, R-04 | done (`9c51a60`, `50cbe4a`, `68d4b46`, `054a946`, `240afe3`, `6b97573`, `acd94d2`, `c5626d8`) |
| 4 - gate hardening | R-05, R-10, R-11, R-12, R-19 | done (`828e85d`, `1ccafa1`, `ed71be1`, `91c34e5`, `bdbd248`, `e15d6e0`, `e549621`) |
| 5 - decisions | R-14, R-15, R-20, R-21 | done (`4b3cc81`, `159df19`, `3b79ab6`, `aeb9e8b`) |

Per-finding status:

| ID | Status | Note |
|---|---|---|
| R-01 | done | `ef28867` |
| R-02 | done | `9c51a60`, `50cbe4a` |
| R-03 | done | `68d4b46`, `054a946`, `240afe3` |
| R-04 | done | `6b97573`, `acd94d2`, `c5626d8` |
| R-05 | done | `ed71be1` (negative fixtures, silent-skip fixes, all 14 checks print) |
| R-06 | done | Phase 1 commits above |
| R-07 | done | `3e9074f` |
| R-08 | done | Wrappers deleted in Phase 1; generic builder `b601c79` |
| R-09 | done | `27d25c2` through `eb4f458` |
| R-10 | done | `91c34e5`, `bdbd248` (shared `tools/toc.lua`; seed counts derived from `Core/Seed.lua`) |
| R-11 | done | `1ccafa1` (false KIND_GATES provenance comment corrected; flavor/generatedAt validated) |
| R-12 | done | `828e85d` (lockdown enforcement, SetParent, FontString layer; caught a real PortalsTab combat Show) |
| R-13 | done | Named only, not unified: `2cf582c` |
| R-14 | done | `aeb9e8b` (facade collapsed onto `NS.Net.Channel`) |
| R-15 | done | `3b79ab6` (key inventory documented at the reset site; no ownership restructure) |
| R-16 | done | `Encode` deleted, `MuberEatsPriceText` deleted keeping the colour-coded inline sites |
| R-17 | done | `3dad47b` (decimal `/muber price`) |
| R-18 | done | `e549621` (Channel.lua in repo map, dropdown description corrected; MUB-105 row already closed) |
| R-19 | done | `e15d6e0` (actions pinned by SHA, unzip installed, missing CHANGELOG section fails) |
| R-20 | done | `4b3cc81` (rune layer, `Theme.Rune` tokens, and pinning tests deleted) |
| R-21 | done | `159df19` (`loaded` only after a completed scan; `Ruleset` Forever consequence documented) |
| R-22 | done | `5596c2b` |
| R-23 | done | `2cf582c` |

## Verdict

The codebase is well wired. There are no unwired core paths, no
production module that nothing calls, no load-time API access, no
em dashes, no Wuber runtime references, and no dead protocol kind:
all 11 kinds in `Core/Net/Inbox.lua:24-27` are dispatched, all 11 are
in `Protocol.MIN_FIELDS` (`Core/Protocol.lua:38`), and every sender
goes through `Transport.SendChannel`/`SendWhisper`. The problems are
accretion, not architecture:

1. Small dead surface (dead accessors, constants, write-only state)
   that costs nothing at runtime but misleads every reader.
2. A handful of near-identical setter pairs and popup triples that
   should be one helper each.
3. Two production files over the 900-line warning gate, one of them
   still carrying the unfinished half of an earlier split.
4. Test growth without a dedup discipline: 23 of 448 registrations
   are byte-identical duplicates, and the word "coverage" in
   `tools/check.lua` does not mean test coverage.
5. `tools/check.lua` growing by one-off regex bandages, with no
   negative tests proving any of its 14 checks can fail.

None of this is release-blocking. All of it is safe to fix in phases
that never touch the wire. The single most valuable change is R-01
(test dedup), because it makes every later change cheaper to verify.

## Management summary

Ratings: **Risk** 1-10 is the risk of *leaving* the finding in place
(10 = release or correctness impact). **Impact** 1-10 is the payoff
of fixing it (10 = large reduction in future change cost). Effort is
in focused working sessions, not hours. "Keep" means verified good
as-is; do not refactor for its own sake.

| ID | Finding | Area | Risk | Impact | Effort | Recommendation |
|---|---|---|---|---|---|---|
| R-01 | 23 duplicate test registrations, byte-identical blocks in `ui_find_test.lua` and `appearance_test.lua` | tests | 4 | 9 | 0.5 | **DO first.** Delete duplicates, add duplicate-name detection to `run.lua`. |
| R-02 | `ui_find_test.lua` 1594 lines (6 under the 1600 fail cap); `ui_portals_test.lua` 1115 | tests | 6 | 8 | 1 | **DO.** Split by area, mirroring the production tab split. |
| R-03 | `Services/PortalServices.lua` 1068 lines, unfinished split (tracker claims the split was done; only the Transport half was) | Services | 5 | 8 | 2 | **DO.** Extract bookings/payment and offers modules behind the existing `NS.Services` facade. |
| R-04 | `UI/FindTab.lua` 1264 lines: 455-line build, 510-line refresh | UI | 4 | 7 | 1.5 | **DO after R-03 pattern is proven.** Extract row factory + request panel, keep build/refresh on `UI`. |
| R-05 | `tools/check.lua` 829 lines, 14 checks, no negative tests for any check; report prints only 10 of 14 `ok` lines | tools | 6 | 8 | 2 | **DO.** Add a check-self-test harness with broken fixtures; fix silent-skip paths; print all checks. |
| R-06 | Dead exports and constants: 6 Theme/Beacons/Settings/Transport exports, 7 constants, write-only state | production | 2 | 5 | 0.5 | **DO.** Delete in one commit. No behaviour change. |
| R-07 | Near-identical setter pairs in PortalServices (`SetFree`/`SetEatsFree`, `SetPrice`/`SetEatsDefaultPrice`, sound guards) | Services | 3 | 7 | 0.5 | **DO.** One helper each; preserve exact chat strings and broadcast behaviour. |
| R-08 | Settings popup triple (`Build/Toggle/Hide/Update` x Theme/Appearance/Sound) | UI | 3 | 6 | 0.5 | **DO.** One generic builder; delete the 6 dead Toggle/Hide wrappers. |
| R-09 | Test helper duplication: `openWindow` in 23 files, spell tables in 42, `openAppearance` in 9 | tests | 3 | 7 | 1 | **DO.** Shared `tests/helpers.lua` loaded by `run.lua`. |
| R-10 | TOC parsing duplicated x3 (check, package, run) with divergent dedup/version semantics; seed-build gate duplicated; seed expectations hard-coded in 3 places | tools | 5 | 6 | 1 | **DO (carefully).** Shared Lua TOC reader for tools; derive seed expectations from `Core/Seed.lua` data. |
| R-11 | `gen-api-surface.py` claimed harness consumer does not exist; snapshot never freshness-checked; check 12 hand-rolled JSON parser | tools | 4 | 5 | 1 | **DO.** Fix the false comment, add flavor/generatedAt validation, or drop the claim. Keep check 12 itself. |
| R-12 | Harness strictness gaps: no lockdown enforcement, no `SetParent`, ungated `CreateFontString` layer, `GetWidth` returns raw fields | tests | 7 | 7 | 2 | **DO in stages.** Lockdown enforcement first (highest client-crash value), then kind gates. |
| R-13 | Hard-coded tuning diverging from constants: Presence heartbeat 120 vs `HeartbeatSeconds` 60, `ChannelFlag` 180 vs `ChannelFresh` 90, `15*60` x2 vs `PresenceTTL` | Net | 6 | 5 | 0.5 | **DO, but decide first.** Confirm the divergences are intentional; then name them (`PresenceHeartbeatSeconds`, `ChannelFlagFresh`) or unify. Never silently merge. |
| R-14 | `Transport.*` re-export facade over `Channel` (11 one-line wrappers, mixed direct `ChannelMod` calls) | Net | 3 | 4 | 1 | **DO LATER.** Collapse callers onto `NS.Net.Channel` only after R-03; keep the facade until then. |
| R-15 | `NS.State` is an untyped free-for-all (50+ keys, written in 12 files, no owner, no reset inventory) | production | 5 | 5 | 1.5 | **DO LATER.** Document the key inventory in the file that resets it; do not restructure ownership without a failing test. |
| R-16 | `Protocol.Encode` and `Util.MuberEatsPriceText` are test-only conveniences; production re-implements the second inline at ~6 sites | production | 2 | 4 | 0.5 | **DO.** Delete `Encode`; adopt `MuberEatsPriceText` at the inline sites or delete it and keep inline. Pick one. |
| R-17 | `/muber price` parses only integers (`%d+`), so decimal prices the UI supports cannot be set from chat | Commands | 3 | 4 | 0.25 | **DO.** Accept `(%d*%.?%d+)` and let `SetPrice` validate. Add one test. |
| R-18 | Doc drift: AGENTS repo map omits `Core/Net/Channel.lua`; AGENTS says dropdowns are hand-built, code uses native `MenuUtil`/`WowStyle1DropdownTemplate`; tracker overstates MUB-105 | docs | 3 | 4 | 0.25 | **DO.** Fix the three statements. |
| R-19 | Release workflow: unpinned actions, assumes `unzip`, masks missing CHANGELOG section instead of failing, version extraction differs from check.lua | CI | 5 | 4 | 0.5 | **DO.** Pin actions, install `unzip`, fail on missing changelog section. |
| R-20 | Hidden rune layer: built, themed, hidden by design, pinned by 6 tests; `Theme.Rune` token family exists only for it | UI | 2 | 3 | 0.25 | **DECIDE.** Show it or delete build + token + tests. Keeping hidden-but-built is the worst of both. |
| R-21 | `Util.Ruleset()` effectively dead on Forever (no realm), so helper lists only ever accept `GLOBAL`; `Bootstrap.Initialize` reports `loaded=true` with `faction=nil` on early return | Net | 3 | 3 | 0.5 | **DO.** Fix the `loaded` flag; keep `Ruleset` (retail-shaped clients) but document the Forever consequence. |
| R-22 | `Database.sanitizeAxis` used once; theme and sound-kit sanitization hand-written in parallel | Core | 1 | 3 | 0.25 | **DO with R-06.** Generalize the one-caller helper to all three. |
| R-23 | Magic numbers in Discovery (`Maintain` interval 60/300, `PruneTable` future-tolerance 300) and Beacons (`3600` purge) | Net | 2 | 3 | 0.25 | **DO.** Move to `Constants.Network` with names. Low risk, do with R-13. |
| - | Keep: Module registry, Transport outbox, Inbox dispatch, Util sanitizers, Protocol.Pack, harness two-client model, check sandbox (3+4), seed strip logic | all | - | - | - | **KEEP.** See section 6. |

## The growth question: tests, tools, linting

**Is the growth intended? Partly yes, partly accretion. The rules
require the growth; nothing requires the duplication.**

The rules in AGENTS.md §Testing rules and §Process tiers mandate:
every bug fix gets a failing regression test first, every new
behaviour gets a test, and every in-game API crash becomes a
harness-strictness test plus a static check where decidable. A
project following those rules *will* grow tests and `check.lua`
monotonically. Measured: over the last 150 commits production Lua
grew about 18% (about 8,400 to 9,900 lines) while `tests/` grew
about 33% (9,568 to 12,758 lines) and `tools/*.lua` grew about 123%
(541 to 1,205 lines, almost all `check.lua`). A test-to-production
ratio of 13,644 to 9,894 lines (1.38:1) and 448 tests for 30 TOC
files (15 per file) is high but defensible for a networked addon
whose only offline oracle is the harness.

What is *not* intended, and is the actual defect, is that growth
was append-only:

- **Tests were copied, not refactored.** `tests/ui_find_test.lua`
  contains the same 355-line block three times (offsets +372 and
  +634), and two adjacent identical tests at lines 498 and 516.
  Verified mechanically: 448 registrations, 425 unique names,
  23 extra registrations, 13 of them byte-identical bodies
  (hash-verified over the first 4,000 bytes of each test). A
  commit in history (`ceae0b2`, "split Find layout tests out of
  ui_find_test.lua, drop duplicate blocks") already fixed this
  once for one section; the rest of the file re-accumulated the
  same pattern. This is process failure, not rule failure: the
  rule mandates tests, nothing mandates deduplication, and
  `run.lua` has no duplicate-name detection to catch it.
- **`check.lua` grew by bandage, not by architecture.** 332 lines
  at inception, 729 after the API-surface commit, 829 after the
  provenance commit. Checks 11 (draw layers), 13 (`.width`) and
  14 (provenance) are 24-130-line regex scans added after
  specific crashes. That is exactly what rule 19 asks for, but
  each check was added without a negative test proving it fails,
  without a shared file-reading helper (every TOC file is opened
  up to 7 times), and without a shared directory-listing helper
  (re-implemented in checks 5, 6, 8, and broken Unix-only in 14).
  The result is a gate that is green and trusted but whose
  individual checks have never been observed to fail.
- **Series files multiplied instead of consolidating.** Eight
  `modern_*` files (43 tests) re-assert the same button/card
  geometry from the same `openAppearance` helper; six `rating_*`
  files repeat the same `GetWidth == ceil(GetStringWidth())+4`
  assertion with only the bound differing. These are not wrong,
  but each new feature paid the full setup cost again because
  there is no shared helper module (R-09).

**How it should be done properly.** Keep the mandate (failing
test first, harness strictness per crash, check per decidable
class) and add four disciplines that cost almost nothing:

1. **Duplicate detection in the runner.** `run.lua` fails if two
   registrations share a name. One 5-line check; prevents the
   exact failure above forever.
2. **A negative test per `check.lua` check.** A fixture directory
   with one broken file per check, run against a copy of
   `check.lua` pointed at the fixture. This is the only way to
   know a check can fail. `package.lua` already has this shape
   (`tests/package_test.lua`); `check.lua` should get the same.
3. **A shared test-helper module and a shared TOC reader.**
   Helpers (`openWindow`, `openAppearance`, spell tables) and the
   TOC parser live once (`tests/helpers.lua`, `tools/toc.lua`),
   not in 23 files and 3 tools.
4. **A growth budget with a split trigger, already half-written.**
   The 900-line warning exists; enforce its stated remedy by
   making the warning block a release if it is not addressed
   within one release cycle, instead of living with 4 warnings
   permanently. `ui_find_test.lua` at 1594 lines, 6 under the
   fail cap, shows the warning is currently decorative.

With those four, growth stays (correctly) proportional to
features and stops being proportional to copy-paste.

## 1. Production code

### 1.1 Wiring verdict

Every production export is reachable, with two kinds of exception:
dispatch-by-string (`UI:Refresh` calls tab methods by name from
`TAB_REFRESH`, `UI/MainFrame.lua:187-193,251`) and callback passing
(`Util.After(..., NS.Net.VersionCheck.OnLogin, ...)` at
`Muber.lua:100`). Counting those correctly, the only production-dead
exports are in R-06. The module graph itself is sound: `NS.Module`
enforces load order at runtime, `tools/check.lua` check 2 enforces
it statically, and the TOC is the only load-order list. The
`laterDependencies` third argument is used by 6 modules and is
**never validated** by check 2 (it parses only the first `{...}`
block, `tools/check.lua:150`) - a typo there passes silently. Add
validation for it in R-05.

The one structural smell is the `Transport`/`Channel` relationship:
`Transport` hard-depends on `Channel`, `Channel` reaches back
through `NS.Modules["Core.Net.Transport"]` (`Core/Net/Channel.lua:20`),
and `Transport` re-exports 11 one-line `Channel` wrappers
(`Core/Net/Transport.lua:42-51`) while also calling
`ChannelMod.ResolveChannel()` directly at lines 284 and 397-398.
Every caller outside the Net folder uses `Transport.*`, so the
facade is load-bearing today. It is not wrong; it is a migration
seam that was never finished. R-14 finishes it or removes it
deliberately - do not leave both call styles growing.

`NS.State` is the second smell. It is a free-form table created in
`Database.Initialize` (`Core/Database.lua:188-216`) with 20 keys,
plus keys added lazily by Inbox, Presence, NotFound, Beacons and
Services. Nothing documents the full key inventory, nothing
resets keys that are session-scoped but written lazily, and
`NS.State.lastPresenceSent` (`Core/Net/Presence.lua:53`) is written
once and read nowhere. This is workable but fragile: a future
feature that assumes a key exists after `/reload` will find it
missing. R-15 documents the inventory at the reset site and
removes the write-only key; it deliberately does not restructure
ownership.

### 1.2 Dead code (delete; no behaviour change)

| Item | Evidence | Delete |
|---|---|---|
| `Theme.AccentText`, `Theme.TextSecondary` | `Core/Theme.lua:156,158`; no caller anywhere; text colour is computed by `ContrastText` (`UI/Widgets.lua:130-134`) and only `TextPrimary` is used. The `TextSecondary`/`AccentText` tokens in all 4 palettes (lines 33, 48, 63, 78, 34, 49, 64, 79) go with them. | accessor + token |
| `Beacons.StatusText` | `Core/Net/Beacons.lua:268`; Settings prints Presence/Transport/Discovery only (`UI/SettingsTab.lua:342-344`), `/muber status` prints Transport/Discovery only (`Core/Commands.lua:86-87`). | function |
| `UI:Toggle/HideThemePopup`, `Toggle/HideAppearancePopup`, `Toggle/HideSoundPopup` | `UI/SettingsTab.lua:258,262,291,295,326,330`; dropdowns expose `toggle()`/`close()` directly and tests call those. Only `Build*Popup` and `Update*Popup` are live. | 6 functions |
| `Transport.RestrictionFlag` export | `Core/Net/Transport.lua:90`; local used only by `DebugText` (line 437). `/muber debug` re-implements the probe inline (`Core/Commands.lua:141-144`) - use the export there instead of duplicating. | export only, keep local; fix Commands |
| `Constants.Network.DriverTTL`, `WhisperDriverTTL` | `Core/Constants.lua:31-32`; expiry goes through `ListingTTLFor` using `NS.ListingTTL`/`WhisperListingTTL` (lines 15-16, 400-402). | 2 constants |
| `Constants.Network.QueryRoundStep` | `Core/Constants.lua:36`; `WhisperRound` uses `QueryRoundMax` only (`Core/Net/Discovery.lua:487`). | 1 constant |
| `NS.ScanReplyCooldown`, `NS.InterfaceVersion`, `NS.MageNameColor`, `NS.Name` | `Core/Constants.lua:13,19,239,9` plus aliases at 392, 405, 432; no caller. Mage-blue names use `Theme.MageCode()`; `InterfaceVersion` lives in the TOC only. | constants + aliases |
| `MuberDB.earnings` default | `Core/Constants.lua:326`; never read or written in production; earnings live in `stats.provider.gold`. Only `tests/database_test.lua:11` asserts it. | default + assertion |
| `NS.State.lastPresenceSent` | `Core/Net/Presence.lua:53`; written, never read or reset. | write |
| `Transport.joinFails` / `Transport.warned` mirrors | `Core/Net/Transport.lua:20-21`; written via `T()` in Channel, never read back; the live source is the file-local `joinFails` (`Core/Net/Channel.lua:23`) and `warned` is read only through `T().warned` in Channel itself. | mirrors; keep Channel locals |
| `UI.modernHeaderBar` | `UI/MainFrame.lua:339`; assigned, never read (unlike `surfaceFill`/`shadowTex`/`runeTex`, which tests pin). | assignment |
| `FindTab.BuildFilterDropdown` | `UI/FindTab.lua:133-135`; pure passthrough to `WidgetsMod.CreateDropdown`, 2 call sites. | wrapper, call `CreateDropdown` directly |
| `Appearance.CurrentName` | `Core/Appearance.lua:39-41`; returns `Current()`. Callers: `Layout.lua:85`, `SettingsTab.lua:280`, 2 tests. | alias; call `Current()` |
| `Services` local `SendWhisper` | `Services/PortalServices.lua:84-86`; identity wrapper over `TransportMod.SendWhisper`. | wrapper |
| `Discovery` local `Now`/`Key`/`CleanName` and equivalents in Beacons, Presence, NotFound | one-line pass-throughs to `UtilMod.Now()` etc. | Keep only where they hide a real indirection; delete the pure ones in the same commit as any file they touch. Do not churn files solely for these. |
| `TruncateNote` | `UI/FindTab.lua:147-150`; the file itself states every writer caps at `NoteMaxChars`, so the ellipsis branch never fires on real data. | Delete the function and call site, or keep it as an explicit defensive guard. Either is fine; do not leave both the guard and the claim that it is unreachable. Recommend delete: the wire cap is enforced at `Protocol.CleanField` (64-char field cap) and at every writer. |

Test-only conveniences (R-16): `Protocol.Encode`
(`Core/Protocol.lua:54-58`) is used by 2 test files only; every
production send builds a field table and calls `Pack`. Delete
`Encode` and convert the 3 test call sites to `Pack`. The converse
case is `Util.MuberEatsPriceText` (`Core/Util.lua:315-318`): a
correct single source for "free vs price" that production does
*not* use - the free-or-`FormatGold.."g"` logic is re-implemented
inline at `UI/FindTab.lua:951-954,1135-1157` and
`UI/PortalsTab.lua:699-706,760-795`. Adopt it at those sites and
delete the inline copies. `Beacons.SendWhisperQuery`
(`Core/Net/Beacons.lua:200-203`) is test-only; production queries
go through `Discovery.Probe` and `Beacons.PingChannel`. Delete it
and rewrite the one test (`tests/network_test.lua:159`) against
`Discovery.Probe`.

### 1.3 Duplication

**Setter pairs (PortalServices).** `SetFree` (lines 633-647) and
`SetEatsFree` (693-708) are field-for-field mirrors: stash the
previous default, zero it, restore on uncheck, broadcast if
online, print, refresh. `SetPrice` (596-617) and
`SetEatsDefaultPrice` (676-689) share validation, clamp,
broadcast and refresh. Extract `SetFreeSwitch(stateKey, stashKey,
fieldName, messages)` and `ValidateGoldInput(text)` and call them
from both; preserve the exact chat strings (tests pin them).
`PlayRequestSound` (177-182) and `PlayAcceptSound` (187-192)
differ only in kit name - extract `PlayGuarded(kit)`.

**Kind-to-key mapping.** `SetMuberEats` (714-729) and
`SetMuberEatsPrice` (734-747) duplicate the `food`/`water` to
`foodPrice`/`waterPrice` mapping, as does `EatsPrice` (652-658).
One `EatsKeys(kind)` returning `{ priceKey, offerKey, label }`.

**Guards and clocks.** `GetTime()`-falling-back-to-`Util.Now()`
is duplicated verbatim in `Transport.lua:64-72` and
`Channel.lua:32-40`. Put `Util.BootTime()` in Util and delete
both. `Util.CanMutateUI()` is re-implemented inline in
`Channel.lua:123-126`; call the Util function. Chat-lockdown
probing exists twice: `Transport.IsLocked` (73-82) and
`Services.ChatMessagingLocked` (139-147). One lives in Util;
Transport and Services both call it. `Discovery.Probe`,
`WhisperRound` and `SendGossip` all repeat the offline-record
future check (`(untilAt or 0) > now or (rejectedUntil or 0) > now`)
- `Discovery.IsOffline` already exists for this; use it in
`SendGossip`'s `GossipNames` and in `Probe` where the raw fields
are read.

**Gold rendering.** `Util.FormatGold` is the single numeric
renderer, but the display form `GoldCode .. FormatGold(x) .. "g|r"`
is pasted at about 15 sites (StatsTab, FindTab, PortalsTab,
Services). Add `Util.FormatGoldText(amount)` returning the
coloured form and use it everywhere. The RGB triple is indexed
by hand as `Gold()[1], Gold()[2], Gold()[3]` in 7 PortalsTab
sites while `Widgets.lua:268,386` and `FindTab.lua:891` use
`unpack(ThemeMod.Gold())` - pick one form (explicit indices, per
the comment at `MainFrame.lua:98-101` explaining why `unpack` in
a non-tail position truncates) and use it everywhere.

**Layout.** `Core/Layout.lua` centralizes Find geometry, but
pitches stay file-local: PortalsTab 36/32 and 28, StatsTab 22,
SettingsTab 28, FavoritesTab 46/42, FindTab 28 and 9.5px/char.
This is mostly fine - pitches are tab-specific - but
`Layout.Geometry` redundantly reassigns `FindRowPitch/Height`
to 30/26 at line 77 (already copied at 56-57) and declares
`FavoritesRowPitch/Height` only inside `Geometry` (lines 61-62,
79) with no `Layout.Favorites*` source fields. Hoist the
Favorites fields to module level, delete the redundant
reassignment. Build code mutates file-local geometry globals
(`FindTab.lua:307`, `FavoritesTab.lua:207`); acceptable, but
document that `Build*Tab` must run before any refresh reads
them - it already does via `UI:Show`.

**Sanitizers.** `Protocol.CleanField`, `Util.SanitizeNote` and
`Util.Str` are overlapping normalize-and-truncate pipelines
with genuinely different semantics (wire separator safety vs
note whitespace vs control stripping). Do not merge them. The
only safe shared piece is the trim/collapse chain inside
`SanitizeNote` and `CleanField`; leave both unless a failing
test shows drift.

### 1.4 Files over the warning gate (R-03, R-04)

`tools/check.lua` warns at 900 lines and fails at 1600; AGENTS.md
says the response to a warning is to split by area, never raise
the cap. Two production files are over, and one split already
happened half-way: the tracker entry for the Transport/Channel
split is marked implemented, and Transport *was* split, but
`Services/PortalServices.lua` still holds everything at 1068
lines. There is no `Services/Bookings.lua` in the TOC.

**PortalServices (1068) - split by area, keep `NS.Services`
as the facade** (the proven Transport/Channel pattern):

| New file | Contents (current lines) | TOC position |
|---|---|---|
| `Services/PortalServices.lua` (slim) | Learned spells, `PortalPrice`, `PortalSummary`, `ParsePortalSummary`, `EatsPrice`, `RequestTotal`, setters, favorites, listings queries | first |
| `Services/Bookings.lua` | `HandleIncomingRequest`, `FindIncoming`, `SendUnavailable`, `UpdateOutgoing`, `SamePlayer`, `HasPendingOutgoing`, `HandleBookingMessage`, `RequestPortal`, `ReplyToRequest`, `SendReview`, `HandleReview`, payment watch (`ReadMoney`, `BestPaymentMatch`, `RecordPayment*`, `WatchMoneyReset`, `OnPlayerMoney`), `TrimRequests`, `lastRequestAt` | after PortalServices |
| `Services/Sounds.lua` (or keep in PortalServices) | `PlayRequestSound`, `PlayAcceptSound`, `PlaySoundTest`, `ResolveRequestSoundKit`, `PlaySoundKit`, `ChatWhisper`, `ChatMessagingLocked`, invite helpers | after Bookings |

`Bookings` and `Sounds` register as their own `NS.Module`s and
`PortalServices` re-exports the booking entry points that UI,
Inbox and Muber call, exactly as `Transport` re-exports
`Channel`. Shared state (`lastRequestAt`) stays in Bookings;
`BumpStats` moves to PortalServices and is called through the
facade. Wire impact: none - the functions move, the signatures
do not. Tests: `network_booking_test.lua`, `payment_test.lua`,
`request_throttle_test.lua`, `rating_*` keep passing unchanged
because they call through `NS.Services`. This is the
highest-risk refactoring item (R-03); do it with the full suite
run after each move, one move per commit.

**FindTab (1264) - split by area, keep methods on `UI`:**

| New file | Contents | Notes |
|---|---|---|
| `UI/FindRows.lua` | `CreateMageRow`, `SelectMage`, `OpenRowContextMenu`, `TruncateNote` (or delete per 1.2), `DestinationsForListing`, `RateLabelWidth` | row factory only |
| `UI/FindRequestPanel.lua` | request-box build and refresh (portal/Eats check rows, rate row) | the largest single chunk |
| `UI/FindTab.lua` (slim) | `BuildFindTab` (filters, scroll list, headers), `RefreshFind` (status, filters, section rendering, selection sync) | target under 900 |

`FindTab.lua:1-147` (geometry constants) stays with FindTab;
the split files read the same `UI` table fields. Do not split
`RefreshFind` into per-section functions in the same commit as
the file move - two changes, two commits.

**PortalsTab (813)** is under the gate and coherent (one tab,
build + refresh). Leave it.

### 1.5 Constants and tuning (R-13, R-23)

`Core/Constants.lua` is the only tuning home, but three
divergences need a decision, not a silent fix:

- `Presence.HEARTBEAT_SECONDS = 120` with jitter `math.random(0, 20)`
  (`Presence.lua:15,161`) versus `Constants.HeartbeatSeconds = 60`
  and `BeaconJitterSeconds = 10` feeding Beacons. This predates
  everything (initial commit). It may be intentional - H
  presence and D beacons are different traffic - but nothing
  says so. Decision: rename the Presence local to
  `PRESENCE_HEARTBEAT_SECONDS` and add a comment stating the
  distinction, *or* unify to 60. Do not unify without checking
  the maintenance-tick budget (5s ticker, `Muber.lua:22`).
- `Beacons.ChannelFlag` uses hard-coded `180` (`Beacons.lua:45`)
  while `Constants.Network.ChannelFresh = 90` gates Discovery.
  Either the flag means "other traffic seen within 2x freshness"
  (then name it `ChannelFlagFresh = 2 * ChannelFresh`) or it is
  drift. Decide, then name it.
- `Presence.lua:167,176` hard-code `15 * 60` instead of
  `Constants.PresenceTTL` (line 220), which `PortalServices:823`
  already uses. Use the constant; the comment at
  `Constants.lua:217-219` already claims Presence prunes on the
  same figure, which is false today.

Also move `Discovery.Maintain`'s interval `open and 60 or 300`
(`Discovery.lua:695`), `PruneTable`'s future tolerance `300`
(line 70) and `Beacons.Tick`'s `3600` purge (line 264) into
`Constants.Network` with names (`MaintainOpenInterval`,
`MaintainClosedInterval`, `FutureTolerance`, `QueryCooldownPurge`).
Duplicate *values* that are semantically distinct
(`ProbeFreshHelper`/`ProbeFreshGossip` both 2h,
`GoodbyeFresh`/`GossipFresh` both 1800, `RejectedCooldown`/
`OfflineCooldownSecond` both 1800, `CandidateTTL`/`PeerTTL`
both 14d) should keep separate names - they are tuned
independently - but add one comment per pair saying they are
deliberately equal today. `NS.Network` and `Constants.Network`
are the same table; the dual `NS.X` / `Constants.X` aliasing
(lines 388-434) is redundant but harmless. Do not de-alias it:
it would touch every file for no behaviour gain. Document the
rule instead: new constants go on `Constants` first, `NS` alias
only if a caller already uses the `NS.` form.

### 1.6 Small behaviour gaps found while auditing

- **Slash decimal prices (R-17).** `/muber price 0.50` fails:
  `Commands.lua:94` matches only `(%d+)$`. `Services.SetPrice`
  accepts decimals. Fix the regex to `(%d*%.?%d+)` in both
  branches and add a test. This is the only user-visible gap
  found in the audit.
- **Bootstrap loaded flag (R-21).** `Bootstrap.Initialize`
  sets `helperState.loaded = true` before the early
  `if not faction then return 0 end` (`Bootstrap.lua:39-40`),
  so `Bootstrap.Info()` can report loaded with no faction.
  Set the flag after the faction check.
- **Duplicate faction logic.** `Util.Faction() == "Alliance"
  and "A" or "H"` is pasted in `Discovery.lua:421,559,576` and
  `Beacons`/`Presence` use `Util.FactionCode()` instead.
  `FactionCode` returns `""` when unknown and the `and/or`
  form returns `"H"` for unknown - a latent divergence. Use
  `FactionCode()` everywhere and treat `""` as "skip" (the
  callers already guard on empty faction in most paths;
  `Probe` at `Discovery.lua:421` does not - add the guard).

### 1.7 What is over-engineered, honestly

Very little, and most of it is cheap. The `Theme` module has
29 one-line accessors; that is token indirection, and the
alternative (callers reading `Theme.Current().Gold` directly)
would scatter theme knowledge. Keep it, minus the two dead
ones. The `Transport` facade is a migration seam, not
over-engineering. `NS.Module` with `laterDependencies` is
proportionate for a 30-file addon and already catches real
load-order errors. `VersionCheck` looks like YAGNI - the
current version is suffixed, so `ParseVersion` returns nil and
the whole module is inert until a stable release - but it is
the documented ForeverDungeonJournal model, wire-compatible,
and deleting it would cost more to restore than keeping it.
Keep it, inert. The hidden rune layer (R-20) is the one case
of deliberate dead weight kept "for later"; decide.

## 2. Tests

### 2.1 Inventory

66 `*_test.lua` files, 448 `T.test` registrations, 425 unique
names, 13,644 lines (53% of all Lua in the repo). Production:
30 TOC files, 9,894 lines. The split by area:

| Area | Files | Tests | Verdict |
|---|---|---|---|
| UI shell (`ui_test`, `golden_geometry`, `combat_lockdown`, `escape_close`, `lockdown_consistency`, `ui_bounds`) | 6 | 39 | Good. `ui_bounds` and `golden_geometry` are the model for geometric proof. |
| FindTab (`ui_find`, `ui_find_layout`, `ui_find_request`, `ui_find_reviews`, `ui_find_eats_cells`, `find_redesign`) | 6 | 66 | `ui_find_test.lua` itself is the problem (R-01, R-02); satellites are clean. |
| PortalsTab (`ui_portals` + 3 satellites) | 4 | 41 | Main file 1115 lines; satellites re-cover FREE/default-price territory. Consolidate on split. |
| Other tabs/widgets (`ui_favorites`, `ui_stats`, `settings`, `ui_minimap`, `ui_dropdown`) | 5 | 62 | Sound. |
| Appearance/Theme/Layout + `modern_*` (8 files) | 11 | 77 | 43 of these are `modern_*` re-asserting the same geometry from the same helper. Merge to one `modern_test` plus a geometry file. |
| Rating/Seed | 8 | 27 | Six `rating_*` files repeat the same label-width assertion; three repeat `outgoing == 20`. Merge to one `rating_test`. |
| Core (`util`, `factioncode`, `database`, `protocol`, `hardening`, `module`, `commands`) | 7 | 36 | Good. `protocol_test` should move to `Pack` after R-16. |
| Net/Services | 17 | 90 | Best area. Two-client scenarios are real. No dedicated files for `Channel`, `Presence`, `Bootstrap`, `Diagnostics`, `Muber.lua` - coverage there is incidental through Transport/Services tests. Add `channel_test` (pause, join throttle, filters) and `presence_test` (heartbeat, goodbye cap) when R-03/R-14 land. |
| Harness/package | 2 | 10 | `harness_strictness_test` is legitimate rule-19 work. `package_test` is the only file without a world; it shells out to `tools/package.lua`. |

### 2.2 Duplication (R-01, R-02)

Verified mechanically, not by reading: splitting on
`T.test("` and hashing bodies shows 20 extra registrations in
`ui_find_test.lua` (47 registrations, 27 unique names) and 3
in `appearance_test.lua`. The duplicated blocks are
byte-identical copies at fixed offsets (+372 and +634 lines in
`ui_find_test.lua`): "the status dot rides inside the header
bubble" appears 6 times, including two adjacent copies at
lines 498 and 516; "listing rows show the driver's average
rating", "selecting a row shows the portal check list", "the
Request Portal button stays visible but disabled", "an expired
or filtered-out selection clears itself", "the destination
filter narrows the list", "the header bubble reports the
network state" each appear 3 times. Deleting the duplicates
removes about 700 lines and changes nothing else. The fix
that prevents recurrence is 5 lines in `run.lua`: fail if a
test name is registered twice. Do R-01 before anything else;
it is the cheapest risk reduction in the repo.

Cross-file duplication is subtler and should be merged, not
deleted outright, because each file pins a slightly different
angle: the three disabled-ghost suites (`modern_buttons`,
`modern_button_states`, `modern_settings`), the three
rating label-width suites (`rating_label_history`,
`rating_label_width`, `rating_measured`), and the
FREE/default-price assertions split between `ui_portals_test`
and `ui_portals_eats_default_test`. Merging means one helper
plus one test per distinct assertion, not one file per
feature.

### 2.3 Helpers (R-09)

There is no shared helper module. `local function openWindow`
appears in 23 files, the alliance-mage spell table in 42,
`openAppearance`/`openModern` in 9. `run.lua` loads test files
with only the harness `T` as vararg. Add `tests/helpers.lua`
loaded by `run.lua` before the test files, exporting
`openWindow(client)`, `openAppearance(client, name)`,
`ALLIANCE_MAGE_SPELLS`, `injectListings`, `seedBooking` and
the common `settle`+`open` sequence. Migrate files one at a
time; the helper must not change any assertion. This is what
makes R-01/R-02 safe: the split files share one setup instead
of three copies.

### 2.4 What tests prove, and what they do not

The suite is not tautological. Every `*_test.lua` except
`package_test` loads real production modules through
`world:addClient` and asserts on production transforms;
deleting a production module fails the suite. Fixture injection
(`injectListings`, `seedBooking`) is legitimate: it sets up
state, the assertion is on production code.

Three categories prove less than they claim:

- **Token-vs-token geometry.** `golden_geometry_test` and
  several `modern_*` tests recompute expected values from the
  same `Layout` tokens they then compare UI fields against.
  A token change moves both sides, so only the *wiring* is
  pinned, not the value. Keep these as wiring tests, but add
  one literal-value test per token set (the numbers written
  out in the test) so a token change is a deliberate act.
- **Fake-metric assertions.** `GetWidth == ceil(GetStringWidth())+4`
  uses the harness's modelled FRIZQT advance table
  (`harness_world.lua:180-190`), not the real client. It
  proves production calls the metric, not that the row fits
  in game. Keep, but label the intent in the test name
  ("width follows the measured metric").
- **Harness-pinning tests.** `harness_strictness_test`
  (3 tests) and `rating_label_width_test.lua:36` (asserting a
  literal string has length 25) test the harness, not shipped
  behaviour. The first is intended by rule 19; the second
  should be deleted.

### 2.5 `run.lua` gaps

- No duplicate-name detection (R-01).
- No enforcement that a test called `T.clean(world)`. Every
  file except `package_test` does so voluntarily; one forgotten
  call silently drops the error/violation/250-byte assertions.
  Wrap each test in `run.lua` with a world stack check, or
  document that `T.clean` is mandatory and add a lint for it
  in `check.lua`. Prefer the runner check: it cannot be
  forgotten.
- A test file that fails to load aborts the whole run
  (`run.lua:88-99`) before any test executes. Acceptable for
  now; with 66 files it means one syntax error hides 448
  results. Better: record the load failure, continue, and
  fail at the end.
- The header claim that the test file list is derived from
  the TOC is half true: production load order is derived from
  the TOC (`harness_methods.lua:8-27`); the test list is
  `ls tests/*_test.lua` (`run.lua:32-49`). Say so in the
  header. A new `*_test.lua` is auto-discovered (good), but
  nothing checks that a new TOC module has a test file - which
  is why `Channel`, `Presence`, `Bootstrap`, `Diagnostics`
  and `Muber.lua` have no owner file.

## 3. Tools and linting

### 3.1 `tools/check.lua`: check-by-check verdict

829 lines, 14 checks. The success report prints only 10 `ok`
lines (`tools/check.lua:813-822`): checks 11, 12, 13 and 14
(draw layers, API surface, `.width`, provenance) run but are
never printed as passing, so a green run does not show they
ran. Fix the report first - it is two lines.

| # | Check | Can fail? | Verdict |
|---|---|---|---|
| 1 | Parse (`loadfile`, Lua-only TOC entries) | Yes | Keep. `"t"` mode flag at line 103 is a Lua 5.2+ feature; harmless in 5.1 (extra arg ignored) but remove it or assert it is ignored, so the gate stays 5.1-honest. |
| 2 | TOC vs `NS.Module`, dependency order | Yes, but fragile | Keep, fix. Regex counts `NS.Module(` in comments/strings; `[^)]*` stops at the first `)`; third argument (`laterDependencies`, used by 6 modules) is never validated. Parse the call properly or validate the second table too. |
| 3+4 | Load-time API sandbox + global-write whitelist | Yes | **Keep - the most valuable check.** `DummyObject` returns a function for any method, so `CreateFrame(...):AnyMethod()` at load passes unconditionally; acceptable, since check 1 + the FORBIDDEN read list catch the real cases. `GetSubZoneText`/`GetRealZoneText` are dead entries (no production use) but preventive; keep. `os.*` is unrestricted (used in `PortalServices:108-109`, `StatsTab:289-290`) - fine. |
| 5 | Sizes, warn 900 / fail 1600 | Yes | Keep, fix silent skips. Returns silently if a file cannot be opened (line 265) and skips the whole tests loop if `io.popen` fails (line 293). |
| 6 | Coverage: every addon `.lua` is in the TOC | Yes, one-directional | Keep, fix. A TOC entry into `tools/` passes (coverage never looks there); duplicate TOC entries pass (`tocSet` overwrites, line 72). Add duplicate detection and a TOC-entry-exists check. |
| 7 | Version sync TOC vs `NS.Version` | Yes, silently passes if Constants.lua cannot be opened (lines 351-365, no `else`). | Fix the silent pass. |
| 8 | pkgmeta coverage | Yes, fragile parser | Keep, fix. A comment line inside `ignore:` silently ends the block (line 399); only `package-as:` is validated, `manual-changelog`/`license-output` never; ignore entries never checked for existence. |
| 9 | Seed lines: `/run` lines in the playtest skill, byte-identical to `tools/seedlines.lua`, executed in a sandbox with hard-coded expectations | Yes - and the most brittle | **Keep the execution, drop the duplication.** Counts (14 listings, 2 presence, 7 incoming, 20 outgoing) are hard-coded here and again in `tests/seed_test.lua`, and each seed expansion required editing both (history shows two such commits). Derive expectations from the `Core/Seed.lua` data itself. |
| 10 | Seed-build gate (switch only on prerelease) | Yes, weaker than `package.lua` (TOC version only, not the release label) | Keep, align with `package.lua` by checking both, or delete check 10 and rely on `package.lua`'s hard assert (which runs in the release workflow). Recommend delete check 10: one gate, one place. |
| 11 | Draw layers: literal `CreateTexture` second argument against a closed set | Only for single-line, literal, comma-free-first-arg calls | Keep as a cheap bandage, but stop pretending it is complete. Multi-line calls and variable layers pass. The harness `KIND_GATES` does not gate draw layers at all despite the comment at lines 559-560 implying it does. Add the closed set to the harness `CreateTexture` (R-12). |
| 12 | API surface: every `:Method(` in TOC files must exist in `tools/api-surface-forever.json` or be defined in-repo | Yes, over- and under-approximate | Keep. `X.Y = function()` wrappers (the 11 `Transport.*` re-exports) and table-constructor methods are not detected as defined; `.name = identifier` assignments are wrongly marked defined. The 52-line hand-rolled JSON parser is disproportionate to the 45-line generator but necessary in dependency-free Lua 5.1; keep it, add a flavor/generatedAt validation (currently trusted blindly, line 655). |
| 13 | `.width`/`.height` field ban | Misses end-of-line reads (`local x = frame.width`) and `["width"]` indexing | Keep, fix the pattern. Cheap. |
| 14 | Provenance ban (ticket ids, dates, partial release strings, full versions in comments) | Yes, with gaps | Keep. Unix-only `ls` (line 741) silently skips tests/tools on Windows; `tools/gen-api-surface.py` is never scanned; ticket/date patterns apply to string literals too, not just comments. |

**Missing checks** (decide, do not add all blindly): no
250-byte protocol check (the harness asserts it per send in
`T.clean`, which is better), no `## Interface:` sync against
`NS.InterfaceVersion` (both are 16001 today; add the sync
check, delete the unused constant per 1.2 - pick one), no
CHANGELOG-section presence for the TOC version (the release
workflow masks this instead of failing - R-19), no em-dash
scan (deliberately removed once; rule 11 has no enforcement -
a 3-line check is cheaper than the next scrub commit).

**No negative tests for `check.lua` itself.** This is the
single largest gap in the tooling. Every claim in the table
above is by code inspection; the only empirical evidence is a
green run. R-05: build `tests/check_fixtures/` with one
broken fixture per check (a file with a load-time API call, a
missing dependency, a `PUSHED` layer, a `.width` read, a
ticket id in a comment, a duplicate TOC entry, a version
mismatch) and a runner that executes `check.lua` against a
fixture root and asserts non-zero exit plus the expected
message. `package.lua` already proves this pattern works
(`tests/package_test.lua`). Until this exists, treat every
check as "believed, not proven".

### 3.2 `tools/package.lua` and the seed tools

`package.lua` (338 lines) is good: TOC-derived file list, a
hand-written stored-method zip writer (no external zip
dependency for writing), CRC-32, seed stripping, and a
double prerelease gate (TOC version *and* release label).
Three duplications to fix (R-10): TOC parsing appears three
times with divergent semantics (check keeps duplicates, last
version wins; package dedupes, first version wins; run.lua
keeps all); the seed-build detection and prerelease heuristic
appear in both check and package; seed expectations appear in
check, seed_test and the data. Extract `tools/toc.lua`
(`ParseToc(path) -> files, version`, deduped, first version
wins, duplicate detection) and use it from check and package
(run.lua can stay separate - it needs order only).

`Media/` is a hard-coded two-file list (`package.lua:292`)
decoupled from the paths in `Constants.lua:162,215`. Derive
the media list from the `NS.*Icon` constants or keep the
hard-coded list and add a check that every `Interface\\AddOns\\Muber\\`
path in Constants appears in package.lua. The zip verification
shells out to `unzip` (`package.lua:200,205`), which the
workflow never installs (it works only because
`ubuntu-latest` ships it) - install it explicitly (R-19).

Seed tools: `tools/seed.lua` writes `playtestSeed` plus
favorites/stats into SavedVariables; `Core/Seed.lua` consumes
the flag; `tools/seedlines.lua` renders the same data as
`/run` lines. Check 9 validates only the `/run` path,
`seed_test` only the `Apply` path, and **nothing validates
`tools/seed.lua`** - it hand-types NameKeys
(`aaaaaaaaaaaabbbbbbbbbbbb`) that production computes, and
its `9.99` magic constant duplicates `PriceMaxGold`. Add one
test that runs `tools/seed.lua`'s serializer and asserts the
keys match `Util.NameKey` and the price cap matches
`Constants.PriceMaxGold`, or refactor `seed.lua` to compute
keys with the same algorithm. `tools/seedlines.lua`'s own
`NameKey` (line 29-31) is a third copy with different trim
semantics - acceptable for a dev tool, but say so in a comment
or share the algorithm.

### 3.3 `gen-api-surface.py` and the snapshot

`tools/gen-api-surface.py` (45 lines) writes
`tools/api-surface-forever.json` (18,946 lines, 6,156
methods). It has exactly **one real consumer**:
`tools/check.lua:651-659`, which reads only `.methods`.
The harness does not consume it: `tests/harness_world.lua:278-285`
claims `KIND_GATES` is "generated from" the snapshot and
should be "regenerate[d] ... with tools/gen-api-surface.py",
but `KIND_GATES` is a hand-written static table and the
generator never emits Lua. That comment is false and will
mislead the next person who refreshes the snapshot expecting
the harness to follow. Fix the comment (R-11) and either add
a real generator for `KIND_GATES` or delete the claim.
The generator reads its input from a glob under
`~/.npm/_npx/*/node_modules/hated-wow-mcp/...` (lines 13-14)
- a local, unpinned, non-repo dependency - and writes to a
relative path, so it only works from the repo root. Document
the invocation in `tools/README` or accept it as a maintainer
manual step; do not let CI pretend it is reproducible. No
freshness check exists anywhere: the snapshot could be retail
or stale and every gate stays green (check 12 never validates
`flavor` or `generatedAt`).

### 3.4 Release workflow

`.github/workflows/release.yml` (94 lines) works but is
under-declared (R-19): actions are pinned by mutable major
tag (`actions/checkout@v7`, `upload-artifact@v7`) instead of
commit SHAs; `lua5.1` is installed without a version assert;
`unzip` is assumed (see 3.2); the version `sed` takes the
*first* `## Version:` match while check.lua takes the *last*
(a malformed TOC can pass one and fail the other); a missing
CHANGELOG section is masked by a title-only fallback
(workflow lines 77-79, `package.lua:331-336`) instead of
failing the release; `gh release create` has no existence
check and nothing verifies the uploaded asset afterwards.
Pin the actions, install `unzip`, fail on a missing changelog
section, and take the version with the same rule check.lua
uses. None of this touches the addon.

## 4. Cross-cutting: DRY, KISS, YAGNI scorecard

| Area | DRY | KISS | YAGNI | Notes |
|---|---|---|---|---|
| `Core/Util` | Good | Good | Good | Sanitizers are the right size; `Ruleset` is the only Forever-dead piece. |
| `Core/Protocol` | Good | Good | One test-only export | `Pack`/`Unpack` are tight. Delete `Encode`. |
| `Core/Net/*` | Fair | Fair | Good | Clock and lockdown probing duplicated; `Channel`/`Transport` seam unfinished. No dead traffic paths. |
| `Services` | Fair | Fair | Good | Setter pairs and sound guards duplicated; file too large. |
| `UI/*` | Fair | Good | One hidden rune layer | Tabs are well split. Settings popups triplicated. `modern*` geometry duplication is the bigger cost. |
| `Core/Theme`, `Appearance`, `Layout` | Fair | Good | Two dead accessors | Token indirection is justified. `Layout.Geometry` has one redundant reassign. |
| `tools/check.lua` | Poor | Poor | Bandages | 14 checks, 3 helpers re-implemented, no negative tests. |
| `tests/` | Poor | Fair | Some | Helper duplication and byte-identical blocks. The two-client network model is exemplary and should not be touched. |
| `docs` / skills | Good | Good | - | AGENTS.md is the single steering doc and is accurate except the two drifts in R-18. |

Overall the code is KISS in shape (small modules, one
responsibility per Net file, no frameworks) and the YAGNI
violations are local and cheap. The DRY failures are all in
the *process* layer (tests and tools), not the shipped
addon - which is why the addon still reads well while the
repo around it grows noisy.

## 5. Refactoring plan (phased, executable)

Order matters: dedup tests first so every later phase is
verified against a suite without false confidence, then
dead-code deletion (free), then helper extraction, then
splits, then gate hardening. Every phase ends with both
gates green and one Conventional Commits commit per logical
change. No phase changes a wire field, a `MuberDB` shape, a
pacing constant, or a lockdown deferral. If a phase discovers
a behaviour change, stop and file a ticket instead of folding
it in.

**Phase 0 - test truth (R-01).** Delete the 23 duplicate
registrations in `ui_find_test.lua` (keep the first
occurrence of each) and `appearance_test.lua` (3). Add
duplicate-name detection to `tests/run.lua`. Gates green,
test count drops 448 to 425 with zero behaviour change.

**Phase 1 - dead code (R-06, R-16, R-22).** One commit per
area: Theme accessors + palette tokens; Beacons
`StatusText`/`SendWhisperQuery`; Settings Toggle/Hide
wrappers; Constants dead fields and aliases; `MuberDB.earnings`;
write-only state; `Protocol.Encode` and its 3 test call
sites; `BuildFilterDropdown`; `Appearance.CurrentName`;
`Services.SendWhisper` local. Fix `Commands.lua` to use
`Transport.RestrictionFlag`. Delete the dead `os`-free
`Util.Ruleset`? No - keep it (R-21).

**Phase 2 - helper extraction (R-07, R-08, R-09, R-13, R-23).**
PortalServices setter helpers, sound guard, `EatsKeys`,
`Util.BootTime`, `Util.ChatMessagingLocked`, `Util.FormatGoldText`,
`Util.FactionCode` everywhere. Settings generic dropdown
builder. Shared `tests/helpers.lua` and migrate the 23
`openWindow` files. Name the Presence/ChannelFlag constants
per the R-13 decision, move Discovery/Beacons magic numbers
into `Constants.Network`. One helper per commit, full suite
after each.

**Phase 3 - splits (R-02, R-03, R-04).** In this order:
`ui_find_test.lua` by area (it is the only file near the
fail cap); `PortalServices` into `Bookings` + `Sounds`
behind the `NS.Services` facade (highest risk - one function
per commit, TOC order first, then move, then re-export);
`FindTab` into `FindRows` + `FindRequestPanel`. Merge the
`modern_*` and `rating_*` series into one file each during
the test split. `ui_portals_test.lua` (1115) splits the
same way.

**Phase 4 - gate hardening (R-05, R-10, R-11, R-12, R-19).**
Negative-test harness for `check.lua` with fixtures; shared
`tools/toc.lua`; seed expectations derived from
`Core/Seed.lua`; fix check report (print all 14), silent
skips, `laterDependencies` validation, `.width` pattern,
pkgmeta comment handling; validate snapshot flavor;
harness lockdown enforcement (reject `Show`/`SetPoint`/
`EnableMouse`/`RegisterForDrag` while the combat flag is
set, with an escape hatch for the documented `Hide`
exception), `SetParent` recording, `CreateFontString`
layer closed set, `CreateTexture` draw-layer closed set in
the harness. Pin workflow actions, install `unzip`, fail
on missing changelog section.

**Phase 5 - decisions (R-14, R-15, R-20, R-21).** Only after
Phases 0-4 are green: collapse or keep the `Transport`
facade; document the `NS.State` key inventory; show or
delete the rune layer; fix the Bootstrap `loaded` flag and
document the Forever/`GLOBAL` helper consequence. These are
judgement calls with no test forcing them, so they wait for
a maintainer decision rather than being made by default.

**Do not touch:** the wire format and `Protocol.Pack`
field caps; the pacing constants in `NS.Network` (only
*name* the un-named ones); the lockdown deferral patterns
(`Util.AfterCombat`, `UI:RequestRefresh`, `Transport`
gates); secret-value handling in `Util.Plain` and
`NotFound`; the two-client harness model; `tools/package.lua`'s
zip writer and seed-strip gate (fix only the duplications
around it).

## 6. What to keep (verified good)

- **The Module registry and TOC discipline.** `NS.Module`
  load-order enforcement at runtime plus check 2 statically
  is proportionate and catches real errors. Keep.
- **The Transport outbox.** Token-bucket pacing, priority
  queue with coalescing by key, terminal-vs-retry
  distinction, listen-only hard-fail window, and the
  instance-pause chokepoint in `Enqueue` are the strongest
  part of the codebase. Keep, including the `GetTime` vs
  epoch clock separation, which exists because of a real
  field bug.
- **Inbox dispatch and trust rules.** Sender from the event
  only (rule 12), same-faction checks per kind, channel vs
  whisper kind split, self-echo suppression. Keep.
- **Util sanitizers.** `Str`, `Num`, `SanitizeNote`,
  `SanitizeGoldText`, `ClampGold`/`FormatGold` are each the
  single writer for their concern. Keep.
- **The two-client harness model and `T.clean`.** Two
  clients in one world exchanging real addon messages,
  with error/violation/250-byte assertions on cleanup, is
  what makes 448 tests meaningful. Keep; strengthen per
  R-12.
- **Check 3+4 (load-time sandbox).** The most valuable
  static check; it catches the class of bug that only
  appears on first login. Keep and extend its FORBIDDEN
  list as new live APIs are adopted, not before.
- **Seed strip logic.** `package.lua` stripping
  `Core/Seed.lua` unless a dev switch file exists, plus the
  double prerelease gate, is exactly right. Keep.
- **The Theme/Appearance/Layout token split.** Colour in
  Theme, geometry in Layout, skin axis in Appearance, and
  the rule that themes never change geometry. Keep.
- **`Discovery` back-off design.** Escalating bounce
  cooldowns, freshness gates, silent-probe bound and the
  not-found suspect streak are complex but each mechanism
  answers a measured field failure. Keep; do not simplify
  without a failing test for the failure it prevents.
- **`docs/specs/ISSUES.md`, `VERIFICATION.md`, `KNOWLEDGE.md`
  process.** The tracker discipline (one row per issue,
  user-confirmed close, durable facts to KNOWLEDGE) is
  working. The only defect found is one tracker row
  overstating a split (R-18) - fix the row, not the process.

## Appendix A. Verified non-issues (do not "fix")

- `UI:RefreshStats`, `UI:RefreshSettings` etc. have no
  direct call sites: `UI:Refresh` dispatches by string name
  through `TAB_REFRESH`. Live.
- `VersionCheck.OnLogin` has no direct call site: it is
  passed as a function value to `Util.After` in `Muber.lua:100`.
  Live.
- `Channel.*` functions are called through the `Transport`
  re-exports and, in a few places, directly via `ChannelMod`.
  Both styles work; the mixture is R-14, not dead code.
- `Theme.Current` / `Appearance.Current` have no external
  callers: every accessor funnels through them. Live.
- `TabIcons.Network` is the Settings tab icon
  (`UI/SettingsTab.lua:56`). Live.
- `MinimapButton:Refresh()` is an intentional documented
  no-op hook called from `UI:Refresh`. Keep.
- `NS.Network.DriverTTL`/`WhisperDriverTTL` *look* like they
  should drive `ListingTTLFor`; they do not, because
  `ListingTTLFor` uses `NS.ListingTTL`/`NS.WhisperListingTTL`.
  The constants are dead (R-06), the TTL logic is correct.
- `Protocol.Unpack` accepting versions *less than* current
  looks lax; `Inbox.lua:109` then drops anything not exactly
  current. Defence in depth, keep both.
- `Discovery.RememberPeer` looks unused in production grep:
  it is reached via `Discovery.OnWhisperContact` from
  `Inbox.lua:124`. Live.
- `Beacons.SendBeacon`'s `whisperDue` is computed before the
  channel send precisely because the delivery callback
  refreshes `lastBeaconAt` synchronously (comment at
  `Beacons.lua:167-169`). The ordering is intentional.
- `Transport.SendChannel` joining when not joined is not a
  bypass of the auto-join gate: `CheckChannel` itself
  consults `AutoJoinEnabled` for automatic attempts, and
  `SendChannel` passes it through (`Transport.lua:397`).
- The `modernHeaderBar` assignment is the only write-only
  UI field found; `surfaceFill`, `shadowTex` and `runeTex`
  are pinned by tests and are not dead.
- `Util.Ruleset` returning nil on Forever is by design
  (`Util.lua:209-212` explains why `UnitFullName`'s second
  return is a surname, not a realm). The consequence for
  helper lists is R-21, not a bug in `Ruleset`.

## Appendix B. Size inventory (lines)

| File | Lines | Gate |
|---|---|---|
| `tests/ui_find_test.lua` | 1594 | fail at 1600 - split now (R-02) |
| `UI/FindTab.lua` | 1264 | warn - split (R-04) |
| `tests/ui_portals_test.lua` | 1115 | warn - split (R-02) |
| `Services/PortalServices.lua` | 1068 | warn - split (R-03) |
| `tests/harness_client.lua` | 792 | ok - leave; it is one fake client |
| `UI/PortalsTab.lua` | 813 | ok - leave |
| `tools/check.lua` | 829 | ok - but see section 3 |
| `Core/Net/Discovery.lua` | 712 | ok - leave; split risk exceeds benefit |

Production Lua: 9,894 lines in 30 TOC files. Tests: 13,644
lines in 73 files (66 tests + runner + 6 harness parts).
Tools: 1,468 lines of Lua plus the 18,946-line API snapshot
JSON (data, not code).

## Appendix C. How to re-verify a claim

- Dead exports: `grep -rn '<name>' --include='*.lua' Core UI Services tests tools Muber.lua`
  and confirm every hit is the definition or a test.
- Duplicate tests: split on `T.test("` and hash the bodies;
  448 registrations, 425 unique names at baseline.
- Constants: `grep -rn 'ConstantsMod\.<name>\|NS\.<name>'` -
  the `Constants` alias at the end of `Constants.lua` must be
  excluded when counting real uses.
- Check coverage: run `lua5.1 tools/check.lua` and count the
  `ok` lines (10) against the 14 checks listed in its header.
- Growth: `git ls-tree -r --long HEAD~150` vs `HEAD`, summed
  per top-level directory, Lua only.

Findings are numbered R-01 to R-23. Promote a finding to a
tracker ticket only when work on it starts; do not file
23 tickets for one audit. The audit itself is the record
until then.

