---
name: "muber-playtest"
description: "Use when the user asks what to verify or test in game (a 'what can I test now' writeup), reports playtest results, or confirms/closes issues after an in-game session: generating the writeup from the tracker and docs/VERIFICATION.md, installing the beta under test into the local client, honoring the standing client constraints, the confirm-and-close loop, and obsolete-row and section pruning."
---

# Muber playtest loop

The loop around in-game verification: turn the tracker into a short test
writeup, take the user's results back, close what they confirm, and keep the
checklist free of obsolete rows. Issue statuses and the closing gate itself
live in the `muber-issues` skill; this skill is the session cockpit around
them. Code rules live in `AGENTS.md`.

## 0. Inputs

- `docs/specs/ISSUES.md`: the live tracker. The writeup is built from the
  rows whose status is `awaiting confirmation` or `blocked`.
- `docs/VERIFICATION.md`: the manual checklist (live sections only; the
  numbers are stable and may gap) and the dated results table. Every
  writeup step must trace to a checklist section or a spec's own procedure.
  Closed proof sections live in `docs/archive/VERIFICATION-history.md`; do
  not propose steps from there.
- The released version: the writeup describes what the user can test on the
  latest published beta, not unreleased work.

## 1. Installing the beta under test

Before writing the writeup, make sure the local client runs the build under
test. The user authorized this copy step.

1. Take the current beta's release asset (`Muber-<version>.zip` from the
   GitHub release; the `muber-release` skill builds and publishes it).
2. Unzip it to a temp folder, never straight over the install.
3. Replace the installed folder wholesale: delete
   `/mnt/c/Program Files (x86)/World of Warcraft/_forever_/Interface/AddOns/Muber`,
   then copy the unzipped `Muber` folder into its place. Delete-then-copy,
   not overwrite-in-place: an in-place overwrite once left a stale asset
   behind and raised a TOC error at the next login (MUB-61; KNOWLEDGE.md).
4. Verify `Media/Star.tga` and the TOC's Lua files are present in the
   installed folder, then tell the user to fully restart the client: files
   added to the TOC need a restart, `/reload` is not enough.

## 2. Standing client constraints

The user's test setup (recorded in the docs/VERIFICATION.md results table; re-check
with the user if a session suggests it changed):

- Client A: level 38 Mage, **no portal spells learned** (portals become
  learnable at 40). Everything that needs a learned portal (price boxes,
  offer flow, D beacons, provider rows) is blocked on A.
- Client B: **trial account** (`restrictionFlag=true`): cannot whisper and
  its sends do not reach A. Two-way presence, riders (MUB-4), not-found
  correlation (MUB-1) and the provider/request flow (MUB-8/9 outstanding
  parts) stay blocked.
- Everything else - window UI, tabs, minimap button, status indicator,
  filters, empty states, icon probes - is testable on A alone, out of combat.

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
5. State the version under test (the latest published beta) at the top.

### Seed sets

When the writeup needs seeded data (listings, favorites, rides, stats),
ALWAYS generate the FULL seed set, never a single ad-hoc line:

- Horde only: client A is Horde, so every portal code is a Horde
  destination (ORG, UC, TB).
- Several mages, including one that offers EVERYTHING: all three Horde
  cities priced, food and water, a note near the 48-char cap and a
  rating, so every Find column, the selection box and the request panel
  carry data at once. Include the 25-char max name
  "AAAAAAAAAAAA BBBBBBBBBBBB" (the real Forever cap) so the name column
  is exercised.
- Favorites in varied states: an online driver with a note and a rating
  and an offline driver with no note, so the two-line block, presence
  dot, status line and note box render in both shapes.
- Stats data: one Pending and one Accepted outgoing ride (the rating
  gate needs an Accepted, unreviewed ride) and one incoming request.
- Reset instructions: the cleanup lines that clear the seeded tables,
  plus the relog note (Initialize restores the defaults).

Mechanical rules for every seed line:

- Key every listing and favorite by `NameKey(name)`: lowercase, spaces
  and hyphens stripped. Never a hand-typed key: selection and favorites
  resolve by NameKey, so a mismatched key renders an empty selection or
  a duplicate row. "AAAAAAAAAAAA BBBBBBBBBBBB" keys as
  "aaaaaaaaaaaaabbbbbbbbbbbb".
- Display names are two words ("First Last"), 25 chars or fewer.
- Each `/run` line stays at or below the 255-character chat cap.
- Seeds write `Muber.State`/`MuberDB` directly and bypass the mutators,
  so each line ends with a trailing `; Muber.UI:Refresh()`. Open the
  window on Find before seeding (Refresh early-returns while the window
  is hidden) and seed in the same session you type: listings expire
  with the normal ListingTTL (~150s).

Deliver the writeup in the reply. Only write it into a file if the user
asks for one.

## 4. Taking results back

When the user reports what they saw:

- **Confirmed** steps: run the `muber-issues` §3 resolution gate per ticket.
  Partial confirmations stay `awaiting confirmation` with the outstanding
  part named in the row.
- **New problems**: file them per `muber-issues` §0 (next MUB id, tracker
  row, spec when the root cause is not grounded).
- Record the session in the docs/VERIFICATION.md results table: date, client
  setup, version under test, per-section outcome, and any constraint
  changes (for example "portal learned", "non-trial second account
  available"). The table is append-only; never rewrite past rows.
- Check the checklist rows the session exercised: tick what passed, and if
  a row is now obsolete because its ticket closed, prune it per §5.

## 5. Obsolete-row pruning

After every round, remove what recent fixes superseded:

- Checklist rows for tickets confirmed this round leave the live file per
  `muber-issues` §3 step 5 (archived at close, not left as dead
  checkboxes). Unchecked rows for tickets that are confirmed gone prune
  the same way; the confirmation belongs in the dated results-table row.
- A whole checklist section moves to the archive when its last unchecked
  row is resolved and every ticket it references is closed: move it under a
  dated heading in `docs/archive/VERIFICATION-history.md` keeping its
  original number, note the move in the live file's intro, and repoint any
  doc that cited the section number (the results table keeps the original
  number by convention). Never leave an all-checked section live, and never
  renumber the surviving sections: the pointers in the tracker, the
  results table and KNOWLEDGE.md are stable.
- Notes that promise a re-run that already happened ("awaits the re-run
  after ..."), or point at a procedure that moved or a spec deleted with
  its closed ticket.
- Tracker sentences that flag a decision the user already made.

Keep: blocked rows with their unblock conditions, checked rows for tickets
still awaiting confirmation, and anything still awaiting a session. The
archive preserves closed proof; the live file holds only open items, and
the results table is the history of what passed.

## 6. After the round

- Tracker and checklist changes commit on their own (docs commit, no code).
- Fixes found in the session follow `muber-addon-workflow` (failing test
  first, gates green) before any release.
- A new beta goes out only through the `muber-release` skill and only when
  the user asks for it.