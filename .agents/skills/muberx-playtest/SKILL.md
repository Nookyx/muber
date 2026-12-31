---
name: "muberx-playtest"
description: "Use when the user asks what to verify or test in game (a 'what can I test now' writeup), reports playtest results, or confirms/closes issues after an in-game session: generating the writeup from the tracker and docs/VERIFICATION.md, installing the beta under test into the local client, honoring the standing client constraints, the confirm-and-close loop, and obsolete-row and section pruning."
---

# MuberX playtest loop

The loop around in-game verification: turn the tracker into a short test
writeup, take the user's results back, close what they confirm, and keep the
checklist free of obsolete rows. Issue statuses and the closing gate itself
live in the `muberx-issues` skill; this skill is the session cockpit around
them. Code rules live in `AGENTS.md`.

## 0. Inputs

- `docs/specs/ISSUES.md`: the live tracker. The writeup is built from the
  rows whose status is `awaiting confirmation` or `blocked`.
- `docs/VERIFICATION.md`: the manual checklist (live sections only; the
  numbers are stable and may gap) and the results table. Every
  writeup step must trace to a checklist section or a spec's own procedure.
  Closed proof sections are deleted, not archived; propose steps only from
  live sections.
- The version under test: a local release (unpublished, seed build,
  §1) when one is in flight, otherwise the latest published beta.
  State at the top of the writeup which one it is.

## 1. Installing the build under test

Before writing the writeup, make sure the local client runs the build under
test. The user authorized this copy step.

**Local release (preferred when one is in flight).** Build it per the
muberx-release skill §2b: gates, seed build always on, package to
`dist/MuberX-<version>.zip`, no tag, no push. Then install from that
local zip:

1. Unzip `dist/MuberX-<version>.zip` to a temp folder, never straight
   over the install.
2. Replace the installed folder wholesale: delete
   `/mnt/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/MuberX`,
   then copy the unzipped `MuberX` folder into its place. Delete-then-copy,
   not overwrite-in-place: an in-place overwrite once left a stale asset
   behind and raised a TOC error at the next login (; KNOWLEDGE.md).
3. Verify `MuberX.toc`, `Core/Seed.lua` and the TOC's Lua files are
   present in the installed folder.
4. Set the auto-seed flag with the client fully closed (a running
   client clobbers SavedVariables edits on logout):
   `lua5.1 tools/seed.lua "<_forever_>/WTF/Account/SHOXOR/93/Tinks-Ashbourne/SavedVariables/MuberX.lua" seed`.
   Without this step the installed seed build stays unseeded: the
   zip carries `Core/Seed.lua`, but only the flag makes it apply on
   login. If the client is open, skip the tool and refresh in-game
   with `/muberx seed` instead.
5. Always state the reload decision with its reason, in the same reply
   as the install confirmation: a full client restart is required when
   the TOC file set changed since the last installed build (a file
   added or removed, including `Core/Seed.lua` appearing or
   disappearing, or a first install); `/reload` is enough when only
   the contents of already-listed files changed and the TOC file list
   is unchanged. When in doubt, say restart. Iterating on a local
   release repeats this section: same version, same seed build, no
   push, and the reload decision re-stated every time.

**Published beta (no local release in flight).** Take the current
beta's release asset (`MuberX-<version>.zip` from the GitHub release;
the `muberx-release` skill builds and publishes it), then run steps
1-3 above and verify `Media/Star.tga` and the TOC's Lua files, with
the same reload-vs-restart decision in step 4.

## 2. Standing client constraints

The user's test setup (recorded in the docs/VERIFICATION.md results table; re-check
with the user if a session suggests it changed):

- Client A: level 38 Mage, **no portal spells learned** (portals become
  learnable at 40). Everything that needs a learned portal (price boxes,
  offer flow, D beacons, driver rows) is blocked on A.
- Client B: **trial account**. Terminology matters: a **direct whisper**
  is a plain chat `/w` (`ChatWhisper`); an **addon whisper** is a
  `SendAddonMessage` on the WHISPER route. B's outgoing addon messages
  (channel and addon whisper) are accepted locally but dropped
  server-side and never reach A; direct whispers from B do arrive, and
  A can invite B (B cannot invite). `restrictionFlag` is `true` on both
  A and B and has no impact on sending: display-only, never infer
  blocked sends from it (see docs/specs/KNOWLEDGE.md). One-way A->B
  addon traffic works. Two-way presence, B-initiated requests and
  ratings stay blocked; a learned portal is still needed for driver
  legs.
- Everything else - window UI, tabs, minimap button, status indicator,
  filters, empty states, icon probes - is testable on A alone, out of combat.
- Client B (current non-Mage round): Humpdy Dumpdy, a non-Mage trial
  character, for the non-Mage rider legs. Seed rows for B name
  `Humpdy Dumpdy`; incoming rows on A name the rider as
  `Humpdy Dumpdy`. If B is logged in as a different character, ask
  the user for the current name before writing seed steps.

Never propose a step the constraints block without saying why it is blocked.

## 3. Generating the writeup

When the user asks "what can I verify now":

1. List the `awaiting confirmation` and `blocked` tracker rows and the
   checklist sections they point at.
2. Group the steps: **closable now** (single client, no blockers) vs
   **blocked** (one line each: what unblocks it). Do not pad the blocked
   list; it is context, not homework.
3. For each closable step give: the exact chat command(s), what to look at,
   and the ticket id it closes. Short bullets, no prose. Reuse the wording
   already in the docs/VERIFICATION.md checklists rather than re-deriving it.
4. Include any decision the user can make in the same session (for example
   a past icon pick: point at the probe command set persisted in the
   ticket spec, do not re-paste the whole command list unless asked).
5. State the version under test at the top, and whether it is a local
   seed build or a published beta.

### Seed sets

When the writeup needs seeded data (listings, favorites, rides, stats),
ALWAYS generate the FULL seed set, never a single ad-hoc line. The set
splits in two: favorites and stats go into the character's
SavedVariables file with `tools/seed.lua` (no chat pasting); listings,
presence and pending requests stay as `/run` commands, because listings
and presence live in `NS.State` (runtime-only, never saved) and
`Database.Initialize` expires every New incoming and Pending outgoing
record on login, so pending requests seeded into the SV file would be
dead on arrival.

**SavedVariables seeds (the tool).** The test character is
Tinks-Ashbourne (`WTF/Account/SHOXOR/93/Tinks-Ashbourne/SavedVariables/MuberX.lua`
under the `_forever_` root); ask the user before targeting any other
character. With the client fully closed (WoW writes SavedVariables on
logout, so a running client clobbers edits):

```
lua5.1 tools/seed.lua "<path to MuberX.lua>" seed
```

Every invocation starts from a clean file: the tool backs up the
existing file to `<path>.bak` and replaces it wholesale, never merging
into what was there, so stale state from a previous session can never
leak into a playtest. The file carries only seed fields (favorites,
stats, statsByDay); `Database.Initialize()` deep merges the rest from
defaults on login. `clean` mode writes an empty `MuberXDB` for the reset
step. Never hand-edit the SV file: re-run the tool instead. The seed set
itself is encoded in `tools/seed.lua`, not in the writeup.

**Seed builds (preferred, no pasting).** Every local release is a
seed build (muberx-release skill §2b, §2a switch), so the local install
is seeded by default; only a published-beta install uses clean
builds. When the local install is a seed build,
`tools/seed.lua seed` writes
`playtestSeed = true` into SavedVariables and the seed applies itself
on login. Refresh the state any time with `/muberx seed` (seeded
listings expire with ListingTTL, ~150s). The seed data lives in
`Core/Seed.lua`; `/muberx seed` and the login hook are handled inside
that file, so clean builds have no seed code at all. The published
GitHub release is always a clean build; seed builds are local only.

**Runtime-only `/run` seeds (clean builds).** Paste the lines
generated by `lua5.1 tools/seedlines.lua` in order after login,
window open on Find; listings expire with ListingTTL (~150s). The
first line defines a session-global `MuberXSeed` loop helper (each
entry: key, name, zone, prices, rating, ratingCount, note, food,
water); the next three feed it the listing data; the next seeds
presence; the following six seed one incoming request per price/eats
combination (paid and free portal price crossed with no eats, food,
water and both) and the last two seed pending outgoing rides, which
only survive as runtime state. The helper calls
`MuberX.UI:Refresh()` itself, so no trailing Refresh is needed on
the data lines:

```
/run MuberXSeed=function(d) for _,e in ipairs(d) do MuberX.State.listings[e[1]]={name=e[2],zone=e[3],prices=e[4],rating=e[5],ratingCount=e[6],note=e[7],food=e[8],water=e[9],seen=time()} end; MuberX.UI:Refresh() end
/run MuberXSeed({{"threlvastrindunquorathen","Threlvastrin Dunquorathen","Stranglethorn Vale",{ORG=2,UC=3,TB=0},4.5,3,"Waits by the fire mast, whisper before casting",2,1}})
/run MuberXSeed({{"velthrisaymara","Velthris Aymara","Thunder Bluff",{ORG=0,UC=0,TB=0},nil,nil,nil,nil,nil},{"zovesskarathkelunthrimar","Zovesskarath Kelunthrimar","Thunder Bluff",{ORG=3,TB=0},4,2,nil,nil,nil}})
/run MuberXSeed({{"khevrondralik","Khevron Dralik","Thunder Bluff",{ORG=5},4,1,nil,nil,nil},{"aevryssathalor","Aevryssa Thalor","Orgrimmar",{TB=2},nil,nil,nil,nil,1}})
/run MuberXSeed({{"zumbrekovarin","Zumbrek Ovarin","The Barrens",{ORG=1,UC=2},3.5,5,nil,0,nil},{"ilythrenvesskai","Ilythren Vesskai","Durotar",{ORG=0,TB=1},4,1,nil,nil,nil}})
/run MuberXSeed({{"ozgathvexen","Ozgath Vexen","Tirisfal Glades",{UC=4},2.5,2,nil,nil,0},{"vypraquellin","Vypra Quellin","Silverpine Forest",{ORG=2,UC=2,TB=3},nil,nil,nil,0,1}})
/run MuberXSeed({{"jargothdrevelin","Jargoth Drevelin","Thousand Needles",{TB=5},5,1,nil,nil,nil},{"velquixrazethin","Velquixra Zethin","Dustwallow Marsh",{ORG=3},4,4,nil,nil,nil}})
/run MuberXSeed({{"orvalyngrevoth","Orvalyn Grevoth","Mulgore",{TB=0,ORG=1},nil,nil,nil,2,nil},{"zabrellevornika","Zabrelle Vornika","Western Plaguelands",{UC=1,TB=2},3,3,nil,nil,1}})
/run MuberXSeed({{"thanevikrungath","Thanevik Rungath","Undercity",{UC=0,ORG=2,TB=1},4.5,2,nil,nil,nil},{"zevkarinthunvel","Zevkarin Thunvel","Thunder Bluff",{ORG=2},nil,nil,nil,nil,nil}})
/run MuberX.State.presence={bravokhadunthrin={name="Bravokha Dunthrin",zone="Orgrimmar",level=42,seen=time()},zevkarinthunvel={name="Zevkarin Thunvel",zone="Thunder Bluff",level=60,seen=time()}}; MuberX.UI:Refresh()
/run MuberXDB.incoming={{rider="Dralvex Thorgal",portalCode="ORG",price=3,status="New",transport="ADDON",rating="4.5",ratingCount=2,created=time()}}; MuberX.UI:Refresh()
/run MuberXDB.incoming[#MuberXDB.incoming+1]={rider="Kethrya Duvornis",portalCode="UC",price=0,status="New",transport="ADDON",created=time()}; MuberX.UI:Refresh()
/run MuberXDB.incoming[#MuberXDB.incoming+1]={rider="Vorgathen Kilrenna",portalCode="TB",price=3,status="New",transport="ADDON",muberxXEats="F",quotedEatsPrices={food=9.99},rating="3.0",ratingCount=1,created=time()}; MuberX.UI:Refresh()
/run MuberXDB.incoming[#MuberXDB.incoming+1]={rider="Ishvelyn Dunrakia",portalCode="ORG",price=3,status="New",transport="ADDON",muberxXEats="W",quotedEatsPrices={water=9.99},rating="5.0",ratingCount=4,created=time()}; MuberX.UI:Refresh()
/run MuberXDB.incoming[#MuberXDB.incoming+1]={rider="Zelthara Vornik",portalCode="TB",price=0,status="New",transport="ADDON",muberxXEats="FW",quotedEatsPrices={food=9.99,water=9.99},created=time()}; MuberX.UI:Refresh()
/run MuberXDB.incoming[#MuberXDB.incoming+1]={rider="Morthakin Vesskari",portalCode="UC",price=5,status="New",transport="ADDON",muberxXEats="FW",quotedEatsPrices={food=9.99,water=9.99},rating="2.5",ratingCount=3,created=time()}; MuberX.UI:Refresh()
/run MuberXDB.incoming[#MuberXDB.incoming+1]={rider="Threlvastrin Dunquorathen",portalCode="TB",price=9.99,status="New",transport="ADDON",muberxXEats="FW",quotedEatsPrices={food=9.99,water=9.99},created=time()}; MuberX.UI:Refresh()
/run MuberXDB.incoming[#MuberXDB.incoming+1]={rider="Rokvethen Quarrin",portalCode="ORG",price=1,status="New",transport="ADDON",rating="4.0",ratingCount=2,created=time()}; MuberX.UI:Refresh()
/run MuberXDB.incoming[#MuberXDB.incoming+1]={rider="Pellvathen Marrenna",portalCode="UC",price=2,status="New",transport="ADDON",muberxXEats="F",quotedEatsPrices={food=9.99},created=time()}; MuberX.UI:Refresh()
/run MuberXDB.incoming[#MuberXDB.incoming+1]={rider="Quinvelyn Ashkarin",portalCode="TB",price=0,status="New",transport="ADDON",muberxXEats="W",quotedEatsPrices={water=9.99},rating="1.5",ratingCount=2,created=time()}; MuberX.UI:Refresh()
/run MuberXDB.incoming[#MuberXDB.incoming+1]={rider="Rilfoxen Varnetha",portalCode="ORG",price=4,status="New",transport="ADDON",muberxXEats="FW",quotedEatsPrices={food=9.99,water=9.99},created=time()}; MuberX.UI:Refresh()
/run MuberXDB.incoming[#MuberXDB.incoming+1]={rider="Sorenkha Haldora",portalCode="UC",price=3,status="New",transport="ADDON",rating="4.8",ratingCount=5,created=time()}; MuberX.UI:Refresh()
/run MuberXDB.incoming[#MuberXDB.incoming+1]={rider="Tamsvethen Corvelin",portalCode="TB",price=5,status="New",transport="ADDON",muberxXEats="F",quotedEatsPrices={food=9.99},created=time()}; MuberX.UI:Refresh()
/run MuberXDB.incoming[#MuberXDB.incoming+1]={rider="Uldrikyn Fenvaris",portalCode="ORG",price=0,status="New",transport="ADDON",muberxXEats="FW",quotedEatsPrices={food=9.99,water=9.99},rating="3.5",ratingCount=2,created=time()}; MuberX.UI:Refresh()
/run MuberXDB.outgoing={{driver="Zevkarin Thunvel",whisperAddress="Zevkarin Thunvel",portalCode="ORG",price=2,transport="ADDON",status="Pending",created=time()}}; MuberX.UI:Refresh()
/run MuberXDB.outgoing[#MuberXDB.outgoing+1]={driver="Vyr Keth",whisperAddress="Vyr Keth",portalCode="UC",price=3,transport="ADDON",status="Accepted",created=time()}; MuberX.UI:Refresh()
/run MuberXDB.outgoing[#MuberXDB.outgoing+1]={driver="Threlvastrin Dunquorathen",whisperAddress="Threlvastrin Dunquorathen",portalCode="TB",price=2,transport="ADDON",status="Accepted",created=time()}; MuberX.UI:Refresh()
/run MuberXDB.outgoing[#MuberXDB.outgoing+1]={driver="Drekh Vorlanis",whisperAddress="Drekh Vorlanis",portalCode="ORG",price=1,transport="ADDON",status="Accepted",created=time()}; MuberX.UI:Refresh()
/run MuberXDB.outgoing[#MuberXDB.outgoing+1]={driver="Khevron Dralik",whisperAddress="Khevron Dralik",portalCode="ORG",price=5,transport="ADDON",status="Accepted",created=time(),reviewed=true,rating=5}; MuberX.UI:Refresh()
/run MuberXDB.outgoing[#MuberXDB.outgoing+1]={driver="Aevryssa Thalor",whisperAddress="Aevryssa Thalor",portalCode="TB",price=2,transport="ADDON",status="Accepted",created=time(),reviewed=true,rating=4}; MuberX.UI:Refresh()
/run MuberXDB.outgoing[#MuberXDB.outgoing+1]={driver="Zumbrek Ovarin",whisperAddress="Zumbrek Ovarin",portalCode="UC",price=2,transport="ADDON",status="Accepted",created=time(),reviewed=true,rating=3}; MuberX.UI:Refresh()
/run MuberXDB.outgoing[#MuberXDB.outgoing+1]={driver="Ilythren Vesskai",whisperAddress="Ilythren Vesskai",portalCode="TB",price=1,transport="ADDON",status="Declined",created=time()}; MuberX.UI:Refresh()
/run MuberXDB.outgoing[#MuberXDB.outgoing+1]={driver="Ozgath Vexen",whisperAddress="Ozgath Vexen",portalCode="UC",price=4,transport="ADDON",status="Accepted",created=time(),reviewed=true,rating=2}; MuberX.UI:Refresh()
/run MuberXDB.outgoing[#MuberXDB.outgoing+1]={driver="Vypra Quellin",whisperAddress="Vypra Quellin",portalCode="ORG",price=2,transport="ADDON",status="Accepted",created=time(),reviewed=true,rating=5}; MuberX.UI:Refresh()
/run MuberXDB.outgoing[#MuberXDB.outgoing+1]={driver="Jargoth Drevelin",whisperAddress="Jargoth Drevelin",portalCode="TB",price=5,transport="ADDON",status="Accepted",created=time(),reviewed=true,rating=4}; MuberX.UI:Refresh()
/run MuberXDB.outgoing[#MuberXDB.outgoing+1]={driver="Velquixra Zethin",whisperAddress="Velquixra Zethin",portalCode="ORG",price=3,transport="ADDON",status="Declined",created=time()}; MuberX.UI:Refresh()
/run MuberXDB.outgoing[#MuberXDB.outgoing+1]={driver="Orvalyn Grevoth",whisperAddress="Orvalyn Grevoth",portalCode="ORG",price=1,transport="ADDON",status="Accepted",created=time(),reviewed=true,rating=4}; MuberX.UI:Refresh()
/run MuberXDB.outgoing[#MuberXDB.outgoing+1]={driver="Zabrelle Vornika",whisperAddress="Zabrelle Vornika",portalCode="UC",price=1,transport="ADDON",status="Accepted",created=time(),reviewed=true,rating=5}; MuberX.UI:Refresh()
/run MuberXDB.outgoing[#MuberXDB.outgoing+1]={driver="Thanevik Rungath",whisperAddress="Thanevik Rungath",portalCode="TB",price=1,transport="ADDON",status="Accepted",created=time(),reviewed=true,rating=3}; MuberX.UI:Refresh()
/run MuberXDB.outgoing[#MuberXDB.outgoing+1]={driver="Velthris Aymara",whisperAddress="Velthris Aymara",portalCode="ORG",price=0,transport="ADDON",status="Accepted",created=time(),reviewed=true,rating=4}; MuberX.UI:Refresh()
/run MuberXDB.outgoing[#MuberXDB.outgoing+1]={driver="Kelvor Dunthakin",whisperAddress="Kelvor Dunthakin",portalCode="TB",price=2,transport="ADDON",status="Accepted",created=time(),reviewed=true,rating=5}; MuberX.UI:Refresh()
/run MuberXDB.outgoing[#MuberXDB.outgoing+1]={driver="Vresh Dunvaris",whisperAddress="Vresh Dunvaris",portalCode="UC",price=3,transport="ADDON",status="Declined",created=time()}; MuberX.UI:Refresh()
/run MuberXDB.outgoing[#MuberXDB.outgoing+1]={driver="Thornveth Kilvaris",whisperAddress="Thornveth Kilvaris",portalCode="ORG",price=2,transport="ADDON",status="Accepted",created=time(),reviewed=true,rating=4}; MuberX.UI:Refresh()
/run MuberXDB.outgoing[#MuberXDB.outgoing+1]={driver="Grimvok Dunrelin",whisperAddress="Grimvok Dunrelin",portalCode="TB",price=1,transport="ADDON",status="Declined",created=time()}; MuberX.UI:Refresh()
```

**Reset.** With the client fully closed, run the tool in `clean` mode
(the previous file lands in `<path>.bak`); the next login starts from
pure defaults. No `/run` cleanup lines: listings and presence are
runtime state and die with the session anyway.

Seed-content requirements (encoded in the tool and the `/run` set
above; keep them when extending either):

- Horde only: client A is Horde, so every portal code is a Horde
  destination (ORG, UC, TB).
- Several drivers, including one that offers EVERYTHING: all three Horde
  cities priced, food and water, a note near the 48-char cap and a
  rating, so every Find column, the selection box and the request panel
  carry data at once. Include at least one 25-char max name (12-letter
  first name + space + 12-letter surname, the real Forever cap) in
  Title Case, as the everything driver carries, so the name column
  is exercised.
- Favorites in varied states: an online driver with a note and a rating
  and an offline driver with no note, so the two-line block, presence
  dot, status line and note box render in both shapes.
- Stats data: one Pending and one Accepted outgoing ride (the rating
  gate needs an Accepted, unreviewed ride) and fourteen incoming
  requests covering every price/eats combination, one carrying a
  Muber Eats flag so the "+ food + water" row note renders. Fourteen
  pending requests exceed the 12-row scroll viewport, so the band
  scrolls. Seeded eats requests carry a 9.99g quote, like live
  requests against empty own-price boxes with the seeded default.
  Requests seed at runtime only (see above).

Mechanical rules:

- Key every listing and favorite by `NameKey(name)`: lowercase, spaces
  and hyphens stripped. Never a hand-typed key: selection and favorites
  resolve by NameKey, so a mismatched key renders an empty selection or
  a duplicate row. A 25-char name such as "Threlvastrin Dunquorathen"
  keys as "threlvastrindunquorathen".
- Display names are Forever display names: `First Last` in Title Case
  (first letter capital, the rest lower), letters only, with no
  digits, hyphens or ALL-CAPS parts. Each part is at most 12 letters
  and the whole name at most 25 (12 + 1 space + 12); keep at least one
  25-char name so the maximum is exercised.
- Seeded names are generated, never placeholders: no repeated-letter
  stand-ins (`AAAAAAAA BBBBBBBB`) and no numbered role labels
  (`Seed Mage 1`). Generate every seeded name to sound like a real
  Horde character name while being very unlikely to actually exist, so
  a seeded name never collides with a real player (a generic name
  once did). `tools/check.lua` check 9 enforces the decidable shape.
- Each `/run` line stays at or below the 255-character chat cap.
- Generate the lines with `lua5.1 tools/seedlines.lua` and paste its
  output verbatim when writing a writeup; never retype them. A retyped
  line once gained an extra closing brace in chat and threw a parse
  error, even though this file was correct. `tools/check.lua` check 9
  proves this file's copy is byte-identical to the generator output
  and executes the lines in a sandbox, so a transcription error fails
  the gate instead of the playtest.
- `/run` seeds write `MuberX.State` directly and bypass the mutators.
  The `MuberXSeed` helper refreshes itself; the presence line ends with
  a trailing `; MuberX.UI:Refresh()`. Open the window on Find before
  seeding (Refresh early-returns while the window is hidden).

Deliver the writeup in the reply. Only write it into a file if the user
asks for one.

## 4. Taking results back

When the user reports what they saw:

- **Confirmed** steps: run the `muberx-issues` §3 resolution gate per ticket.
  Partial confirmations stay `awaiting confirmation` with the outstanding
  part named in the row.
- **Feedback on an existing ticket**: update that ticket's tracker row
  and spec per `muberx-issues` §0; never file a new MUB id for it.
- **Genuinely new problems** (not feedback on a ticket already tracked):
  file them per `muberx-issues` §0 (next MUB id, tracker row, spec when
  the root cause is not grounded).
- Record the session in the docs/VERIFICATION.md results table: one
  outcome line per session (version, result, confirmed, outstanding),
  plus any constraint change (for example "portal learned",
  "non-trial second account available"). The full session narrative
  stays in git history, not in the table: keep rows short and the
  table contiguous, or `tools/check.lua` check 15 fails.
- Check the checklist rows the session exercised: tick what passed, then
  run §5 whether or not a ticket closed this round: prune rows for
  tickets that closed, and delete any section left all-checked.

## 5. Obsolete-row pruning

After every round, remove what recent fixes superseded:

- Checklist rows for tickets confirmed this round leave the live file per
  `muberx-issues` §3 step 5 (deleted at close, not left as dead
  checkboxes). Unchecked rows for tickets that are confirmed gone prune
  the same way; the confirmation belongs in the results-table row.
- A whole checklist section is deleted in the same commit that
  resolves its last unchecked row. Ticket closure stays gated on user
  confirmation (`muberx-issues` §3); section deletion is housekeeping,
  not closure, so a section can leave while its ticket stays
  `awaiting confirmation` for a leg that is no longer a checklist row.
  Never leave an all-checked section live, and never renumber the
  surviving sections: the pointers in the tracker, the results table
  and KNOWLEDGE.md are stable. `tools/check.lua` check 16 fails on an
  all-checked section, so the deletion cannot slip a round. Git
  history retains the deleted text; do not write history files.
- Numbered-prose sections (no checkboxes) are deleted the same way
  once every numbered item is confirmed; a partially confirmed item
  stays, with its unblock condition in the item text. Check 16 cannot
  see these, so §5 is the only guard for them.
- Notes that promise a re-run that already happened ("awaits the re-run
  after ..."), or point at a procedure that moved or a spec deleted with
  its closed ticket.
- Tracker sentences that flag a decision the user already made.

Keep: blocked rows with their unblock conditions, checked rows for tickets
still awaiting confirmation while the section still has an unchecked row,
and anything still awaiting a session. The live file holds only open
items; the results table is the index of what passed (one outcome line
per session, full narratives in git history).

## 6. After the round

- Tracker and checklist changes commit on their own (docs commit, no code).
- Fixes found in the session follow `muberx-addon-workflow` (failing test
  first, gates green) before any release.
- A new beta goes out only through the `muberx-release` skill and only when
  the user asks for it. A local release (§2b there) and publishing it
  (§3 there, tagging the current HEAD) are separate asks: confirming
  a local release does not imply publishing it, and feedback on a
  local release iterates on the same version without a push.


