---
name: "muberx-issues"
description: "Use when the user files an issue (new feature, bug, or design question) or follows up on one: assigning MUB ticket ids, maintaining the docs/specs/ISSUES.md tracker, writing analysis specs, and closing issues on user confirmation."
---

# MuberX issue workflow

The method for issues: features, bugs, and design questions the user files.
The overview lives in `docs/specs/README.md`; the code rules live in
`AGENTS.md` and are not restated here.

## 0. Intake: assign the ticket id

- **Feedback on an existing ticket is not a new ticket.** When the user
  reports a follow-up, correction, re-test failure, or new detail about
  an issue already in the tracker (open, in progress, awaiting
  confirmation, or blocked), update that existing row and, if one
  exists, its analysis spec. Do not mint a new MUB id, do not add a
  follow-up row, and do not bump `Next ticket id:` for it. A new id is
  only for a distinct problem or feature that no existing live ticket
  covers. When in doubt whether it is the same issue, it is the same
  issue: update the existing row and say so in the reply.
- Every filed issue gets a unique ticket id: `MUB-<number>`, and so on.
  The id is the primary key for that issue for as long as it lives.
- Take the next id from the `Next ticket id:` line at the top of
  `docs/specs/ISSUES.md`, then bump that line in the same edit. Ids are
  never reused and never taken from the numbering of a list the issue
  arrived in; the user reuses those numbers on purpose.
- If the tracker was ever lost or reset, recover the highest id used so far
  from git history (`git log --all -- docs/specs/ISSUES.md` and the
  `MUB-*` spec file names) and continue above it.
- Announce the ids transparently: list each filed issue with its new id and
  a short title in the reply, so the user can reference ids on iterations.
- Add a tracker row with the kind (`feature`, `bug`, or `design`), a short
  title, and status `open`.

## 1. Tracker upkeep

- `docs/specs/ISSUES.md` is the only place live issue status lives; the
  README never tracks status.
- Status vocabulary: `open`, `in progress`, `awaiting confirmation`,
  `blocked` (waiting on information only the user has), `parked` (waiting
  on an external change; not being worked).
- Update the row as work progresses. Keep the title short; detail belongs in
  the analysis spec (section 2), the commit, or `CHANGELOG.md`.
- Iterations on one issue keep one row: a re-test failure or a correction
  from the user is recorded in that row's Notes (and in its spec, when it
  changes the design or root cause), not as a new follow-up ticket.
- The Notes column carries only concise status: what is done in one clause
  (commit hash where useful), what is blocked and why (client constraints,
  external dependencies), the outstanding proof with its
  `docs/VERIFICATION.md` section pointer, and the spec-or-git pointer.
  Implementation records, gate counts, design alternatives and art
  FileDataIDs stay out of rows; they live in the spec, the commit,
  `CHANGELOG.md` or `KNOWLEDGE.md`. For a spec-less issue the row carries
  the minimum design facts needed to confirm the fix in game (for example
  the user-visible whisper text), not the implementation narrative.
- Fixes follow the `muberx-addon-workflow` skill: a failing test first for
  bugs, both gates green before the row moves on.

## 2. Analysis specs

- An issue needs analysis when ANY of these triggers applies. Never weigh an
  issue as "simple" past a trigger:
  1. A breaking wire or saved-variables change: a protocol version bump, a
     dropped or renamed field, or a schema change that alters persisted
     behavior.
  2. A design question: the issue asks "which approach" rather than "fix
     this", even when the eventual answer turns out to be short.
  3. A bug whose root cause is not grounded in-session at filing time. A
     cause grounded during the session and recorded in the tracker row needs
     no spec.
  4. A feature with more than one viable design where the choice affects
     players, the wire or the schema. Cosmetic tweaks the user has already
     fully specified are not this.
- A triggered issue gets a spec file BEFORE implementation:
  `docs/specs/MUB-<id>-<topic>.md`. The spec is self-contained: requirement,
  grounded current behavior with file and line references, root cause once
  confirmed, design (decided, or options with a recommendation and a rate),
  test plan, gates. When a debug trigger applies (see `AGENTS.md`
  §Diagnostics upkeep and housekeeping), the spec also carries a debug
  plan: what `/muberx debug` will show, plus any housekeeping for lines
  whose feature is removed or changed. No trigger means no debug plan:
  no line is the default. Implementation must not require re-analyzing
  the project.
- Link the spec from the tracker row's Spec column.
- Untriggered issues (a known small fix, a quick feature, a user-specified
  cosmetic tweak) need no spec file; the tracker row carries the minimum
  design facts needed to confirm the fix in game, plus a debug plan only
  when a debug trigger applies. That escape hatch applies only when no
  trigger applies; it is never a home for a triggered issue's analysis.
- `KNOWLEDGE.md` and `docs/DECISIONS.md` are not spec substitutes: durable
  facts move to KNOWLEDGE.md at close time (§3) and unattended decisions log
  in DECISIONS.md, but a triggered issue still gets its spec as the analysis
  record.

## 3. Resolution: the user-confirmed gate

- An issue is resolved only when the user confirms it. After the fix ships
  and the gates pass, move the row to `awaiting confirmation` and say what
  proof is still outstanding. Never close an issue on the agent's own
  judgment.
- On the user's confirmation:
  1. Delete the row from `docs/specs/ISSUES.md`.
  2. Delete the analysis spec file if one exists; the full record remains in
     git history.
  3. Move durable facts (platform quirks, parked goals, and why) to
     `docs/specs/KNOWLEDGE.md` per its house rules.
  4. Confirm `CHANGELOG.md` covers the behavior change (AGENTS.md git
     rules).
  5. Delete the ticket's proof rows from the live `docs/VERIFICATION.md`
     (and the whole checklist section when its last unchecked row is
     resolved; section deletion follows the all-checked rule in
     `muberx-playtest` §5 and `tools/check.lua` check 16, and does not
     itself close the ticket).
     Do not write history files: git history retains the deleted text,
     the results table records the session outcome, and durable
     facts live in `docs/specs/KNOWLEDGE.md` (step 3). The live
     checklist keeps only items still awaiting a session.
- Never delete an entry the user has not confirmed.