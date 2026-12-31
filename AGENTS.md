# MuberX Agent Guide

This file is the single steering document for all coding agents working in this
repository (Qwen4/OpenCode, or anything else). There is intentionally one file,
not per-agent duplicates: read it fully before changing code.

## Product behavior

- MUBERX is a Mage portal/teleport services addon for WoW Forever (Interface
  16001; Classic content on the modern Midnight-engine client), published
  under GPL-3.0-only.
- MUBERX is an independent addon. It must not read, write, depend on, or
  coordinate with Wuber at runtime. The MUBERX wire prefix, hidden channel
  (`MuberXMesh`), and saved variables (`MuberXDB`) are deliberately distinct from
  Wuber's (`WUBER`, `WuberNet`, `WuberDB`).
- MUBERX whispers gossip, offers, and booking traffic through the player's own
  client; it never automates the player.
- The addon must remain playable under combat lockdown. While locked, it must
  not create, show, raise, move, resize, anchor, or otherwise modify
  frames, and must never call `SetOwner`, `SetParent`, `SetPoint`,
  `EnableMouse`, or `RegisterForDrag`. The one exception is hiding the
  addon's own plain (non-secure) window frame to close it: `Hide` is not
  a protected call. Opening the window defers to `PLAYER_REGEN_ENABLED`
  with a chat line instead.

## Repository map

| Path | Role |
| --- | --- |
| `MuberX.toc` | Interface, saved variables, and load order. The TOC is the single load-order source of truth; tests and tools read it. |
| `Core/Module.lua` | Tiny dependency registry (`NS.Module` / `NS.Mod`). |
| `Core/Constants.lua` | Constants: network pacing/cooldown budgets, listing TTLs, heartbeats, portals, DB defaults. |
| `Core/Util.lua` | Shared sanitizers and helpers. |
| `Core/Database.lua` | `MuberXDB` defaults and shape sanitization. |
| `Core/Seed.lua` | Playtest seed data and the `/muberx seed` applicator; seed builds only. Fully self-contained (own login frame and slash wrapper), so production files carry no seed references. `tools/package.lua` strips it and its TOC line unless the dev-only `tools/seed-build` switch file exists, and hard-fails a seed build for a non-prerelease version. |
| `Core/Protocol.lua` | MUBERX codec; every addon message stays within 250 bytes. |
| `Core/Mesh/Transport.lua` | Outbox pacing, channel checks, whisper traffic; channel slot swaps and chat/whisper sends gate on lockdown, and `HideChannel` defers via `Util.AfterCombat`. |
| `Core/Mesh/Channel.lua` | Channel join/leave and channel slot swaps; the slot swap gates on `Util.CanMutateUI()` and the boot-time clock via `Util.BootTime`. Every automatic join gates on `AutoJoinEnabled`; only an explicit user `Reconnect` is ungated. |
| `Core/Mesh/Presence.lua` | Hello/goodbye, heartbeats, offline tracking. |
| `Core/Mesh/Discovery.lua` | Production discovery pipeline (drivers, riders, queries). |
| `Core/Mesh/NotFound.lua` | Not-found correlation, chat-filter suppression and system-line diagnostics. |
| `Core/Mesh/Bootstrap.lua` | First-load bootstrap and channel join. |
| `Services/PortalServices.lua` | Learned spells, offers, listings, bookings. |
| `Core/Mesh/Beacons.lua` | Periodic beacon traffic. |
| `Core/Mesh/Inbox.lua` | Incoming MUBERX packet routing. |
| `Core/Mesh/Diagnostics.lua` | Debug dumps and counters. |
| `UI/MainFrame.lua` | The window shell and tab strip; each tab lives in its own `UI/*Tab.lua` file; network events call `UI:RequestRefresh()` (coalesced, defers the tab pass in combat) while direct `UI:Refresh()` callers stay synchronous outside combat. |
| `UI/MinimapButton.lua` | The minimap button: toggles the main window, drags with a per-character saved position; always draws its own button, no LibDBIcon dependency. |
| `Core/Commands.lua` | Slash commands. |
| `MuberX.lua` | Lifecycle and event wiring; handlers protected at the boundary. |
| `tests/harness.lua` | Fake WoW environment (Lua 5.1 only, no WoW client); assembled from the `tests/harness_*.lua` part files. |
| `tests/run.lua` | Test runner. |
| `tools/check.lua` | Static checks: parse, TOC vs modules, load-time API access, global writes, sizes, coverage, version sync, pkgmeta. |
| `tools/package.lua` | Builds the runtime release zip from the TOC file list; used by the release workflow. |
| `.pkgmeta` | CurseForge automatic-packaging config. `tools/check.lua` fails when a new top-level path is neither runtime content nor listed under `ignore:`. |
| `.github/workflows/release.yml` | Tag-triggered release: gates, package, publish the GitHub release that the CurseForge webhook imports. |
| `docs/specs/` | Issue workflow docs: README (overview), `ISSUES.md` (live tracker), `MUB-*` analysis specs, `KNOWLEDGE.md` grounded facts (dev-only). |
| `docs/archive/` | Retired: no history files. Closed proof sections and decision-log entries are deleted on close; git history retains them and `docs/specs/KNOWLEDGE.md` holds the durable facts. Do not recreate it. |
| `docs/VERIFICATION.md` | The maintainer's in-game verification checklist for network and UI changes. |
| `.agents/skills/muberx-addon-workflow/` | Agent workflow skill and copied external references (see its `references/README.md` for attribution). |
| `.agents/skills/muberx-release/` | Release cockpit skill: version bump, gates, tagging, push, and `gh` verification around the release workflow. |
| `.agents/skills/muberx-issues/` | Issue intake and tracking: MUB ticket ids, the `ISSUES.md` tracker, analysis specs, and the user-confirmed resolution gate. |
| `.agents/skills/muberx-playtest/` | Playtest cockpit: the "what can I verify now" writeup from the tracker and the verification checklist, the standing client constraints, taking results back, and obsolete-row pruning. |
| `.agents/skills/implement-unattended/` | Unattended sessions: the user's standing authorization to decide instead of ask, the decision log at `docs/DECISIONS.md`, and the close-with-release contract. |

## Local WoW Forever install (reference)

A WoW Forever client is installed on this machine at
`/mnt/c/Program Files (x86)/World of Warcraft/_forever_` (the WSL mount of a
Windows install; the game root is `/mnt/c/Program Files (x86)/World of
Warcraft`). Its `Interface/AddOns` folder holds the maintainer's installed
addons - ForeverDungeonJournal, MinimapButtonButton, Posty_Forever, Questie,
Auctionator, Baganator, Prat-3.0, GatherLite, and others. They are valid
reference material for feature implementations: read how a shipped addon
builds a minimap button, a tooltip, or a settings row instead of guessing
(ForeverDungeonJournal's composition is the precedent). They are
read-only references: never modify them, never depend on
them at runtime (the MuberX independence rule applies as it does to Wuber),
and never copy their code into MuberX.

The `wow` MCP server does not auto-detect this install: its default probes
are plain Windows roots. Its local-file tools (model/creature/texture/map
export, item/creature/map search) need
`WOW_INSTALL_PATH=/mnt/c/Program Files (x86)/World of Warcraft` - the root
that contains `_forever_`, not the `_forever_` folder itself. The API and
Blizzard UI-source tools work without it. That root also exposes the
maintainer's other clients (`_retail_`, `_classic_era_`, `_classic_`), and
the local-file tools default to the first install found - retail - so pass
`flavor="forever"` explicitly when exporting or searching Forever content.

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
   frameworks, no network access, and no runtime dependency on another addon
   (including Wuber). Blizzard's own UI is the client, not a dependency:
   using Blizzard UI components and templates that the client ships
   (`BasicFrameTemplateWithInset`, `UIPanelButtonTemplate`,
   `UICheckButtonTemplate`, `InputBoxTemplate`,
   `UIPanelScrollFrameTemplate`, `BackdropTemplate`, `GameTooltip`,
   `ChatFrameUtil`, Blizzard textures and atlases) is always allowed and
   preferred over rebuilding the same control by hand. When a Blizzard
   component exists for a job, use it; hand-roll only what Blizzard does
   not offer (tab buttons, selection borders, row hovers) or what its
   shipped form cannot do for the job. The classic `UIDropDownMenu`
   API does exist on WoW Forever (Blizzard_SharedXML loads its Mainline
   file), but its template is CharacterCreate glue art over three
   shared single-column lists; the MuberX dropdowns instead use
   Blizzard's native `WowStyle1DropdownTemplate` with a `MenuUtil`
   radio menu (`UI/Widgets.lua` `Widgets.CreateDropdown`), and every
   optional API is guarded with a type check per rule 5. Verify
   templates and textures against the `wow` MCP Forever indexes
   (template search, UI source, file search) before claiming one
   exists or is gone; the API index misses shipped-UI globals.)
4. Never call live WoW API during file load. Put live reads inside functions
   or guarded initialization. `tools/check.lua` fails on load-time access to
   known WoW globals (see its `FORBIDDEN` list).
5. Guard every optional modern API with a type check. Never assume an API
   exists.
6. Do not assume UI mutations are combat-gated: `UI:Refresh()` defers its
   tab pass in combat and network events go through the coalescing
   `UI:RequestRefresh()`, but individual tab code is not gated. The
   lockdown deferrals are `Util.AfterCombat` (`Core/Util.lua`, flushed on
   `PLAYER_REGEN_ENABLED`), `Core/Mesh/Transport.lua` (channel slot swaps
   behind `InCombatLockdown()`, chat/whisper sends behind
   `C_ChatInfo.InChatMessagingLockdown()`, `HideChannel` via the
   after-combat queue), and `Util.CanMutateUI()` gates at the few
   `SetEnabled`/`Show` sites; follow those patterns for any new
   lockdown-sensitive call. Measured client behavior
   and diagnostics (taintLog, `ADDON_ACTION_BLOCKED`): see
   `.agents/skills/muberx-addon-workflow/references/taint-and-combat.md`.
7. If aura data is ever needed, prefer modern `C_UnitAuras` / `AuraUtil`
   helpers over legacy `UnitAura` index polling, and confirm each function
   exists on the supported client before use (guard with a type check, as in
   rule 5). Measured secret-value behavior on the live client: see
   `.agents/skills/muberx-addon-workflow/references/secret-values.md`.
8. Keep MUBERX independent from Wuber. Do not import Wuber code or identifiers,
   and do not add runtime references to Wuber.
9. Keep addon messages within 250 bytes; the codec in `Core/Protocol.lua`
   enforces this.
10. Respect the network pacing/cooldown constants in `Core/Constants.lua`
    (`NS.Network`). Do not add timers or traffic that ignore them.
11. Never write em dashes (U+2014) in any MuberX text: code, comments,
    docs, specs, changelogs, skills, or agent instructions. Use a
    regular dash (hyphen) or rephrase. There is no automated scan for
    this; every agent enforces the rule by writing correct text.
12. Trust only the sender of an event, never a name embedded in a payload.
13. Wire-format changes must stay compatible with the previous version for
    one release cycle when possible; say so explicitly when they are not.
14. Avoid getting stuck in a context-compaction loop before anything is
    written. On a large task (big change set, large files) reading and
    reasoning can consume the context window before anything is written,
    and compaction then discards that work. Break the task into small
    sub-tasks and record the sub-task plan, intermediate steps, and final
    decisions/findings/conclusions in one "current-work" markdown file as
    you go, so later work never has to re-read and re-reason over the whole
    code base. Write that file from scratch at the start of each task: one
    file per task, always fresh, never appended across tasks, and never
    committed (scratch only). Delete it once the task is done, and delete
    any stale WORKING scratch files you find. Naming convention:
    `docs/specs/WORKING-<date>-<slug>.md`. Record in that file which
    skills you loaded, so a post-compaction resume does not reload them.
15. Read code in slices, not whole files. Never full-read a source file
    over roughly 400 lines: grep for the symbol or anchor first, then
    read only the reported region with offset/limit. Never re-read a file
    you already read this task; if you need something from it again,
    grep it instead of reading it back.
16. Access docs grep-first. Never full-read a doc over roughly 6 KB (the
    specs, the trackers, the changelog): grep it by ticket id or heading
    and read the reported section.
17. Never read AGENTS.md itself. Its full text is injected into every
    session; re-reading it, especially after a compaction, adds nothing
    but cost.
18. Feedback iterations on an existing MUB ticket update that ticket's
    tracker row and analysis spec; never file a new ticket for a
    follow-up on an existing one. A new id is only for a distinct problem
    or feature no live ticket covers (see the `muberx-issues` skill, §0).
19. The harness must reject what the client rejects. A permissive fake
    turns a client-only crash into a green test suite (the Modern
    `CreateTexture` "PUSHED" layer and `Button:SetTextColor` crashes
    both passed offline). Gate kind-specific methods by frame kind in
    `tests/harness_world.lua` (the `SetVertexColor` precedent),
    validate closed-set arguments such as draw layers, and add a
    `tools/check.lua` scan for the same class when a pattern is
    decidable by text. Every in-game API crash becomes a
    harness-strictness test plus, where decidable, a static check,
    not just a fix.
20. No dates, no ticket ids, no release references outside tracking
    docs, and no decision history in comments. The current code is the
    single source of truth: never write a calendar date (`YYYY-MM-DD`),
    a ticket id (`MUB-<number>`), or a partial release string
    (`beta.N`, `alpha.N`, `rc.N`, or a bare numbered channel form) in
    code, tests, tools, skills, workflow files, or any doc other than
    the temporary tracking docs (`docs/specs/ISSUES.md`,
    `docs/specs/MUB-*.md` analysis specs, `docs/VERIFICATION.md`).
    Tracking docs may keep ticket ids and full version strings
    (`<base>-<channel>.<number>`) only; partial strings stay banned
    there too. The two live version values (`## Version:` in
    `MuberX.toc` and `NS.Version` in `Core/Constants.lua`) and test
    fixtures that exercise version parsing are data, not references,
    and stay. Comments state only a constraint or rationale the code
    cannot show (lockdown, wire, client quirk): never narrate a
    revised decision, a playtest outcome, or a "changed from X"
    history, and never restate what the code already shows through
    its signature, name, or obvious structure. A file header block
    may describe the module; nothing else in a comment may carry
    provenance. `tools/check.lua` scans code, tests and tools for
    the decidable patterns (ticket ids, dates, partial release
    strings, numbered `beta`/`alpha`/`rc` file names); the
    decision-history ban is enforced by review.
21. Seeded names are Forever display names, generated, not placeholders.
    Every name in `Core/Seed.lua` and the favorites in `tools/seed.lua`
    is `First Last` in Title Case (first letter capital, the rest
    lower), letters only, with no digits, hyphens or ALL-CAPS parts:
    each part is at most 12 letters and the whole name at most 25
    (12 + 1 space + 12). Never use repeated-letter stand-ins
    (`AAAAAAAA BBBBBBBB`) or role labels with numbers (`Seed Mage 1`).
    Generate each name to sound like a real Horde character name while
    being very unlikely to exist, so a seeded name never collides with
    a real player; keep at least one 25-char name (12 + 1 + 12) in the
    seed so the maximum is exercised. `tools/check.lua` enforces the
    decidable shape and `tests/seed_test.lua` pins it from the seed
    data; the `muberx-playtest` skill carries the same rules.

## Module rules

- Every file after `Core/Module.lua` declares its module via
  `NS.Module("Path.From.Toc", { "dependencies" })` with load-time dependencies
  that match the TOC order. `Core/Module.lua` itself never declares a module.
- Files receive `ADDON_NAME, NS` via `...` and fall back to `_G.MuberX`.
- Add new files to `MuberX.toc` after their dependencies; do not maintain a
  second load-order list.
- Keep files under the size gate: `tools/check.lua` warns at 900 lines and
  fails at 1600, for TOC files and `tests/*.lua` alike. The response to a
  warning is to split the file by area (a UI tab, a test area), never to
  raise the cap.
- Namespace everything through the module table. Do not create new globals;
  `tools/check.lua` fails the build on new global writes.
- Keep saved variables under `MuberXDB` (SavedVariablesPerCharacter). Use
  `Core/Database.lua` defaults for new fields.
- Comments carry the "why" (functional constraints, design rationale,
  measured client behavior), not the "when/which-ticket/which-version."
  Hard rule 20 bans dates, ticket ids and release references in
  comments and bans decision-history narration; keep comments to
  what the code cannot show, so file reads stay lean.

## UI layout rules

- Every table header divider leaves a 6px gap before the first data row, on
  every tab.
- Icon-plus-text rows center the icon and the text on one vertical line: the
  Offer Rides food/water, default price and driver note pattern. Every
  element of a data row shares that one vertical center: in Offer Rides
  the city label, the "(unlearned)" marker, the Offer checkbox and the
  price box all sit centered on the row icon, never hand-offset with a
  TOPLEFT y that drifts above the icon.
- A checkbox or radio label anchors `LEFT` to the control's `RIGHT` edge
  and nothing else: never add a second `TOP`/`TOPLEFT` anchor to it. A
  second vertical anchor overrides the `LEFT` anchor's midpoint
  centering and leaves the label sitting above or below its checkbox.
- Control-plus-label vertical centering is always midpoint anchoring,
  never a hand-computed font offset: every label paired with a
  checkbox, button, icon or dropdown anchors `LEFT` to the control
  (its `RIGHT` edge when the label sits right of the control, its `LEFT`
  edge with a negative x offset when the label sits left of it) with a
  y offset of 0, so the label's midpoint rides the control's midpoint
  whatever the font metrics are. A `TOP`/`TOPLEFT` anchor with a guessed
  pixel offset drifts with font height and is how this bug keeps
  recurring; do not use one for control labels.
- Gold and price amounts render in the shared header gold (`NS.GoldColor`,
  `Core/Constants.lua`) everywhere; never inline the gold triple.
- Selectable data rows (a click selects or toggles something) carry the
  Find-tab hover highlight, the driver-row pattern; plain display rows do not.
- New UI controls never overlap a neighbour or get cut off: place them
  by origin token or sibling chain (never a raw literal), state their
  container and worst-case size in a comment, and add or extend a
  bounds assertion in `tests/ui_bounds_test.lua` proving they stay
  inside their container and disjoint from the row's other controls.
  Decorative children (row hover fills, selection borders, divider
  strips) and scroll children are the only allowed exceptions, and
  they must be named as such. Text fit is proven arithmetically from
  pitch constants, never from a resolved label width.

## Tooltip copy

- Single-clause tooltips (an imperative, a label, or a state) take no
  trailing period. Multi-sentence tooltips and single-sentence
  explanations of a consequence or scope keep theirs: the period is
  what gives screen readers sentence boundaries.
- A tooltip must not restate the control's own label or button text;
  it earns its place by naming a consequence, a scope, or a state the
  label does not show. The `CreateButton` factory sets no fallback
  tooltip for this reason.
- An icon-only control's tooltip is its accessible name: never remove
  one, and keep it to the bare noun or action (portal name, "Food",
  the close action). The minimap state line follows the same rule.

## Testing rules

- Tests run under plain Lua 5.1 against `tests/harness.lua`, which fakes the
  WoW environment.
- Tests must not require a running game, network, or live Blizzard APIs.
- Every new bug fix gets a regression test that fails before the fix.
- Every new behavior gets a test. Prefer testing through the module boundary
  (`NS.Protocol`, `NS.Transport`, etc.) rather than reaching into internals.
- Use the helper-table interface from `tests/harness.lua`:
  `T.test`, `T.eq`, `T.ok`, `T.newWorld()`, `world:addClient(name, opts)`,
  `T.settle(world)`, `T.clean(world)`, `world:visibleTexts()`.
- Shared test fixtures (spell tables, window-opening sequences) live
  in `tests/helpers.lua`; do not copy them into test files.
  `tests/run.lua` rejects duplicate test names.
- Do not add test-only branches to production code.
- Gate methodology prior art (offline checks, negative tests, stub harness):
  see `.agents/skills/muberx-addon-workflow/references/testing-gates.md`.

## Diagnostics upkeep and housekeeping

- `/muberx debug` (`Commands.Debug`, with `Core/Mesh/Diagnostics.lua` reports)
  is the single diagnostic report, shared by the Settings Diagnostics Debug
  button. Its first line always carries the installed version and protocol
  version: a bug report without them cannot be matched to a build.
- Trigger test (upkeep): a debug surface is required only when the
  feature adds at least one of: a new wire kind or field; new `NS.State`
  or `MuberXDB` state; a background timer, retry, back-off, pause or
  throttle; new channel or whisper traffic; or a failure, threshold,
  queue or eviction the UI does not already surface. Presentational work
  (layout, copy, color, sorting or filtering data already visible, input
  with immediate visible feedback) needs no debug line and no record of
  the decision: no line is the default.
- When a trigger applies, decide the surface at spec or tracker-row
  time and land it with the feature, via a pure-read
  `StatusText`/`DebugText`/`Report*` function on its own module, with a
  test pinning the printed line. Never store secret values in the report;
  report verdicts and counts instead. Do not add placeholder lines or
  counters ahead of the feature that feeds them, and revisit the decision
  in the same change if the design changes.
- Housekeeping (removing or changing functionality): audit the report in
  the same change. Delete lines, counters and ring buffers that only the
  removed behaviour fed, update lines whose meaning changed, and remove
  orphaned `NS.State` counters and `Core/Database.lua` defaults. No line
  may print the same fact twice, and no counter may survive its feature.
  Update every place that enumerates the report's contents (the Settings
  Debug tooltip, `docs/VERIFICATION.md` expectations) in the same change.
- Both directions are one commit with both gates. `tools/check.lua` fails
  when `Commands.Debug` stops printing the version line.

## Process tiers

Work falls into two tiers; no tier skips the release, both gates, or a
`CHANGELOG.md` line when behavior changes.

- **Tier 1 (layout, copy, color, geometry):** behavior tests or none,
  both gates (`tools/check.lua`, `tests/run.lua`), a changelog line, and
  one playtest line. Tier 1 rows batch into the next release instead of
  each taking a release of its own. Tier 1 needs a debug surface only
  when a trigger in the Diagnostics section applies.
- **Tier 2 (wire, saved variables, network, behavior):** the full
  process: failing test first for bug fixes, a test for every new
  behavior, both gates after each row, one Conventional Commits commit
  per row, and in-game proof where the harness cannot decide. When a
  debug trigger applies, the `/muberx debug` surface is decided before the
  first commit and lands with the feature.

Verification is batched by proof shape, not by ticket: single-client UI
checks, two-client flows, and negative tests each get one pass per
release, so a release playtest covers many tickets at once.

## Commands

```bash
lua5.1 tools/check.lua              # static checks
lua5.1 tests/run.lua                # all tests
lua5.1 tests/run.lua "<filter>"     # tests whose file name contains the filter
lua5.1 tools/package.lua [label]    # build dist/MuberX-<label>.zip; label defaults to the TOC version
```

Both gates must pass before a change is considered done. `tests/run.lua` derives
its file list from `MuberX.toc`, so a file missing from the TOC is never tested.

## Release process

Releases are tag-triggered; follow the `muberx-release` agent skill for every
step. Two invariants always hold: never bump a version without its
`CHANGELOG.md` section, and never re-cut a published tag (a new prerelease
for the same base version takes the next suffix number).

## Git rules

- Write commit messages in the Conventional Commits format,
  `<type>: <description>`, using a standard type (`feat`, `fix`, `docs`,
  `refactor`, `test`, `chore`, `perf`, `build`, `ci`, `style`, `revert`);
  mark a breaking change with `!` after the type or a `BREAKING CHANGE:`
  footer. Apply to new commits; do not rewrite existing history to
  retrofit it.
- One logical change per commit; do not commit unrelated churn.
- Update `CHANGELOG.md` under a version heading when behavior changes.
  Entries are one line per bullet (no wrapping): player-facing change,
  wire/schema impact. Release notes are extracted verbatim and published
  as-is, so a wrapped entry renders as broken lines on the release page
  (`tools/check.lua` enforces this). Implementation detail belongs in the
  commit and the specs.
- Do not commit generated artifacts or anything under a local scratch
  directory.
- Git transport is SSH: `origin` is `git@github.com:Nookyx/muberx.git`. If
  the ssh-agent holds no key (`ssh-add -l` lists nothing), ask the user to
  load it via their `sshkey` alias before pushing; the `muberx-release`
  skill §3 carries the full push procedure.