# 13 - Unresponsive peers re-probed every 60 seconds

Status: open (root cause pending playtest diagnostics; fix direction
proposed below).

## Playtest report (beta.5)

> "when whispering to a player that does not seem to be online, I keep getting
> "player not found" messages from muber every 60 seconds or so. I have seen
> this happen with players that did respond once in the past but seem to be
> offline now, for example "Herrb Ert" and "Ichna Schkot". Maybe we can do
> some kind of exponential backoff for these players, or at least stop probing
> them after a while?"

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

## Root-cause hypotheses (pending diagnostics)

The visible not-found lines prove the chat line arrives but is not being
consumed by either `AddonNotFoundFilter` (Transport) or
`MatchRecentNotFound` (Discovery). Two candidate breaks:

- (a) **The line is a secret value on this client.** `OnSystemMessage` guards
  on `issecretvalue` and bails; the chat filter may likewise be skipped or
  unable to read the text. beta.5 added the diagnostics counter for exactly
  this case ("Unreadable (secret) system chat lines seen: N") - the playtest
  output will confirm or rule this out.
- (b) **The filter pipeline skips filters for secret arguments.** If the
  Forever chat-message filter pipeline does not call registered filters when
  any argument is secret (`canaccessvalue`-style gating), the readable-text
  filter never runs even though the line is visible in the chat window
  (rendered client-side).

Either way, the current design (reactive offline marking via chat line) is
fragile: one unreadable line type defeats it.

## Fix direction

Make back-off **proactive and line-independent**, so it works whether or not
the not-found line is readable:

- Track consecutive failed probes per direct peer (probe sent, no reply
  within `WhisperNotFoundWindow`, no reply to the follow-up probe either).
- After N consecutive failures (proposed N = 2), apply an exponential back-off
  schedule to that peer instead of the flat 60-second round (proposed: 5 min,
  then 15 min, then 60 min, resetting on any successful reply).
- Keep the existing reactive `MarkOffline` path as a fast path when the line
  IS readable; the back-off is the safety net for when it is not.
- Respect the existing pacing constants (`NS.Network`); the back-off schedule
  is additive pacing, not new traffic.

## Open questions for the user

1. `/muber debug` output: the secret-line counter and the chat-filter status
   lines decide which hypothesis is right and whether the filter itself needs
   a fix too.
2. Do the affected names appear under "Offline/back-off contact" or
   "Direct Muber client" in the debug dump?
3. Preferred back-off shape: exponential (5/15/60 min) or a flat long gap
   (e.g. 15 min) after N failures?