# MUB-158: Rebrand Muber to MuberX

Status: analysis only. Do not implement until the user confirms the
decisions in section 6 and gives a go. This spec is the whole plan;
implementation must not need to re-analyse the project.

Decision rule for this ticket: no rename is decided by the agent.
Every mapping in section 3 and every recommendation in section 6 is
a proposal with options and ratings, offered for the user to choose
from or replace with their own. The agent must consult the user on
each rename before implementation, and must not treat a
recommendation as a decision.

## 1. Problem

The brand `Muber` is taken. A different World of Warcraft Mage portal
addon under the same name was released two weeks before this project
was published, and it uses the same namespace surface: `Muber` as the
brand, `MuberNet` as the hidden channel, `MUBER` as the addon-message
prefix, `/muber` chat commands, and the same class of feature
(portal drivers, food and water). The collision is not cosmetic:

- Three CurseForge projects already exist under the `Muber`
  name. Web search confirmed `curseforge.com/wow/addons/muber`
  ("Muber - Mage Portals"), `curseforge.com/wow/addons/
  muber-portal-taxi-for-mages` ("MUBER Forever - Portals
  Marketplace & Mage Dashboard", also a WoW Forever portal
  marketplace), and `curseforge.com/wow/addons/muber-mage-uber`
  (this project). Players searching `Muber` land on all three,
  and the wrong one installs a different network. The shared
  `Muber`/`MuberNet`/`MUBER`/`/muber` namespace is the user's
  report for the first project; the third project's prefix,
  channel and slash namespace have not been verified.
- Even before the other addons, the shared namespace means a
  player with more than one installed runs addons claiming the
  same channel, prefix and slash command. The client resolves
  that by last-loaded wins for the prefix and slash handler,
  so discovery and bookings split unpredictably.
- The name is the pun that justifies the project: `Wuber` is the
  Warlock summon-service pun, `Muber` is the Mage equivalent. The
  rebrand has to keep that pun recognisable while becoming
  unambiguously ours.

Note on evidence: the `Dec 2nd` release date and the shared
`Muber`/`MuberNet`/`MUBER`/`/muber` namespace are the user's report.
The three CurseForge projects listed above were confirmed by web
search. The GitHub availability check for `Nookyx/muberx` returned
404, so the repo name is free. A logged-in CurseForge check for
the candidate slugs `muberx` and `muberx-mage-uber` is still
required: unauthenticated HTTP returned 403, and no project under
either slug appeared in web search, which is suggestive, not proof.
The project name and slug being editable on CurseForge is the
user's report from the project settings. No legal advice is given
anywhere in this spec.

Grounded current state at filing time:

- HEAD is `0.23.0-beta.7` (TOC and `Core/Constants.lua:9`), remote
  `git@github.com:Nookyx/muber.git`, branch `main`.
- Wire identity lives in one place: `Core/Constants.lua:11-12`
  (`NS.AddonMessagePrefix = "MUBER"`, `NS.NetworkChannel =
  "MuberNet"`). `Core/Net/Transport.lua:14` caches the channel at
  load; `Transport.RegisterPrefix`, `Transport.SendAddonMessage`,
  `Core/Net/Inbox.lua:104` and `Core/Net/Diagnostics.lua:22` all
  read the prefix from Constants. Changing two constants rebrands
  the whole wire.
- Protocol layout gate: `NS.ProtocolVersion = "3"`
  (`Core/Constants.lua:10`). `Core/Protocol.lua:49` drops a packet
  only when its version field is greater than the local version.
  A newer client therefore still accepts old packets, and an old
  client rejects new ones. The version gate alone does not isolate
  old from new; the prefix and channel do, because a client only
  receives `CHAT_MSG_ADDON` traffic for prefixes it registered and
  only joins the channel it is told to join.
- Persistence: `Muber.toc` declares
  `SavedVariablesPerCharacter: MuberDB`. 22 of the 35 runtime Lua
  files reference the bare global `MuberDB` (369 occurrences in
  runtime code alone; the other 13, including `Core/Constants`,
  `Core/Protocol` and `UI/MainFrame`, never touch it).
  `Database.Initialize` in `Core/Database.lua` merges over
  whatever the client loaded into that global.
- Slash: `Core/Commands.lua:167-169` registers
  `SLASH_MUBER1 = "/muber"`, `SLASH_MUBER2 = "/mu"`,
  `SlashCmdList.MUBER`. `Core/Seed.lua:236-238` wraps
  `SlashCmdList.MUBER` for `/muber seed` in seed builds.
- Scale of the rename, counted at filing before this spec
  itself existed (the tree now counts higher, by exactly this
  spec and its tracker row): 169 files and 3,346
  case-insensitive occurrences of `muber` outside `.git` and
  `dist`. Runtime Lua is 35 files and 811 occurrences; tests
  are 104 files and 1,838 occurrences. `MuberEats`/`muberEats`
  appears 115 times in runtime code and is the largest
  sub-identifier cluster after `MuberDB`. Every runtime file
  opens with `NS = NS or _G.Muber or {}` and `_G.Muber = NS`.
  `CHANGELOG.md` alone carries 80 matching lines (114
  occurrences) in historical release notes and must not be
  rewritten (section 5.6).

## 2. Name evaluation: MuberX

### 2.1 What MuberX buys

- Keeps the pun intact. `Muber` + `X` still reads as the Mage
  answer to `Wuber`, and the `X` differentiates the listing in a
  CurseForge search, an AddOns list, and a chat log.
- It is short: six characters, one syllable plus the `X`, easy to
  say ("Muber-ex"), easy to type, and fits the 250-byte packet
  budget and short channel names. `MUBERX` is 6 characters and
  `MuberXMesh` is 10; the Forever API index documents no
  length cap for `RegisterAddonMessagePrefix` beyond
  non-empty, and the already-shipped 5-character `MUBER`
  shows the shape that works. Length beyond that is an
  in-game proof item (section 6.4), not an assumption.
- The `X` suffix follows the Uber family convention the project
  already trades on: UberX was Uber's standard tier. Readers of
  the pun get the joke faster than with an unrelated new word.
- No `MuberX` addon, GitHub repo under `Nookyx`, or obvious
  trademarked game product surfaced in search at filing time.

### 2.2 What MuberX costs

- It is a suffix, not a new word. A search for `Muber` still
  returns all three addons, and a user who remembers only
  `Muber` will still be misled. The rebrand fixes the namespace collision
  (prefix, channel, slash, saved variables), which is the
  functional problem, but only partially fixes discoverability.
  The CurseForge title, description and README have to carry
  "not the other Muber" wording for a while (section 5.7).
- `UBERX` is a registered Uber Technologies mark for computer
  software coordinating transportation services (registration
  4837495, filed 2014, found via Justia/Trademarkia). `MUBERX`
  is a different word and this addon is a game mod, not
  transportation dispatch software, so the risk is low, but it
  is not zero and the `X` is exactly the element that evokes
  `UberX`. This is a judgement call, not legal clearance.
- `X` adds a keystroke to the primary command (`/muberx`) and a
  character to every mention. Trivial, but it is a real cost for
  a command typed in chat.
- It is the most obvious name the other addon owner might also
  pick next. If they rebrand to `MuberX` too, the collision
  returns one step later. Nothing stops that except first
  registration on CurseForge and GitHub, which is why the
  external steps in section 7 should happen promptly, before
  the first rebranded release, not after.

### 2.3 Alternatives considered

| Candidate | Pun kept | Distinct from other Muber | Distinct from Wuber | Searchability | Verdict |
| --- | --- | --- | --- | --- | --- |
| `MuberX` (user proposal) | Yes, fully | Moderate: suffix only | Yes | Good: one search term away | Recommended, pending the CurseForge slug check |
| `MageUber` | Yes, explicit | High: different head word | Yes | Poor: generic, likely taken in spirit by many portal addons | Reject: loses the Muber sound and invites its own collisions |
| `PortalX` / `PortaX` | No | High | Yes | Good, but generic | Reject: drops the Wuber/Muber family joke that is the project's identity |
| `Mubz` / `Mub` | Partial | High | Yes | Poor: reads as a typo of Muber | Reject: unsearchable and confusing in chat |
| `Muber2` / `MuberOne` | Yes | Low: reads as a version, not a brand | Yes | Poor: implies a sequel to the other addon | Reject: number suffixes age badly and look derivative |
| `MubX` | Partial | Moderate | Yes | Moderate | Reject: shorter but the `Muber` sound is what carries the pun |

Rating against the user's stated goals (keep the pun, escape the
taken namespace, stay shippable in beta): `MuberX` scores 8/10.
Its main weakness is discoverability, which is a documentation
problem, not a namespace problem, and section 5.7 addresses it
directly. The decision is recorded as D1 in section 6: confirm
`MuberX`, or pick from the table above, before any rename lands.
If the CurseForge slug check fails, `MuberX` is still usable as
the in-game brand with a different CurseForge slug, but that
split should be a conscious decision, not a surprise.

## 3. Canonical identifier mapping (to confirm)

One mapping, applied everywhere, no per-file improvisation. The
right-hand column is the target; anything not listed keeps its
current spelling.

| Surface | Current | Target | Where it lives |
| --- | --- | --- | --- |
| Display brand | `Muber` | `MuberX` | TOC `## Title:`, UI title, tooltips, chat prints, docs |
| Tagline | `Muber - Mage Uber` | `MuberX - Mage Uber` | `Muber.toc`, `UI/MainFrame.lua:532`, `UI/MinimapButton.lua:34`, README, DESCRIPTION |
| AddOns category | `Mage Services` | `Portal & Travel Services` | `Muber.toc` `## Category:` only (decision D12) |
| Addon folder | `Muber/` | `MuberX/` | Installed client, zip root, `tools/package.lua` entry names |
| TOC file | `Muber.toc` | `MuberX.toc` | Repo root, `tools/package.lua:52,261`, `tools/check.lua:72`, `tests/run.lua:51`, workflow |
| Main Lua file | `Muber.lua` | `MuberX.lua` | TOC last line, `tools/check.lua` exempt-modules, package entry |
| Network folder | `Core/Net/` | `Core/Mesh/` | `git mv` of all 10 files; TOC entries, module paths, `NS.Net` namespace (decision D11, section 4.8) |
| Lua global namespace | `_G.Muber` | `_G.MuberX` | All 35 runtime files, harness env, `tools/check.lua:194,237`, `tools/seedlines.lua`, playtest seed lines |
| Saved variables | `MuberDB` | `MuberXDB` | `Muber.toc` directive, 369 runtime occurrences, all tests, `tools/seed.lua` |
| SavedVariables file | `SavedVariables/Muber.lua` | `SavedVariables/MuberX.lua` | Client-managed by TOC name; `tools/seed.lua` path argument, playtest skill paths |
| Addon-message prefix | `MUBER` | `MUBERX` | `Core/Constants.lua:11` only (consumers read Constants) |
| Hidden channel | `MuberNet` | `MuberXMesh` | `Core/Constants.lua:12` only (`Transport.channelName` caches it at load) |
| Protocol version | `"3"` | `"4"` | `Core/Constants.lua:10` (decision D2; layout unchanged, see section 4.1) |
| Primary slash | `/muber` | `/muberx` | `Core/Commands.lua:167` |
| Short slash | `/mu` | `/mx` | `Core/Commands.lua:168` (decision D3 on legacy aliases) |
| Slash handler key | `SlashCmdList.MUBER` | `SlashCmdList.MUBERX` | `Core/Commands.lua:169`, `Core/Seed.lua:236-238`, `tests/helpers.lua`, `tools/check.lua:194` |
| Slash globals | `SLASH_MUBER1`, `SLASH_MUBER2` | `SLASH_MUBERX1`, `SLASH_MUBERX2` | `Core/Commands.lua:167-168`, `tests/module_test.lua:81-83`, `tools/check.lua:194` |
| Feature name (display) | `Muber Eats` | `Muber Eats` (unchanged) | UI labels, tooltips, whisper copy, docs (decision D4: Uber Eats parallel kept) |
| Feature identifiers | `MuberEatsIcons`, `SetMuberEats`, `SetMuberEatsPrice`, `muberEats`, `muberEatsRequested` | `MuberXEatsIcons`, `SetMuberXEats`, `SetMuberXEatsPrice`, `muberXEats`, `muberXEatsRequested` | Constants, PortalServices, Bookings, UI, tests (decision D4) |
| Seed/helper globals | `MuberSeedData`, `MuberHelperData` | `MuberXSeedData`, `MuberXHelperData` | `Core/Net/Bootstrap.lua:60,70`, README, DESCRIPTION |
| Seed helper | `MuberSeed` (`/run` helper) | `MuberXSeed` | `tools/seedlines.lua:112,119,122`, playtest skill seed block |
| Frame names | `MuberMainFrame*`, `MuberMinimapButton`, `MuberMinimapBorder` | `MuberXMainFrame*`, `MuberXMinimapButton`, `MuberXMinimapBorder` | `UI/MainFrame.lua:458,466`, `UI/MinimapButton.lua:217,268` |
| Whisper copy | `a Muber ride`, `your Muber ride` | `a MuberX ride`, `your MuberX ride` | `Services/Bookings.lua` whisper templates (pinned by `tests/whisper_wording_test.lua`) |
| Debug first line | `Muber version:` | `MuberX version:` | `Core/Commands.lua:63` (pinned by `tools/check.lua` version-line check) |
| Version warning | `Muber Version X is available` | `MuberX Version X is available` | `Core/Net/VersionCheck.lua:111` (pinned by `tests/versioncheck_test.lua:81`) |
| Media file | `Media/MuberPortal.tga` | `Media/MuberXPortal.tga` | `Core/Constants.lua:200` (`HeaderIcon`), TOC `IconTexture`, `tools/package.lua:277` (decision D5) |
| Release zip | `Muber-<label>.zip` | `MuberX-<label>.zip` | `tools/package.lua:303`, workflow `gh release create`, `Muber-package` artifact |
| GitHub repo | `Nookyx/muber` | `Nookyx/muberx` | Remote URL, AGENTS.md, release skill |
| Local checkout | `~/code/muber` | `~/code/muberx` | Filesystem only; implementation step 6 |
| CurseForge `package-as` | `Muber` | `MuberX` | `.pkgmeta:11` |
| Check env var | `MUBER_CHECK_ROOT` | `MUBERX_CHECK_ROOT` | `tools/check.lua:57,59`, `tests/check_self_test.lua:4,16` |
| Agent skill dirs | `.agents/skills/muber-*` | `.agents/skills/muberx-*` | All four skills, AGENTS.md repo map, `tools/check.lua:488` skill path |
| Ticket id prefix | `MUB-` | `MUB-` (unchanged) | `docs/specs/ISSUES.md`; see section 5.8 |

Explicitly unchanged: module path strings (`Core.Constants`,
`UI.MainFrame`, `Services.Bookings`, and so on, which mirror file
paths, not the brand); the packet kind letters and field layout
in `Core/Protocol.lua`; every pacing, TTL and cooldown constant
in `Core/Constants.lua`; the `schemaVersion` value (decision in
section 4.2); and all historical `CHANGELOG.md` entries.

## 4. Breaking-change analysis

### 4.1 Wire: prefix and channel do the work, protocol version is a signal

Changing the prefix to `MUBERX` and the channel to `MuberXMesh`
completely isolates the new network: a `0.23.0-beta.7` client
registers `MUBER`, joins `MuberNet`, and never sees a single new
packet; a rebranded client registers `MUBERX`, joins
`MuberXMesh`, and never sees an old packet. No migration path
exists in either direction, and none is needed: there is no
shared state, only packets, and packets are filtered by prefix
before `Inbox` ever runs.

Bumping `ProtocolVersion` to `"4"` (decision D2) changes nothing
functionally, because the field layout is untouched. It is
worth doing for three reasons: the constant's comment calls it
the wire field-layout gate, so future layout changes should not
have to share a version with the rename; `/muberx debug` and the
VersionCheck warning then unambiguously identify the new build
family; and a player comparing `protocol 3` versus `protocol 4`
in two clients has an explanation for why they do not see each
other. The alternative, keeping `"3"`, saves one line and loses
all of that. Recommendation: bump to `"4"`.

Consequence that cannot be engineered away: old clients cannot
be warned to update. VersionCheck only fires on packets heard
on the shared prefix and channel, and after the rebrand there
are none. The only deprecation channel is out-of-band: the
GitHub release notes, the CurseForge description, and this
project's own changelog. The rebranded release's changelog must
say, in player language, that the old build stops connecting to
the new network and that players should update and delete the
old folder. Beta status makes this acceptable; it is still a
hard cut, and the action plan sequences the local playtest
before any tag so the cut is proven, not assumed.

One subtlety: `Protocol.Unpack` accepts any version less than
or equal to the local one. If a future release ever reintroduced
the old prefix (it must not), old `3` packets would be accepted
by a `4` client. The static legacy-brand check in section 6.3
exists partly to prevent that class of mistake.

### 4.2 Saved variables: clean break, no migration shim

Renaming `MuberDB` to `MuberXDB` means the client loads a fresh,
empty table on first login under the new TOC, because
`SavedVariablesPerCharacter: MuberXDB` writes to a different
file (`SavedVariables/MuberX.lua`) than the old
`SavedVariables/Muber.lua`. Every player loses prices,
destinations, favorites, notes, settings, minimap position,
stats, peer lists and request history. `Database.Initialize`
already deep-merges over an empty table, so no code change is
needed to survive the reset.

A one-release migration shim (read the old global, copy into the
new one, drop the old) is technically possible only if the old
addon is also installed to load its saved variables, which is
exactly the both-installed conflict the rebrand must end. A
shim that reads a raw `MuberDB` global without the old addon
loading would never see data. Shipping the old addon solely to
feed the shim doubles the install for one login. Recommendation
(D6): no migration shim. State the reset plainly in the
changelog and in the load-time print (a one-line announcement
that the addon was renamed and settings start fresh, printed
once on the first login under the new name). The old
`SavedVariables/Muber.lua` file is orphaned, not deleted; the
client ignores undeclared saved-variable files, and deleting it
is optional housekeeping for the user, not a requirement.

`schemaVersion` stays at `2`. The schema shape is unchanged;
only the container global renamed. Bumping it would imply a
shape migration that does not exist and would make the reset
harder to distinguish from a normal upgrade. If a migration
shim is later approved, `schemaVersion` becomes `3` in the same
change.

### 4.3 Slash aliases: primary plus short, no legacy (decision D3)

Keeping `/muber` and `/mu` as aliases that print a rename notice
costs almost nothing and smooths muscle memory for the handful
of existing beta players. It also leaves `SLASH_MUBER1` and
`SlashCmdList.MUBER` alive in a codebase whose whole point is
that those identifiers are gone, and it invites the next agent
to extend the old handler. The seed wrapper in `Core/Seed.lua`
hooks the handler by name, so a legacy alias needs a second
wrapper or a shared dispatch. Recommendation: ship only
`/muberx` and `/mx`. The load print already teaches the
command (`Type /muber to open the window` becomes
`Type /muberx to open the window`), and the changelog names the
old command explicitly. If the user prefers continuity, the
fallback is one release of `/muber` printing the new command
and nothing else, with a test pinning that it opens nothing.

`/mu` to `/mx`: `/mu` is a two-letter alias and WoW slash
aliases are global across addons. There is no evidence `/mu`
is taken today (it ships and works), and `/mx` is equally
unverified. Either can collide with a third-party addon. The
spec records the rename; the implementation must verify both
aliases in the local client AddOns list and the harness before
committing, and if `/mx` is taken, drop the short alias rather
than fight for it. The primary command is the contract.

### 4.4 `Muber Eats`: keep the display name, rename the internals (decision D4)

`Muber Eats` is the conjured food and water service inside
the addon, offered alongside portal rides. The Uber origin
decides the display name: `Uber Eats` is the food-delivery
product, `Uber X` is a ride tier, and there is no `Uber X
Eats`. Renaming the display to `MuberX Eats` would invent
that non-existent hybrid and imply `X` is a food tier,
breaking the parallel that makes the pun legible. The
display therefore stays `Muber Eats` everywhere a player
sees it: Offer Rides header, tooltips, whisper copy,
Statistics and documentation. It reads as a sub-service of
the addon, the way `Uber Eats` sits under `Uber`, not as
the addon brand.

The internals do rename, because they are invisible and
the clean saved-variables break makes it free: the
identifiers (`MuberEatsIcons`, `SetMuberEats`,
`SetMuberEatsPrice`, `muberEats`, `muberEatsRequested`)
become `MuberXEatsIcons`, `SetMuberXEats`,
`SetMuberXEatsPrice`, `muberXEats`, `muberXEatsRequested`
across 115 runtime occurrences plus tests. Persisted
counters simply start at zero under the new names. The one
cost to record: any future third-party companion addon
reading `MuberDB.stats.driver.muberEats` breaks, and no
such companion is known to exist. This supersedes the
original lean toward renaming the feature fully.

### 4.5 Media file (decision D5)

`Media/MuberPortal.tga` is referenced by three places: TOC
`IconTexture`, `Core/Constants.lua:200` `HeaderIcon`, and
`tools/package.lua:277` (explicit media entry, because the TOC
loader cannot open non-Lua entries). Renaming the file is a
`git mv` plus three edits and makes the shipped zip internally
consistent. Keeping the old filename saves three edits and
leaves `Muber` in every package listing. Recommendation: rename
to `MuberXPortal.tga`. The image bytes do not change; no
regeneration of art is involved.

### 4.6 History is not rewritten

`CHANGELOG.md` past sections describe what shipped under the
old name and are the release notes for those versions. They
stay verbatim. The first rebranded release gets a new section
at the top covering the rename, the fresh-install requirement,
the new command and channel, and the lost saved data, in
player language per the release skill. `docs/specs/` historical
specs and `KNOWLEDGE.md` entries keep their original wording;
only live pointers (VERIFICATION.md, the playtest skill,
ISSUES.md row notes for open tickets) are updated at
implementation time. AGENTS.md is a live steering document and
is fully rewritten for the new brand.

### 4.7 What does not change

No behaviour, no packet layout, no pacing constants, no UI
layout, no spell or portal data, no test methodology. This is
a pure rename with a hard network cut. That is precisely why
the test plan in section 6.2 can be mostly mechanical sweeps
plus a small set of identity assertions, and why both gates
must be green before any external step.

### 4.8 `Core/Net` to `Core/Mesh` (decision D11)

The folder rename follows the channel name, not the other
way round: `MuberXMesh` is a server-side channel string and
`Core/Mesh/` is a local directory, and neither forces the
other. Both are renamed so the codebase reads consistently.
The rename is purely structural; no file gains or loses
behaviour.

Inventory at filing time (counts from grep over the tree):

- 10 files move by `git mv`, names unchanged: `Beacons`,
  `Bootstrap`, `Channel`, `Diagnostics`, `Discovery`, `Inbox`,
  `NotFound`, `Presence`, `Transport`, `VersionCheck`. The
  `git mv` preserves history.
- `Muber.toc` (renamed `MuberX.toc`): the 10 `Core/Net/*.lua`
  entries become `Core/Mesh/*.lua` in the same order, so load
  order and every dependency declaration still line up.
- Module paths: 114 `Core.Net` occurrences in runtime Lua
  become `Core.Mesh`: the 10 `NS.Module("Core.Net.*", ...)`
  declarations plus every dependency and lazy-dependency
  array in those files (for example `Channel`'s soft
  dependencies on `Transport`, `Beacons`, `Presence`,
  `Discovery`, `NotFound`), the 55 `NS.Mod("Core.Net.*")`
  lookups in `Core/Commands.lua`, `Services/Bookings.lua`,
  `Services/PortalServices.lua`, `UI/RequestRideTab.lua`,
  `UI/SettingsTab.lua`, and the mesh files themselves, plus
  10 further occurrences in tests. A missed dependency
  string is a load-time error from `Core/Module.lua`,
  caught by the harness load test and by
  `tests/module_test.lua`, which pins the expected module
  list.
- Runtime namespace: 56 `NS.Net` occurrences in runtime Lua,
  including the 20 assignment lines (`NS.Net = NS.Net or {}`
  and `NS.Net.<Name> = ...`, two per mesh file) and the
  direct calls in `Muber.lua` (`NS.Net.Channel.*`,
  `NS.Net.Discovery.*`, `NS.Net.Beacons.*`, `NS.Net.Presence.*`,
  `NS.Net.Bootstrap.*`, `NS.Net.VersionCheck.*`,
  `NS.Net.Inbox.*`, `NS.Net.NotFound.*`) become `NS.Mesh`.
  Tests touching it: 61 `.Net.` occurrences across 18 test
  files (`client.env.Muber.Net.Channel`, `NS.Net.Channel
  .OnNetwork`, and similar), plus the `tests/module_test.lua`
  module list.
- Prose references that must move with the code: `AGENTS.md`
  repo map (9 `Core/Net` rows plus 2 prose mentions;
  `VersionCheck` is not listed in the repo map), the one
  `Core/Net/Transport.lua` path comment in `Core/Util.lua`
  (its other `Net` mention is generic prose), and the
  `Core/Net` comment in `Services/PortalServices.lua`. The
  workflow references README names the brand only and has
  no `Core/Net` path. The playtest skill,
  `docs/VERIFICATION.md`, `README.md` and `DESCRIPTION.md`
  name `MuberNet`/`MUBER` but do not depend on the folder
  path; they change for the brand, not the folder.
- Explicitly unchanged: class names (`Channel`, `Transport`,
  `Discovery`, ...), file names, packet kinds, the
  `NS.Constants.Network` tuning table (a constants namespace,
  not the folder), `Constants.NetworkChannel` (the channel
  string, now `MuberXMesh`), and all historical `CHANGELOG.md`
  and `docs/specs/MUB-*.md` entries, which keep `Core/Net` as
  history per section 4.6.

Exhaustive `Net` to `Mesh` boundary. A blind `Net` to `Mesh`
search-and-replace is forbidden; every occurrence falls into
exactly one of these three buckets, counted at filing time
over runtime Lua plus tests:

Renames (all of them, no exceptions):
- Folder and file paths: `Core/Net/*.lua` to `Core/Mesh/*.lua`
  (10 TOC entries, `git mv`).
- Module path strings: all 114 `Core.Net` occurrences in
  runtime Lua (10 declarations, dependency arrays, 55
  `NS.Mod` lookups) become `Core.Mesh`; the expected-module
  list in `tests/module_test.lua` follows.
- Runtime namespace: all 56 `NS.Net` occurrences in runtime
  Lua and 61 `.Net.` occurrences across 18 test files
  (`client.env.Muber.Net.Channel`, `driver.env.Muber
  .Net.Beacons`, ...) become `NS.Mesh` / `.Mesh.` after the
  `_G.MuberX` rename. A test still reaching for `.Net.`
  after the move fails loudly, which is the guard against a
  partial sweep.
- Channel identity: all 34 `MuberNet` occurrences in runtime
  Lua become `MuberXMesh`, including the `Constants.lua:12`
  definition, `Transport.channelName` consumers (dynamic
  prints), and every hardcoded chat print, debug label and
  comment that names the channel. `Transport.DebugText` and
  `StatusText` need no edit: they print `Transport
  .channelName`, so they follow the constant.
- Prose that names the folder or the mesh modules: the
  `AGENTS.md` repo map, `Core/Util.lua` and
  `Services/PortalServices.lua` comments, and any skill or
  doc reference to a `Core/Net/*.lua` path.

Stays `Network`/`network` (generic concept, not the folder):
- `NS.Constants.Network` / `Constants.Network` and its ~49
  tuning fields (`VersionSendThrottle`, `ChannelFresh`,
  `QueryGap`, ...) read by mesh modules via
  `ConstantsMod.Network.*`.
- The saved-state subtree `MuberDB.network` (renamed global
  `MuberXDB.network`) and its `enabled`, `peers`, `direct`,
  `candidates` fields.
- `NS.NetworkChannel` and `Transport.channelName` constant
  names (their values change, not their names).
- Player-facing generic wording: "network presence",
  "Network:" status lines, the Settings "Network" section,
  and the `nettest` slash alias (`Commands.lua:90`, kept as a
  back-compat alias of `test`).
- `WuberNet`, everywhere: it is the other addon's channel
  and the contrast that proves independence. It is never
  renamed to anything.

Verification of completeness: after the sweep, `grep -rn
'Core\.Net\|NS\.Net\|Core/Net\|MuberNet'` over runtime Lua,
tests and tools returns only historical fixtures under
`tests/check_fixtures/` and the `WuberNet` contrast lines;
and `grep -rn '\.Net\.' tests/` returns nothing. Add both
patterns to the legacy-brand static check in section 6.3 so
the sweep cannot regress.
- Packaging and checks need no special handling:
  `tests/run.lua`, `tools/check.lua` and `tools/package.lua`
  all derive the file list from the TOC, so the new paths
  flow through automatically once the TOC is updated. The
  package zip gains a `MuberX/Core/Mesh/` subtree in place of
  `Muber/Core/Net/`, verified by `tests/package_test.lua`.
- Sequencing: do the folder rename and module-path sweep in
  Phase 1 with the identity core, before the copy sweep in
  Phase 2, so the harness loads the new paths from the first
  green gate. A half-renamed tree (files moved, module
  strings not) fails loudly at load, which is the desired
  signal.

## 5. Impact by surface

Counts are from the filing-time audit. "Mechanical" means a
search-and-replace guided by the mapping in section 3, reviewed
file by file. "Hand" means the rename changes meaning or needs
a decision.

### 5.1 Runtime Lua: Core, Services, UI, main file (35 files, 811 hits)

- All 35 files: `_G.Muber` fallback to `_G.MuberX` (two lines
  each, mechanical, but every file must be touched or it loads
  into the wrong namespace and `NS.Module` registration fails).
- `Core/Constants.lua`: the two identity constants, protocol
  version, `HeaderIcon` path, `MuberEatsIcons` key, `Defaults`
  comments and the `muberEats` counter keys. Hand.
- `Core/Module.lua`: error strings ("Muber module needs a
  name"). Mechanical.
- `Core/Database.lua`: all `MuberDB` references, `muberEats`
  counters, comments. Mechanical after the global rename.
- `Core/Protocol.lua`: header comment only; layout untouched.
- `Core/Net/*`: prefix and channel are read from Constants, so
  the wire rename is comments and chat prints only, except
  `Bootstrap.lua` seed/helper globals and `VersionCheck.lua`
  warning text. Hand for prints, mechanical for globals.
- `Core/Commands.lua`: help text, prints, slash registration,
  debug first line. Hand; every printed `/muber` becomes
  `/muberx`, every `MuberNet` becomes `MuberXMesh`.
- `Core/Seed.lua`: namespace, `MuberDB`, `muberEats` fields,
  `SlashCmdList.MUBER` wrapper, `/muber seed` prints.
- `Services/Bookings.lua`: whisper templates (the player-facing
  `Muber ride` copy), `MuberDB`, `muberEats` handling, error
  prints. Hand for templates; the templates are pinned verbatim
  by `tests/whisper_wording_test.lua`, so the test and the code
  change together.
- `Services/PortalServices.lua`, `Services/Sounds.lua`: globals
  and `MuberEats` setters. Mechanical plus setter renames.
- `UI/*`: title text, tooltips, labels, frame names, `MuberDB`,
  `Muber Eats` header (display unchanged per D4; only the
  `muberXEats` internals rename). Hand for copy; mechanical
  for globals.
  Layout geometry does not change, so `tests/ui_bounds_test.lua`
  should pass unchanged except for any renamed identifiers.
- `Muber.lua` becomes `MuberX.lua`: namespace, `MuberDB`,
  load prints. The `ADDON_LOADED` comparison against
  `ADDON_NAME` needs no change, because the client passes the
  new TOC name. Hand.

Risk note: a missed `_G.Muber` fallback does not error at
parse time; it silently creates a second namespace, modules
register under one, consumers look under the other, and the
addon fails at first use. The harness load test
(`tests/harness_methods.lua` loads every TOC file) catches
this, but only if the harness itself is renamed in the same
commit (section 5.3).

### 5.2 Tools and packaging (87 hits)

- `tools/package.lua`: TOC path, entry root `Muber/` to
  `MuberX/`, media filename, zip name `Muber-<label>.zip` to
  `MuberX-<label>.zip`. Hand; `tests/package_test.lua` pins
  entry lists and must be updated in the same commit.
- `tools/check.lua`: TOC path, load-test `pcall(chunk,
  "Muber")` to `"MuberX"`, `ALLOWED_WRITES` keys, exempt
  modules, debug version-line pin (`Muber version:`), playtest
  skill path, seed-sandbox globals (`Muber`, `MuberDB`).
  Hand. Add the legacy-brand static check (section 6.3).
- `tools/toc.lua`: no brand strings. Unchanged.
- `tools/seed.lua`: usage text path, `MuberDB = ...` output,
  `muberEats` seed counters. Hand; the output global must match
  the new `SavedVariablesPerCharacter` or the seeded file is
  ignored.
- `tools/seedlines.lua`: `MuberSeed` helper, `Muber.State`,
  `Muber.UI`, `MuberDB` in every generated `/run` line. Hand;
  regeneration is mandatory, and `tools/check.lua` seed check
  verifies the playtest skill copy byte-for-byte against the
  generator output.
- `tools/api-surface-forever.json` and `gen-api-surface.py`:
  no `muber` hits. Unchanged.

### 5.3 Tests (104 files, 1,838 hits)

Mechanical sweep with these hand spots: `tests/harness_client.lua`
(`env.Muber = nil`, spell link fixture), `tests/harness_methods.lua`
(load chunk with `"Muber"`, `ADDON_LOADED` with `"Muber"`,
`opts.db` to `env.MuberXDB`), `tests/helpers.lua` (every
`SlashCmdList.MUBER` call and `client.env.MuberDB`), `tests/module_test.lua`
(slash pins and namespace assertions), `tests/commands_test.lua`
(help and debug output), `tests/whisper_wording_test.lua`
(verbatim templates), `tests/versioncheck_test.lua:81`,
`tests/package_test.lua` (zip entry names), `tests/seed_test.lua`
and `tests/check_self_test.lua` (env var name, seed wrapper).
New identity tests in section 6.2. No test-only branches are
added to production code; the rename is exercised through the
existing module boundaries.

`tests/check_fixtures/` contains a fixture `docs/VERIFICATION.md`
with an `muber` hit. Fixtures model other trees for
`tools/check.lua` self-tests; update only if a fixture asserts
brand-specific behaviour, otherwise leave it. The check
implementation must not special-case fixture trees.

### 5.4 Documentation and agent steering

- `AGENTS.md` (38 hits): full rewrite of brand references,
  repo map (TOC, Database, Seed, main file, skills), `_G.MuberX`,
  `MuberXDB`, `/muberx debug`, package zip name, remote URL,
  and the independence rule: `MUBERX` must stay independent
  from both Wuber and the other `Muber` addon. The "single
  source of truth" sections that reference `Muber.toc` and
  `Muber.lua` move to the new filenames.
- `README.md` and `DESCRIPTION.md` (28 and 26 hits): brand,
  install folder, commands table, `MuberNet`, `MUBER`,
  `Muber Eats`, seed/helper globals. `DESCRIPTION.md` is
  `.pkgmeta`-ignored maintainer copy for the CurseForge
  description; both must tell the new story. `README.md` ships
  inside the zip.
- `NOTICE` (5 hits): rename every `Muber` to `MuberX` except
  the attribution history; the GPL and Wuber-adaptation text is
  unchanged. Add one line: `MuberX is not affiliated with the
  other Muber addon` (wording to confirm).
- `docs/VERIFICATION.md` (36 hits): every `/muber` becomes
  `/muberx`, the SavedVariables path becomes `MuberX.lua`, and
  a new rebrand proof section is added (section 6.4). Existing
  checked rows stay; do not rewrite history rows.
- `docs/specs/KNOWLEDGE.md` (28 hits): live knowledge, rename
  `Muber` to `MuberX` except where an entry describes the old
  build as history. Add the durable facts in section 6.5.
- `docs/specs/README.md` (3 hits): brand only.
- `docs/specs/ISSUES.md`: this row. Other rows keep their
  historical notes; only live `VERIFICATION.md` pointers move
  if section numbers change (they should not, since the new
  section is appended).
- `docs/specs/MUB-*.md` (existing specs): history. Do not
  rewrite. This spec is the one new file.
- `.agents/skills/muber-*` (194 occurrences across the four
  `SKILL.md` files, 112 matching lines; 204 including
  `implement-unattended`):
  rename directories to `muberx-*`, skill `id` and `name`
  frontmatter, every internal cross-reference, all `/muber`
  commands, `Muber.lua` paths, `MuberDB`, `Muber-<version>.zip`
  names, and the `Nookyx/muber` remote in the release skill.
  `implement-unattended` references the four skills by name
  and one `/muber debug` example; update those three spots.
  The skill rename is dev-only, but it is not optional: the
  release skill is the cockpit for tagging the rebranded
  release, and a stale remote URL there breaks the push.
- `CHANGELOG.md`: new section only, per section 4.6.

### 5.5 Release automation

- `.github/workflows/release.yml` (8 hits): `Muber.toc` path
  in the tag-check, `gh release create` asset
  `dist/Muber-${RELEASE_VERSION}.zip` to `MuberX-...`, release
  title `Muber <version>` to `MuberX <version>`, artifact name
  `Muber-package` to `MuberX-package`. The workflow contains
  no hardcoded repo URL, so a repo rename does not break it,
  but the tag must still point at a commit containing the new
  workflow file.
- `.pkgmeta` (1 hit): `package-as: Muber` to `MuberX`. The
  CurseForge webhook URL itself (project ID and token) lives
  only in GitHub Settings and is unchanged by the rename;
  verify after the repo rename with a `workflow_dispatch` dry
  run (release skill section 5) before tagging.
- `dist/`: git-ignored build outputs named `Muber-*.zip`.
  Delete the stale zips when the first rebranded package is
  built; they are not committed and carry no history.

### 5.6 Version and changelog

Current published release is `0.23.0-beta.7` on an unpromoted
`0.23.0` base. The release skill's default for work on an
unpromoted prerelease base is the next suffix on the same
base, which would be `0.23.0-beta.8`. A rebrand is an identity
change, not a fix on the `0.23.0` line, and the skill says a
new base is proposed and confirmed with the maintainer when
the work no longer fits the base. Decision D7: either
`0.23.0-beta.8` (suffix only, mechanical) or `0.24.0-beta.1`
(minor, breaking-before-1.0.0, signals a new product line).
Recommendation: `0.24.0-beta.1`. The changelog section must
lead with the rename and the fresh-install requirement in
player language, mention that old and new builds no longer
see each other, and use no internal jargon (release skill
section 1). The version bump lands in TOC and
`Core/Constants.lua` together, in the same commit as the
changelog section.

### 5.7 CurseForge, GitHub and local install (external, see section 7)

- CurseForge project (ours): title decided as `MuberX - Mage
  Uber`; description from `DESCRIPTION.md`. The user reports
  both the project name and the slug as editable in the
  project settings. Slug decided as `muberx`, after the logged-in availability
  check in D8; `muberx-mage-uber` is the fallback if `muberx`
  proves taken. The other two Muber projects are untouched.
- GitHub: repo rename `muber` to `muberx`. GitHub redirects
  the old URL and preserves history and tags. The local remote
  and every skill/AGENTS reference to `Nookyx/muber` move with
  it.
- Local checkout: `~/code/muber` to `~/code/muberx`. This is a
  directory rename, not a git operation; `git remote set-url`
  follows. The session working directory moves with it.
- Local client install: delete
  `.../_forever_/Interface/AddOns/Muber` wholesale, install the
  `MuberX` folder from the seed zip. The old folder must not
  remain, or both addons load. SavedVariables: the client is
  expected to create `SavedVariables/MuberX.lua` on first
  login under the new TOC (the file follows the TOC name,
  which is the convention every current `tools/seed.lua` and
  playtest path already relies on); this is WoW behaviour,
  not something the repo proves, so proof leg 4 in section
  6.4 verifies it in game. The old `SavedVariables/Muber.lua`
  file is then orphaned. `tools/seed.lua` invocations take
  the new path.
- The maintainer's two-client playtest setup (A: level 38
  Mage, B: trial) is unaffected except that both clients need
  the rebranded install before any two-client proof means
  anything.

## 6. Decisions

Decided by the user, in consultation, before implementation.
The options and ratings that were put to the user live in the
session record; this section records only the outcomes. D8 is
the one decision deferred by design: check first, decide
after, during Phase 6.

- D1, brand name: `MuberX`. Prefix `MUBERX`; hidden channel
  `MuberXMesh`, chosen after re-rating the 8/10-and-above
  candidates without leaning on the old `MuberNet`/`WuberNet`
  names (mesh describes the emergent peer-to-peer discovery
  network; no central hub exists). Saved variables
  `MuberXDB` (file `SavedVariables/MuberX.lua`), folder and
  TOC `MuberX`, global `_G.MuberX`.
- D12, AddOns category: `## Category: Mage Services` becomes
  `## Category: Portal & Travel Services` in the TOC. The
  category only groups addons in the in-game AddOns list; it
  does not restrict use. Portal leads because portals are the
  main focus, `Travel` leaves room for non-portal travel help,
  and neither word implies mage-only: drivers are mages,
  riders are every class.
- D11, network folder: rename `Core/Net/` to `Core/Mesh/`
  for consistency with the `MuberXMesh` channel, with module
  paths `Core.Net.*` to `Core.Mesh.*` and the runtime
  namespace `NS.Net` to `NS.Mesh`. Full impact inventory in
  section 4.8. File names, load order, class names and the
  `NS.Constants.Network` tuning table are unchanged.
- D2, protocol version: bump `"3"` to `"4"`, layout unchanged.
- D3, slash aliases: ship only `/muberx` and `/mx`. No legacy
  `/muber` or `/mu` handler.
- D4, `Muber Eats`: keep the display name `Muber Eats`
  (Uber Eats parallel; `Uber X` is a ride tier and there is
  no `Uber X Eats`), rename only the internals to
  `muberXEats` / `MuberXEatsIcons` and setters. See
  section 4.4.
- D5, media file: rename to `Media/MuberXPortal.tga`.
- D6, saved variables: clean break, no migration shim.
- D7, version: `0.24.0-beta.1`.
- D8, CurseForge title and slug: title `MuberX - Mage Uber`,
  slug `muberx`. The user reports the project name and slug
  as editable, and has confirmed `muberx` is free. The rename
  itself still happens in Phase 6, after the local proof:
  change the slug, confirm the new URL, and report back
  before editing anything else external. If `muberx` proves
  taken at rename time, fall back to `muberx-mage-uber`
  (only the old slug plus `x`). A new project is only with
  explicit approval, if both slugs prove taken.
- D9, ticket id prefix: keep `MUB-` for all future tickets.
  Existing ids are never renumbered.
- D10, independence wording: independent from Wuber and from
  the other Muber addon; no shared identifiers, no
  coordination, no claim on the `Muber` name.

## 7. Action plan (phases, in order)

No phase runs before the user confirms section 6. Phases 1 to
4 are repo work; phase 5 is the local playtest; phase 6 is
external and irreversible-adjacent (repo rename, CurseForge
edit); phase 7 publishes. Each phase ends with both gates
green (`lua5.1 tools/check.lua`, `lua5.1 tests/run.lua`)
except where stated.

### Phase 1: identity core (one commit, `refactor:` or `feat:`)

Rename the load-bearing identifiers only: `Muber.toc` to
`MuberX.toc`, `Muber.lua` to `MuberX.lua`, `_G.Muber` to
`_G.MuberX` in all runtime files, `MuberDB` to `MuberXDB`
everywhere, prefix, channel and protocol version in
Constants, slash registration in Commands, and the harness
load path (`harness_methods.lua`, `helpers.lua`) so the suite
can load the new names at all. Run both gates and expect
hundreds of failures from unrenamed tests; that is the point
of doing the core first: the failure list is the sweep list.
Do not change any behaviour, copy, or layout in this phase.

### Phase 2: production copy and identifiers (one commit)

All player-facing and internal renames from section 3:
`Muber Eats` internals only (display name unchanged per
D4), whisper templates, help
text, prints, debug first line, VersionCheck warning, frame
names, seed/helper globals, `HeaderIcon`, media rename
(`git mv`), seed wrapper slash key, `MuberXPortal.tga`
references. Update the pinned tests in the same commit
(whisper wording, versioncheck, module slash pins, commands
help). Gates green.

### Phase 3: tests and tools sweep (one commit)

Rename the remaining test, tool and fixture references from
section 5.3: harness env, helpers, package test entry names,
check.lua pins and `ALLOWED_WRITES`, seed tools output,
`MUBERX_CHECK_ROOT`, check_self_test. Add the identity tests
(section 6.2) and the legacy-brand static check (section
6.3). Regenerate the playtest seed lines with
`lua5.1 tools/seedlines.lua` and paste the output verbatim
into the playtest skill (check.lua verifies byte equality).
Gates green.

### Phase 4: docs, steering and release metadata (one commit)

AGENTS.md, README.md, DESCRIPTION.md, NOTICE, VERIFICATION.md
(existing pointers plus the new rebrand section), KNOWLEDGE.md,
the four skill directories renamed to `muberx-*` with all
internal references updated, `implement-unattended` cross
references, workflow (`MuberX.toc`, zip name, title, artifact
name), `.pkgmeta` `package-as`, version bump (TOC and
Constants together) and the new CHANGELOG section. Gates
green. This phase is the last one that can be reviewed as a
pure diff before anything external moves.

### Phase 5: local seed release and playtest (no push)

Follow the release skill section 2b with seeds on: package
`MuberX-<version>.zip`, install into the local client by
deleting the old `Muber` folder and copying in `MuberX`,
set the auto-seed flag against the new `MuberX.lua` path
with the client closed, full client restart (TOC file set
changed). Run the rebrand proof in section 6.4. Iterate on
the same version without bumping. Do not tag, do not push.

### Phase 6: external renames (user present, in this order)

1. Rename the GitHub repo with `gh repo rename muberx` and
   update the local remote with `git remote set-url origin
   git@github.com:Nookyx/muberx.git`. Verify `git ls-remote`
   and that the old URL still redirects.
2. In CurseForge, edit the project title to `MuberX - Mage
   Uber` and the description. Change the slug per D8 only
   after the logged-in check confirms the chosen slug is
   free. Confirm the webhook still points at the same
   project ID.
3. Exercise the release workflow with `workflow_dispatch`
   (release skill section 5) and confirm the dry-run zip is
   named `MuberX-*.zip` and contains a `MuberX/` root before
   any tag exists.
4. Rename the local checkout `~/code/muber` to
   `~/code/muberx` and move the session working directory to
   match. This is last because it breaks the current session
   path if done early.

### Phase 7: publish (only on user confirmation)

Tag the current HEAD per the release skill section 3 (tag
first, then push `main`), watch the workflow, verify the
GitHub release asset is exactly one `MuberX-<version>.zip`,
and confirm the CurseForge import. Then run the
confirm-and-close gate for MUB-158: the issue closes only
when the user confirms the in-game proof, and this spec is
deleted at close per the issues skill.

## 6.2 Test plan

New tests, added in Phase 3, through the module boundary:

- Constants identity: `NS.AddonMessagePrefix == "MUBERX"`,
  `NS.NetworkChannel == "MuberXMesh"`, `NS.ProtocolVersion ==
  "4"`, and `Transport.channelName` equals the channel
  constant after load.
- Slash registration: `SLASH_MUBERX1 == "/muberx"`,
  `SLASH_MUBERX2 == "/mx"`, `SlashCmdList.MUBERX` is a
  function, and the old `SlashCmdList.MUBER` and
  `SLASH_MUBER1` are absent (asserting absence is what makes
  the clean break testable).
- TOC identity: parse `MuberX.toc` and assert
  `SavedVariablesPerCharacter: MuberXDB`, the title, and
  that the last file is `MuberX.lua` (package test covers the
  zip root; the TOC parse pins the directive).
- Protocol round-trip at version 4: `Pack` then `Unpack`
  returns the fields with version `"4"`; a packet stamped
  `"5"` is dropped; a packet stamped `"3"` is accepted by
  layout (pinning the documented asymmetric gate so nobody
  "fixes" it by accident).
- Saved variables: `Database.Initialize` over an empty table
  produces a complete `MuberXDB` from defaults, and an old
  `MuberDB` global in the environment is never read or
  written (pinning the clean break).
- Package: the built zip's entry list is rooted at `MuberX/`,
  includes `MuberX/MuberX.toc` and `MuberX/Media/MuberXPortal.tga`,
  and is named `MuberX-<label>.zip`.
- Debug first line: `/muberx debug` prints `MuberX version:`
  (extends the existing check.lua version-line pin).

Existing tests that must keep passing without logic changes:
all UI bounds and geometry tests (layout untouched), the
two-client network tests (prefix and channel are both read
from Constants, so the fake world exercises the new pair
without edits beyond identifiers), and the seed checks.

## 6.3 Static check addition

Add a check to `tools/check.lua` that scans TOC-listed Lua
files for legacy brand identifiers that must not survive the
rebrand: bare `MuberDB`, `"MUBER"`, `MuberNet`, `SLASH_MUBER`
followed by a digit other than `X`, `_G.Muber` not followed
by `X`, `SlashCmdList.MUBER` not followed by `X`, and the
`Net` to `Mesh` leftovers from section 4.8: `Core.Net`,
`NS.Net` and `Core/Net` path strings. The
pattern must be written so `MuberX`, `MuberXDB`, `MUBERX`
and `MuberXMesh` pass; Lua patterns have no negative
lookahead, so match the legacy forms with an explicit
trailing-character class (for example `MuberDB` is exact,
`_G%.Muber[^X]` catches `_G.Muber ` and `_G.MuberDB` while
excluding `_G.MuberX`). Fixture trees under
`tests/check_fixtures/` are exempt only where the fixture
itself models a legacy tree, and the check_self_test must
gain a case proving the new check fires on a legacy fixture.
This check is the regression guard for section 4.1: it makes
an accidental prefix or namespace revert a gate failure
instead of a silent network split.

## 6.4 In-game proof (maintainer, after Phase 5)

Add as a new section in `docs/VERIFICATION.md` at
implementation time. Single-client legs first:

1. AddOns list shows `MuberX - Mage Uber` and no `Muber`
   entry. Proves the old folder is gone and the new TOC
   loads.
2. On login the load print says `Type /muberx to open the
   window`, and `/muberx` opens the window; `/muber` does
   nothing. Proves the slash rename.
3. `/muberx debug` first line reads `MuberX version:` with
   protocol 4, `Addon prefix MUBERX: registered`, and
   `MuberXMesh: joined`. Proves wire identity.
4. With the client closed, `SavedVariables/MuberX.lua`
   exists and contains `MuberXDB`; `SavedVariables/Muber.lua`
   is untouched or absent. Proves the persistence cut.
5. Offer Rides still shows `Muber Eats` (display unchanged
   per D4) under the `MuberX` window title; a request whisper reads
   `a MuberX ride`. Proves the feature rename end to end.

Two-client legs (both clients rebranded, A to B channel
traffic works on the maintainer's setup):

6. A and B discover each other over `MuberXMesh` and complete
   a request, accept and payment-confirmation flow with
   `MuberX` whisper copy. Proves the new network works.
7. A client still on the old build, if available, sees no
   listings from the new build and vice versa. Proves the
   isolation cut (expected: silence, not an error).

Blocked until a learned portal exists on client A: driver
offer legs, as with all current tickets. The rebrand section
can be closed on legs 1 to 6 alone.

## 6.5 Debug surface and housekeeping

This rebrand triggers the diagnostics rules in AGENTS.md:
new wire identity, new saved-variables global, new channel
and whisper traffic identifiers. The debug surface decision
is: keep the existing `/muberx debug` report shape exactly,
renaming only the brand strings (first line, prefix and
channel lines in `Transport.DebugText`, packet counts). No
new counter, no new line, no placeholder. The version line
remains first, as required. Housekeeping in the same change:
the `Muber version:` pin in `tools/check.lua` moves to
`MuberX version:`, the Settings Debug tooltip's `/muber
debug` reference moves to `/muberx debug`, and no report
line prints the old brand. `NS.State` counters are untouched.

## 8. Risks and rollback

- Missed `_G.Muber` fallback: silent double namespace, caught
  by the harness load test if Phase 1 renames the harness
  first. Rollback: revert the Phase 1 commit.
- Partial sweep in tests: hundreds of red tests. That is the
  signal, not a blocker; Phase 1 to 3 are one logical change
  reviewed as a sequence, with gates green only at phase
  boundaries.
- Both folders installed: two addons, last-loaded wins for
  prefix and slash. Mitigation is procedural (delete first,
  install second) and is leg 1 of the proof.
- Chosen CurseForge slug taken: the brand still works in
  game; fall back to the other D8 candidate, and only with
  explicit approval to a new project. D8 handles it before
  Phase 6.
- Repo rename breaking the webhook: the `workflow_dispatch`
  dry run in Phase 6 step 3 is the guard; the release is not
  tagged until the dry-run zip is verified.
- Player confusion during transition: old clients cannot be
  warned in-band (section 4.1). The changelog and CurseForge
  description carry the migration message, and the load print
  teaches the new command on first login.
- Rollback after publish: never re-cut a published tag. A
  broken rebrand ships as the next suffix on the new base
  with the fix, per the release skill. If the new prefix
  proved wrong, reverting to `MUBER` would re-collide with
  the other addon, so rollback means fixing forward, not
  renaming back.

## 9. Out of scope

- No feature work, no packet layout change, no pacing or TTL
  change, no UI layout change in this ticket.
- No contact with the other addons' authors, and no attempt
  to coordinate namespaces. The fix is to move, not to ask.
- No change to Wuber references: Wuber stays the GPL
  precedent in NOTICE and comments, and `MUBERX` stays
  distinct from `WUBER` exactly as `MUBER` was.
- No renaming of `MUB-` ticket ids, existing spec files, or
  historical changelog entries (section 4.6).
- No migration of the other addons' players, and no support
  for dual installs.

## 10. Cleanup at the next minor

The rebrand guards below exist only to prove the cut and to
catch a partial rename while old clients still matter. Remove
them all in one commit at the first version bump to a minor
greater than 0.24.0, any suffix included (for example
0.25.0-beta.1). The durable behavior coverage stays: the
slash-presence, channel/prefix, and defaults assertions in
`tests/module_test.lua`, `tests/network_test.lua` and
`tests/database_test.lua`, and the history docs (CHANGELOG,
closed specs, VERIFICATION results table). `docs/VERIFICATION.md`
section 36 is proof, not guard: its rows are deleted as they
are confirmed and the section goes with its last row.

- `tests/identity_test.lua` (the whole file: wire constants,
  slash absence, TOC directives, protocol gate, clean break).
  Fold the protocol-gate test (accept the current and previous
  version, drop the next) into `tests/protocol_test.lua` before
  deleting the file: it tests codec behavior, not the brand,
  and `protocol_test.lua` still pins Pack/Unpack round-trips
  with explicit versions only.
- `tools/check.lua` check 19 (the legacy-brand do-block and
  its header-list entry).
- `tests/check_fixtures/legacy/` (the `MuberX.toc` and
  `Core/Bad.lua` fixture tree).
- The `check.lua catches legacy brand identifiers` case in
  `tests/check_self_test.lua`.
