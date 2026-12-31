---
name: "implement-unattended"
description: "Use when the user asks to do something unattended (they are away from the computer and cannot answer questions): finish the whole task without stopping to ask, decide instead of asking and document every decision, and close with a release push."
---

# Unattended implementation

The mode the user invokes by saying "unattended" or "I will not be around":
they are away for a substantial time and no question gets answered. This
skill is their standing authorization for that mode. It overrides the
ask-don't-guess rule and the ask-before-push rule in `AGENTS.md` for the
duration of the session only; it does not weaken those rules for attended
sessions. Everything else in `AGENTS.md` stays in full force.

## 0. The contract

- Never stop to ask. No `question` tool calls, no turn that ends with a
  question. When something is ambiguous, decide (section 2) and keep going.
- The task must be completely done when the user returns: implemented,
  tested, committed, gates green, released (section 4).
- Every decision made in the user's place is written down (section 2) so
  they can review and revisit it later.
- The only legitimate stop is a hard blocker no decision can solve
  (section 5): missing credentials, a broken environment, or work that
  requires the live game. Everything else gets finished first.

## 1. Before starting

Check the release path early, so a blocked push is discovered before the
deep work, not after it:

- `git status` clean (or only known scratch) and on `main`.
- `ssh-add -l` lists a key (the push transport is SSH). If not, do the work
  anyway, commit locally, and document the blocker in the handoff; never
  work around credentials.
- `gh auth status` succeeds.
- Both gates pass at baseline.
- The WORKING scratch file (AGENTS.md rule 14) exists and records the
  skills loaded for this task, so a post-compaction resume does not
  reload them.

## 2. Deciding instead of asking

When the request is ambiguous, contradicts an earlier statement, or admits
several plausible readings with materially different outcomes:

1. List the plausible readings or options.
2. Rate each 1-10 against the user's stated goals and `AGENTS.md`.
3. Take the highest-rated option. When ratings tie, decide by grounding
   order: the literal request first, then the `AGENTS.md` hard rules,
   then the most reversible option, then repo conventions and past
   decisions (git history, `docs/specs/KNOWLEDGE.md`, the specs).
4. Record the decision and continue. Never stall on a question.

### The decision log

Every self-made decision goes into `docs/DECISIONS.md` (create it with its
header on first use), appended at the bottom, one entry per decision:

```
## <date> - <task label>
- Decision: what was chosen.
- Alternatives: the options considered, each with its 1-10 rating.
- Why: the grounding that decided it.
- Revisit: how the user can change or undo it later.
```

The final handoff reply (section 5) also lists the decisions compactly.

### Decision log lifecycle

The log is a working surface, not an archive: it only ever holds
unresolved decisions, and its normal state is the empty header. It must
never grow over time.

- A session appends its decisions. When a new unattended iteration starts,
  an earlier cycle's entries still awaiting the user's verdict are
  deleted: git history retains them, and the user's verdicts still land
  through the ticket confirmations in `docs/specs/ISSUES.md` and
  `docs/VERIFICATION.md`. The live log keeps only the current cycle.
  Do not write history files.
- When the user returns and reviews, each entry gets confirmed or
  declined, and the log is cleaned up as resolutions land: a confirmed
  entry's durable facts move to `docs/specs/KNOWLEDGE.md` (or the
  relevant spec or CHANGELOG) and the entry is deleted; a declined entry
  is deleted once the user's verdict is recorded, and the follow-up
  work it triggers is tracked where work is tracked (a MUB ticket or
  the task itself), not in the log.
- An iteration that is itself unattended starts a fresh cycle: it logs
  its own new decisions the same way.
- A review round ends with the log back at its empty header state.

## 3. Doing the work

- One logical change per commit, Conventional Commits subjects per
  `AGENTS.md` §Git rules.
- Bug fixes follow `muberx-addon-workflow`: failing test first, then the
  fix, then green gates. New behavior gets a test; when a debug trigger
  applies, its `/muberx debug` surface is decided before coding per
  `muberx-addon-workflow` §4 step 0, recorded in the decision log when
  decided unattended.
- Scope discipline: complete exactly the requested task. Out-of-scope
  problems found along the way get filed as MUB tickets (`muberx-issues`)
  and left unfixed, unless they directly block the task.
- Behavior changes get their `CHANGELOG.md` entry with the change itself,
  not at release time.
- Never write em dashes; Lua 5.1 only; dependency-free; the 250-byte
  message limit and the network pacing constants stand.

## 4. Closing: the release

"When they're done, push another release" is the standing authorization for
this session's tag and push. Run the `muberx-release` skill end to end:
version bump plus CHANGELOG heading, both gates, package smoke test,
commit, push, tag, push the tag, and verify the workflow run and the
release asset before declaring done.

- A docs-only or skill-only session still gets a release, labeled
  "internal" in the CHANGELOG (the <version>- precedent).
- Never re-cut a published tag; the bump always produces a new version,
  and a new prerelease for the same base takes the next suffix number.
- The tag-triggered workflow is the only publisher; never `gh release create`.
- If the push path is blocked (section 1), leave the commits and tag local
  and document the blocker in the handoff.

## 5. Handoff

The final reply is the user's re-entry point and contains:

- What was done, per requested task item.
- The decisions made, compactly, pointing at `docs/DECISIONS.md`.
- Anything left pending that needs the user (credentials, in-game
  verification, a pick like the icon): stated as pending items with
  what unblocks them, never as questions.
- Release info: version, tag, workflow run, release URL - or the reason no
  release was cut.

No open questions. The session ends with everything decided or explicitly
parked.