# 13 - Unresponsive peers re-probed every 60 seconds

Status: parked (per the user's instruction; root-cause confirmation awaits
the user's `/muber debug` output. Diagnostics for the confirmation land in
the beta.6 round; the proactive back-off design below is REJECTED as the
fix - see "Requirement change").

## Playtest report (beta.5)

> "when whispering to a player that does not seem to be online, I keep getting
> "player not found" messages from muber every 60 seconds or so. I have seen
> this happen with players that did respond once in the past but seem to be
> offline now, for example "Herrb Ert" and "Ichna Schkot". Maybe we can do
> some kind of exponential backoff for these players, or at least stop probing
> them after a while?"

## Requirement change (user, this round)

> "These failed whisper messages should not be visible the the player at all.
> Backoff would only delay how often they are seen. If you can't fix it, park
> this item and write down what needs to be done to investigate. If you need
> to add debug logging for this specifically, do that. I can also run commands
> ingame for debugging purposes if that helps. I think a filter fix should be
> contained in the final solution."

Consequences:

- The requirement is **never visible**, not "less often". Proactive back-off
  is rejected as the fix: it would only reduce how often the lines appear,
  never eliminate them, and the user explicitly rejected that shape.
- If the line cannot be fixed addon-side, park the item with a written
  investigation plan (done below) and add the debug logging needed to
  confirm the root cause (done: `secretNotFoundSuspected` correlation
  counter, printed by `/muber debug`).
- A filter fix belongs in the final solution. The existing filter is verified
  correct for readable lines (end-to-end test: "the not-found line for a
  Muber whisper is hidden from chat"); the open question is whether the line
  arrives readable at all.

## Mechanism grounded in the code

- `direct` peers (a client that replied to a Muber whisper at least once) are
  re-whispered every round: `WhisperRoundGap = 60` and `QueryGap = 45`
  (`Core/Constants.lua`), so the `QueryGap` check at
  `Core/Net/Discovery.lua:356` always passes for direct peers.
- Each probe resets `lastQueryAt` (`Discovery.lua:405`), so the silence-based
  candidate expiry (`ExpireSilentCandidates`, `Discovery.lua:643`) never
  reaches its 300-second threshold for direct peers.
- The `maxed` cap (`Discovery.lua:459`) and `Probe` cap (`Discovery.lua:394`)
  both explicitly skip `contact`/`direct` peers - there is no attempt counter
  for them.
- The only path that removes a direct peer is a readable not-found chat line:
  `MatchRecentNotFound` (`Discovery.lua:588`) -> `MarkOffline`
  (`Discovery.lua:554`), which removes the peer and sets a 300-second
  `OfflineCooldown`. If that line never matches, the peer is re-probed every
  60 seconds forever.
- `OnSystemMessage` (`Discovery.lua:617`) counts secret (unreadable) chat
  lines via `issecretvalue` and returns `false` for them, so a secret
  not-found line cannot mark the peer offline.

## Root cause: CONFIRMED at the engine level (canaccessvalue gate)

Blizzard's shipped Forever source confirms that **no addon filter can ever
suppress a chat line whose event arguments are secret values**:

- Every filter registered through the chat-message filter registry is wrapped
  by `registry:AddFilter` (`Interface/AddOns/Blizzard_ChatFrameBase/Shared/
  ChatFrameFilters.lua:112-124`):

  ```lua
  local function ApplyFilter(chatFrame, event, ...)
      if canaccessvalue(...) then
          return callback(chatFrame, event, ...);
      end
  end
  ```

  When any event argument fails `canaccessvalue` (a secret value), the
  callback is skipped silently - the filter never runs, so it cannot match or
  hide the line. The line still renders in the chat window because rendering
  happens client-side from the event data itself.
- `ChatFrame_AddMessageEventFilter` (the deprecated alias Muber uses) inserts
  into the same registry (`Deprecated_ChatFrame.lua:51`), so it carries the
  same gate. There is no alternative registration surface.
- Conclusion: a visible not-found line means either (a) the line's arguments
  are secret values (filter skipped by design, no addon-side fix exists), or
  (b) the event never reached the filter pipeline for another reason. The
  beta.5/beta.6 diagnostics discriminate between the two.

## What lands in the beta.6 round (diagnostics only)

- `Discovery.OnSystemMessage` correlates a secret system line with a Muber
  whisper: if a secret `CHAT_MSG_SYSTEM` line arrives while any entry in
  `Transport.recentWhispers` is within `WhisperNotFoundWindow` (20s), the new
  counter `NS.State.secretNotFoundSuspected` increments. A secret line that
  arrives right after a Muber whisper is a suspected (unreadable) not-found
  response: the filter cannot see it and `MarkOffline` never runs, so the
  peer keeps being re-probed.
- `/muber debug` prints the counter next to the existing secret-line count.
- Harness: `issecretvalue` stub (sentinel-table representation) plus
  `client:systemSecretText(text)` injection and a `secretNotFound` client
  option for the whisper simulation, so the full chain is testable offline.

## Investigation plan (what the user's `/muber debug` output decides)

Run `/muber debug` after seeing a visible not-found line, and read:

1. **"Secret system lines right after a Muber whisper (suspected not-found):
   N"**
   - `N > 0`: confirmed - the line arrives as a secret value. The filter is
     never called (canaccessvalue gate); no addon code can read, match, or
     suppress it. Final-solution options, in order:
     - Report to the Forever client team: the not-found line should be
       readable (or the whisper-to-unknown path should not fire for addon
       whispers). This is the only true "never visible" fix.
     - If the engine cannot change: the lines are unavoidable for stale
       peers; the only addon-side mitigation is reducing probe volume
       (back-off), which the user rejected as insufficient. Park and
       revisit with the user.
   - `N == 0` with **"Unreadable (secret) system chat lines seen: 0"** too:
     the event never reached the addon's CHAT_MSG_SYSTEM handler at all, or
     the line is not a CHAT_MSG_SYSTEM line. Next step: check whether the
     visible line's exact text matches `ERR_CHAT_PLAYER_NOT_FOUND_S`
     formatted with the peer name (a different wording means a different
     source, e.g. the player's own manual whisper or a mail bounce).
   - `N == 0` but the secret-line counter `> 0`: secret lines exist but none
     correlated with a whisper window; the visible not-found line likely has
     a different origin than the Muber probe.
2. **Peer sections**: do the affected names ("Herrb Ert", "Ichna Schkot")
   appear under "Offline/back-off contact" or "Direct Muber client"?
   - Under "Direct Muber client": `MarkOffline` never ran for them (the
     reactive path is dead for these peers) - consistent with the secret
     hypothesis.
   - Under "Offline/back-off contact": the reactive path worked at some
     point; the re-probe storm would then be a cooldown-expiry issue instead
     (`OfflineCooldown` = 300s vs the 60s round), which is a different fix.
3. **Chat filters line**: `installed (attempts N, failures 0)` confirms the
   filter registration itself is healthy; a visible line with an installed
   filter and a readable text would be a genuine filter bug to chase in
   `Transport.AddonNotFoundFilter` (the matcher is covered by the
   end-to-end suppression test, so this is the least likely branch).

## Rejected design (kept for history)

The previously proposed proactive per-peer back-off (N=2 consecutive silent
probes, then 5/15/60 min schedule) is **rejected**: it delays but does not
eliminate the visible lines, which the requirement change rules out as the
fix. It may be revisited only if the user accepts visible lines for stale
peers after the engine-level investigation concludes.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` must both pass.