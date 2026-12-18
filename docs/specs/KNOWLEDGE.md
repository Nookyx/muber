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

## MUB-1: the "never visible" not-found goal (beta.10: correlation fix)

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