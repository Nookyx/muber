# Muber grounded knowledge

Facts discovered and grounded over time that MUST be retained so they do
not need to be re-analyzed: platform quirks, engine behavior, and design
decisions whose reasoning would otherwise be lost.

House rules for this file:

- Keep entries tight: one fact, one to three lines, plus the source
  (ticket id, CHANGELOG version, commit, or shipped-source file).
- Do not duplicate what already has a home: AGENTS.md rules, the
  `.agents/skills/muber-addon-workflow/references/` pages (taint,
  combat, secret values, testing gates), CHANGELOG. Link instead.
- Prune entries that become obsolete or stop mattering, but never one
  that explains why something is the way it is. The file must stay
  compact; if it grows past ~100 lines, merge or drop entries.

## Forever platform facts

- Chat lines whose event arguments are secret values cannot be suppressed
  by any addon filter: Blizzard's chat-filter registry gates every filter
  callback behind `canaccessvalue` (shipped source
  `Interface/AddOns/Blizzard_ChatFrameBase/Shared/ChatFrameFilters.lua:112-124`);
  the callback is skipped silently and the line renders anyway from the
  client-side event data. `ChatFrame_AddMessageEventFilter` inserts into
  the same registry, so there is no alternative registration surface.
  (MUB-1, beta.6/beta.7)
- `CHAT_MSG_ADDON` carries no guid and the client exposes no name-to-guid
  API, so addons cannot build guid-based chat filters. (MUB-1, beta.7)
- The addon-list `IconTexture` path `Interface\Icons\inv_12_mage_portal`
  did not resolve on Forever (the playtest showed the default question
  mark); `## IconAtlas:` is the verified surface. (beta.7)
- Forever has no `SetMotionScriptsWhileAllowed`; a disabled button can
  never show a tooltip. (beta.7)
- MinimapButtonButton collects a frame only when `frame:GetName()` is
  non-nil; unnamed addon frames are invisible to it. (beta.7)
- Forever's name APIs return two values: `UnitName`, `UnitFullName` and
  `UnitNameUnmodified` each return (firstname, surname); neither value
  alone is the display name and the second value is NOT a realm. The full
  display name is firstname .. " " .. surname. (MUB-2, field probe
  2026-12-18)
- Forever has no realm data: `GetRealmName` and `GetNormalizedRealmName`
  return empty strings and `GetRealmID` returns 0. Reading
  `UnitFullName[2]` as a realm yields the player's surname - that is
  exactly the "Realm identity: Ashbourne" bug. (MUB-2)
- Forever's geographic identity is `GetCurrentRegion` (3) /
  `GetCurrentRegionName` ("EU"). No client API exposes the faction
  ruleset (PVP/Normal/RP-PVP); `C_GameRules.GetActiveGameMode` /
  `GetCurrentGameModeRecordID` are content game modes, not rulesets.
  `Util.Ruleset()` therefore always returns nil on Forever and the
  helper/seed registry accepts only GLOBAL data. (MUB-2)
- `UnitFactionGroup("player")` on Forever returns (faction, faction),
  e.g. "Horde", "Horde"; retail returns (group, race). Muber reads only
  the first value. (MUB-2)
- Player identity key: since the MUB-2 fix, `Util.PlayerKey()` reads both
  `UnitName` return values and rejoins them, so on Forever it is the
  FULL-NAME key ("tinksashbourne"). Before the fix it was first-name-only,
  which was safe only because the Inbox self-echo guard ORs it with
  `IsPlayerName`, whose aliases cover both forms. (MUB-2, beta.12)
- Test-harness name shapes: the offline harness default client returns a
  single full name from `UnitName` and (name, realm) from `UnitFullName`;
  the `nameSplit` client option models the real Forever shape
  ((firstname, surname), empty realm strings, region name) and the MUB-2
  regression tests run against it. (MUB-2, beta.12)

## MUB-1: the "never visible" not-found goal (beta.14: clock-origin fix)

Beta.9 field data settled the secret/engine-wall question: the not-found
lines arrive PLAIN (ring-buffer verdict `[plain]`), the wording matches
`No player named 'X' is currently playing.` exactly, and both secret
counters read 0. The secret-value gating above is real platform behavior
but is NOT what blocks MUB-1: the lines are readable and suppressible
addon-side.

The single root cause is correlation failure: every line matched no
recent whisper, so `MarkOffline`/suppression never ran and the probe
storm continued. Ruled out by grounding: realm-suffix mismatch (Forever
has no realms, MUB-2) and table eviction (query pacing caps at 16 per
70s, far under the old 40-entry cap). Remaining suspect: the extractor
accepted only ASCII quotes; a modern client may emit UTF-8 curly quotes.
Beta.10 fixes that (quote-tolerant extractor), widens the window 20s to
60s, and splits the mismatch counter into extract-failed / whisper-
missing / whisper-stale so one playtest pins the cause.
Beta.12 field data looked like it pinned the cause on server latency:
extractor clean (not-readable 0), the one leaked line counted as
whisper-stale, and the suspect-streak bound put the response at
60-120s. Beta.13 widened WhisperNotFoundWindow to 180s on that
theory. Both readings were wrong; the "60-120s latency" never
existed. The real root cause (identified 2026-12-18; present since
the initial commit c19c867) is a clock-origin mismatch:
Transport.RememberWhisperAttempt stamped whisper attempts with
GetTime() (seconds since boot), while Discovery.MatchRecentNotFound
correlates with time() (Unix epoch), about 1.8e9 larger. The window
comparison (now - attempt.at <= WhisperNotFoundWindow) was therefore
always false: no line was ever hidden, the reactive
MarkOffline(NOT_FOUND) never ran, and every Muber not-found line fell
into the stale bucket. The "stale=1 / latency" signature was an
artifact of that mismatch, not a measurement. The beta.12 drop in
visible lines came from the B1 freshness gate and the SILENT/NO_REPLY
budgets reducing whisper volume, not from the window. Beta.14 stamps
whisper attempts with UtilMod.Now() (epoch, the clock every reader
uses) while Transport keeps GetTime() for its internal pacing, and
reverts the window to the reasoned 60s (the 180s widening rested on
the misread latency). The test harness now models the two clock
origins (time() = GetTime() + a fixed epoch offset), so a cross-clock
regression fails loudly instead of passing in tests and leaking in
game. Trade-off (unchanged, now at 60s): a manual user whisper to a
name Muber probed within the window is hidden; the failure mode is a
missing line, not wrong data.

- User decision (beta.10): user-caused not-found lines stay visible;
  no candidate-table fallback suppression.
- Proactive back-off (N silent probes, then a 5/15/60 min schedule) was
  rejected by the user as insufficient: it delays but does not eliminate
  the visible lines.
- Current bounded behavior: a trusted silent peer gets at most one probe
  per silent episode, then goes offline with reason `SILENT` and a
  five-minute cooldown; inbound traffic or rediscovery restores it with
  a fresh budget. The first line of an episode may still be visible.
- Full investigation, the branch-by-branch `/muber debug` revisit
  playbook, and the rejected design:
  `git show 59fd533:docs/specs/13-not-found-reprobe-storm.md`.