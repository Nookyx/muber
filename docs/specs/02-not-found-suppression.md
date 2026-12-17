# Item 2: "No player named ..." chat lines

Status: decided. The user confirmed the not-found lines appeared right after
login with no manual whispers, so this is a suppression bug. The suppression
machinery exists and is verified on paper; the playtest proved it did not
fire. Design below is now fixed; see "Decision" under Open questions.

## Requirement

The player should not see `No player named '<name>' is currently playing.`
lines in chat for stale peers from a previous session. Playtest evidence:
`No player named 'Herrb Ert' is currently playing.` and
`No player named 'Ichna Schkot' is currently playing.` Both are 0.10.0-era
peers persisted in `MuberDB` from before the upgrade.

## Current behavior (grounded)

### The scenario

1. `MuberDB.network.candidates` and `MuberDB.network.offline` persist across
   sessions (`Core/Database.lua:26-31`). The playtest peers were learned as
   0.10.0 peers and survived into 0.11.0-beta.4.
2. At login, `WhisperRound("full")`
   (`Muber.lua:41,67`) whispers discovery candidates that are past the
   300-second offline cooldown (`Core/Constants.lua:30,71`).
3. The game replies `No player named 'Herrb Ert' is currently playing.`
   through `CHAT_MSG_SYSTEM` when the whisper target does not exist.
4. Muber should suppress that line. It did not.

### The suppression machinery (exists, looks correct)

- `Transport.RememberWhisperAttempt`
  (`Core/Net/Transport.lua:298-312`) records
  `recentWhispers[NameKey(target)] = { text, time }` at send time; `SendRaw`
  calls it for every whisper (`Core/Net/Transport.lua:333`).
- `Discovery.OnSystemMessage`
  (`Core/Net/Discovery.lua:617-631`) receives `CHAT_MSG_SYSTEM`:
  - a match clears the recent whisper and records a 10-second
    `suppressedNotFound[message]` receipt;
  - a receipt match within 10 seconds returns true, which suppresses the
    line;
  - `ShouldSuppressNotFoundMessage` (`Core/Net/Discovery.lua:607-615`) also
    matches the exact `No player named '<name>' is currently playing.`
    format within the 20-second `WhisperNotFoundWindow`
    (`Core/Constants.lua:86`).
- The chat filter path: `Transport.InstallFilters`
  (`Core/Net/Transport.lua:570-600`) registers
  `CHAT_MSG_SYSTEM` through `ChatFrameUtil.AddMessageEventFilter` under
  pcall, and the handler returns true to suppress.

### Harness gaps that hid the failure

- The harness chat filter registry is a no-op
  (`tests/harness.lua:620`): `ChatFrame_AddMessageEventFilter` does nothing,
  so the filter path is never exercised by tests.
- The harness not-found simulation
  (`tests/harness.lua:531-546`) embeds the whisper target into
  `"No player named '<target>' is currently playing."` and delivers it only
  to the addon's own handler, never through a filter registry.
- The only not-found test (`tests/network_test.lua:82-98`) asserts offline
  back-off, not suppression.

So the entire suppression feature has zero end-to-end test coverage.

## Open hypotheses for why it failed in play (unranked)

- (a) Filter registration silently failed: `pcall(add, "CHAT_MSG_SYSTEM", ...)`
  swallows the error and `filtersInstalled = true` is set unconditionally
  (`Core/Net/Transport.lua:597-599`). If the add failed, no filter exists and
  the message shows.
- (b) The `canaccessvalue(...)` gate in the client filter pipeline
  (`ChatFrameFilters.lua:115-119`, forever flavor) skips the callback if any
  `CHAT_MSG_SYSTEM` argument is a secret value; the filter never runs.
- (e) The message was displayed through a path that never consults filters.
- (f) The whispers were player-generated (someone manually tested whispering
  those names), in which case the current design deliberately keeps those
  lines visible. This is not a bug but a design-change request.

Not viable: (c) realm-suffix name mismatch (both peers are same-realm);
(d) handler ordering (both filter and event paths are covered by the design).

## Design (draft, pending the clarifying question)

1. Answer the clarifying question first (see below). If (f): the requirement
   changes from "bug" to "policy" and the design is a new option, not a fix.
2. Regardless of the outcome, close the harness gaps so the behavior is
   testable:
   - a real filter registry in `tests/harness.lua`:
     `ChatFrame_AddMessageEventFilter` stores handlers per event; the
     not-found simulation runs registered filters and honors a true return;
   - a suppression test in `tests/network_test.lua` that whispers a stale
     peer and asserts the chat text never appears in the frame, both with
     and without the filter registry populated.
3. Harden the production path:
   - `InstallFilters`: only set `filtersInstalled = true` when the pcall
     succeeded; on failure, retry on the next `Maintain` tick and record a
     diagnostic counter.
   - Consider a belt-and-braces fallback: when `OnSystemMessage` recognizes
     a not-found for a recent whisper and the message was NOT suppressed via
     filter, the handler cannot retract an already-displayed line, but it can
     log a Diagnostics counter so the next playtest identifies the failing
     link. (Diagnostics module already has the counter pattern.)
4. Do not widen suppression beyond the current exact-match policy without
   the user's decision: suppressing ALL `No player named` lines would also
   hide genuinely useful feedback (typo'd manual whispers).

## Decision (user, this session)

The not-found lines appeared right after login with no manual whispers, so
hypothesis (f) is ruled out: this is a genuine suppression bug. Proceed with
the design above (close harness gaps, harden `InstallFilters`, add a
diagnostics counter, add an end-to-end suppression test). The exact failing
link among (a)/(b)/(e) is still unconfirmed, so the diagnostics counter is
the mechanism that will identify it on the next playtest.

## Out of scope

- Changing the 20-second window or the exact-match policy (only with user
  decision).
- Purging 0.10.0 peers from `MuberDB` on migration (possible separate
  improvement; not requested).

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` must both pass.