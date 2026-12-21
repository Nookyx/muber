# Decision log

Decisions made without the user present, per the `implement-unattended`
skill (`.agents/skills/implement-unattended/SKILL.md`). A working
surface, not an archive: it only holds unresolved decisions from the
current open cycle, and its normal state is the "No entries yet." footer
below. When the user confirms or declines an entry, the entry is removed
(its durable facts move to `docs/specs/KNOWLEDGE.md` or the relevant
spec first); an unattended iteration starts a fresh cycle.

Entries are appended at the bottom, oldest first, one per decision. Each
entry carries:

- **Decision:** what was chosen.
- **Alternatives:** the options considered, each with its 1-10 rating.
- **Why:** the grounding that decided it.
- **Revisit:** how the user can change or undo it later.

## 2026-12-21: MUB-13 beta.7 minimap construction (unattended run)

- **Decision:** rebuild the minimap button on the full ForeverDungeonJournal
  construction (20x20 background disc 136467 + 20x20 icon child drawing the
  faction portal atlas via pcall-guarded `SetAtlas(atlas, false)`, inside the
  existing 54x54 TOPLEFT(-1,1) ring), and implement the press shrink as a
  texture-size change (20x20 idle, 18x18 held) wired to OnMouseDown/OnMouseUp
  plus an OnDragStop reset. Fallback when SetAtlas is missing: the button's
  own full-button `SetNormalAtlas` (the beta.6 path).
- **Alternatives:**
  - LibDBIcon's exact coord-inset press recipe (idle draws an inset region,
    held draws the raw region): 6/10. It needs the atlas cell's sheet-normalized
    coords at runtime, and Forever's `GetTexCoord()` returns 8 values with
    semantics I cannot verify offline; a wrong guess would render the wrong
    sheet region in-game, invisible to the offline gates.
  - Keep the 31x31 full-button atlas and only shrink it on press: 4/10. It
    keeps the beta.6 overflow composition the user already rejected.
  - FDJ's static 0.08/0.92 texcoord inset on the icon: 3/10. That inset trims
    standalone INV_ icon borders; the atlas cells have natural padding (the
    28x27 glyph in the 32x32 cell was measured on the Forever export), so the
    inset would crop the portal glyph.
- **Why:** the user said to copy how other addons do it; FDJ is the
  Forever-native addon. Pixel measurement of the exported ring (136430) proved
  the ring art is off-center in its canvas and FDJ's geometry compensates, so
  the beta.6 complaint was the 31x31 icon overflowing the ring, not the ring
  placement. The size-based press shrink produces the same visible effect as
  LibDBIcon's coords (held icon ~10% smaller) with no unverifiable API
  dependency; `Texture:SetSize` is a region operation, not protected, so it
  runs ungated like LibDBIcon's handlers.
- **Revisit:** the user can reject the construction in the beta.7 playtest;
  reverting to full-button art is a one-block change in `Ensure()`. The press
  sizes are `MinimapLayout.IconSize`/`PressedIconSize` constants.
## 2026-12-21: MUB-14 addon-list icon is the `dungeon` minimap atlas (unattended run)

- **Decision:** replace `## IconAtlas: portalblue` with `## IconAtlas:
  dungeon` in `Muber.toc` (the Blizzard minimap dungeon marker, 50x50 cell in
  `interface/minimap/objecticonsatlas.blp`, sheet 1121272, verified present on
  the Forever atlas index).
- **Alternatives:**
  - Wait for the user's in-game preview pick (the spec's original gate):
    3/10 under unattended authorization. The user likes "the swirl icon that
    is used on map addons to show where dungeons"; `dungeon` is the closest
    pinnable Blizzard asset to that description (marker-style, neutral,
    non-faction, non-city-bound), and the spec itself could not identify a
    single standard swirl asset. Shipping it gives the user something
    concrete to confirm or reject in the addon list after a full client
    restart.
  - A file icon (`inv_netherportal`, a swirl color, cyclone): 5/10. The
    `portalblue` family was the rejected status quo's neighbor, and the file
    icons need `## IconTexture:` plus path fragility; the atlas directive is
    already in use and resolution is index-backed.
- **Why:** the user's stated taste (map-addon dungeon markers) maps most
  directly onto Blizzard's own `dungeon` minimap marker; it is neutral and
  verified on the target client. A TOC icon change needs a full client
  restart (not `/reload`) to appear in the addon list, and Muber is installed
  as a copy in the Forever AddOns folder, so the reinstall/restart is part of
  the user's next playtest.
- **Revisit:** if the user rejects `dungeon` after seeing it in the addon
  list, the remaining grounded candidates are in the MUB-14 spec's preview
  section (swirl files, `dungeonskull`, portal files); swapping the one TOC
  line is trivial.

## 2026-12-21: MUB-21 disconnect leaves MuberNet for real (unattended run)

- **Decision:** `/muber disconnect` becomes a real channel leave.
  `Transport.Disconnect` calls the bare legacy global `LeaveChannelByName`
  (pcall-guarded, bare name first, then the `GetChannelName` display name)
  and sets a persistent `Transport.disconnected` flag that `CheckChannel`
  honors, so neither the 5s maintenance ticker nor `SendChannel`'s join
  retry can re-join behind the user's back. `/muber on`, `/muber connect`,
  `/muber join`/`retry` and the Start offering button re-join through
  `Transport.Reconnect`, which clears the flag AND the automatic join-fail
  throttle (an explicit reconnect is due now, so it must not wait out the
  10s gap from a recent automatic attempt). The user-facing print and the
  `/muber` help line say so: disconnect leaves, `/muber on` rejoins.
- **Alternatives:**
  - Leave the channel without a persistent flag and rely on presence being
    off: 4/10. The maintenance ticker calls `CheckChannel(true)` every 5s
    and would re-join immediately; the user asked for a real leave.
  - Keep the client joined and only mute traffic: 3/10. Peers would keep
    seeing the listing and the status dot would keep showing Connected -
    exactly the beta.6 defect.
  - Route the leave through a C_ChatInfo namespace call: 2/10. No
    `C_ChatInfo.LeaveChannelByName` exists on Forever; Blizzard's own
    `/leave` and ChannelList call the bare global with a plain name.
- **Why:** the beta.6 playtest found `/muber disconnect` left the client
  joined to MuberNet (the ticker re-joined), so the status indicator kept
  showing Connected. `LeaveChannelByName` is a bare global on Forever
  (verified via the API diff and Blizzard's own SlashCommands/ChannelList
  usage). `Discovery.Maintain` already checks `PresenceMod.IsEnabled()`, so
  disconnect also pauses discovery without extra wiring. The harness grows a
  `LeaveChannelByName` model with display-position renumbering so the whole
  leave/rejoin cycle is testable offline.
- **Revisit:** if the in-game re-check on beta.7 shows the channel persisting
  (e.g. `LeaveChannelByName` failing on the real client), the fallback is to
  keep the flag and additionally refuse outbound sends while disconnected;
  the flag already blocks automatic re-joins either way.

## 2026-12-21: MUB-22..MUB-26 filing and design picks (unattended run)

- **Decision:** file the five beta.6 playtest asks as MUB-22..MUB-26 with
  these design picks, then implement them in this run.
  - MUB-22 (version warning): new `Core/Net/VersionCheck.lua` copying
    ForeverDungeonJournal's VersionCheck mechanics (login broadcast after 8s,
    `GROUP_ROSTER_UPDATE` growth broadcast, 10s send throttle, 3-day per-peer
    memory, 1-5s jittered replies). New packet kind `V` added to
    `Inbox.VALID_KINDS`/`CHANNEL_KINDS`; old clients drop unknown kinds
    silently, so the wire stays compatible (hard rule 13). Version compare
    extracts all numbers from the version string and compares element-wise.
    DB: `versionNotified[peerKey] = {version, at}`, `schemaVersion` 12 -> 13.
  - MUB-23 (rider offer removal): keep R-message field position 3 but change
    its semantics to the listing's advertised price; drop the `tipEdit` UI and
    the `tip` parameter; old tip-carrying messages keep parsing.
  - MUB-24 (decimal prices): accept `.` or `,` as the decimal delimiter,
    normalize comma to dot, 2-decimal rounding. `SetNumeric(true)` is
    replaced by a custom edit-box filter because the numeric flag blocks
    `.`/`,`. Wire degradation for old clients is accepted and stated
    explicitly: their parser drops fractional entries, integer prices are
    unchanged.
  - MUB-25/26 (auto-whispers): plain chat whispers via
    `SendChatMessage(text, "WHISPER", nil, target)` rather than new addon
    packet kinds through the Transport outbox.
- **Alternatives:**
  - MUB-22 via a G (heartbeat) field extension: 4/10. It would put a
    third-party-facing field on an existing packet every old client parses,
    and the FDJ-style separate kind keeps the existing packets byte-identical.
  - MUB-25/26 through `Transport.SendWhisper` addon messages: 6/10. It keeps
    everything inside Muber's own protocol, but a plain chat whisper is
    readable by non-Muber peers, costs no kind/prefix budget, and matches
    what a human player would type; the outbox path was kept as the fallback
    if chat sends prove problematic in-game.
  - MUB-24 keeping integer-only prices with a silver hint in the UI: 3/10.
    The user explicitly ruled out `(50s / 1g)` style notation.
- **Why:** all five are direct asks from the beta.6 playtest
  (2026-12-21). The FDJ VersionCheck file is installed on the user's client
  and was read in full, so the mechanics are grounded, not invented. The
  chat-whisper pick avoids protocol churn on a release that already adds one
  new kind, and the lockdown guard follows the existing
  `Transport.IsLocked` nil-guarded pattern.
- **Revisit:** the user can reject any of the five in the beta.7 playtest;
  the version-warning kind and the auto-whisper texts are isolated
  (`VersionCheck.lua`, two call sites in `PortalServices.lua`), so reverting
  any of them is a small, local change.

## 2026-12-21: MUB-22 implementation refinements (unattended run)

- **Decision:** implement the version check with four refinements on top of
  the filed design (the entry above), all decided while writing
  `Core/Net/VersionCheck.lua` and its seven tests:
  1. The V packet carries the faction in field 3
     (`{"V", ProtocolVersion, factionCode, version}`), so Inbox's existing
     faction check applies as-is with no kind-specific Inbox logic.
  2. Keep-alive semantics: re-hearing the same newer version refreshes the
     remembered `at` without re-warning; a version change re-warns once and
     updates the record.
  3. The login scan re-warns still-newer peers WITHOUT refreshing `at`, so
     expiry is measured from the last real warning, not from the scan.
  4. A session-scoped `answeredPeers` dampener: an equal-or-older peer gets
     exactly one version reply per session (never cleared), which breaks the
     same-version ping-pong during `T.settle`.
     Refinement 4 was superseded on 2026-12-21 by the FDJ-model redesign
     entry at the bottom of this file: newer-only replies remove the
     ping-pong the dampener existed to break, and `answeredPeers` is gone.
     Refinements 1-3 still stand.
- **Alternatives:**
  - Version in field 2 with a faction-check bypass for V: 4/10. It needs a
    special case in Inbox's route validation for one kind; the
    faction-in-field-3 layout reuses the existing check with zero Inbox
    logic changes beyond the kind registration.
  - Record on first hearing only, no keep-alive refresh: 5/10. A three-day
    memory that expires while the newer peer is still seen daily would
    re-warn every three days; refreshing on each hearing ties expiry to
    actual visibility.
  - Time-based dampener for replies instead of the session set: 6/10. A time
    window needs another clock read and still allows bursts; the session set
    is simpler and the seven tests pin it exactly.
- **Why:** each refinement fell out of writing the module and its tests,
  which are all green (132/132); the dampener was required for the
  same-version exchange test to terminate under `T.settle`.
- **Revisit:** all four are local to `VersionCheck.lua`; the user can reject
  any of them in the beta.7 playtest without touching the wire or the DB.

## 2026-12-21: booking-response failure-line cleanup (unattended run)

- **Decision:** remove the `tostring(transport)` interpolation from
  `ReplyToRequest`'s send-failure message (commit 4f2a253). The local
  `transport` does not exist in that scope (undefined since the initial
  commit c19c867), so users saw "Could not send booking response: nil" on
  the failure path. The message is static text now.
- **Alternatives:**
  - Leave it alone: 4/10. It is a cosmetic defect on a user-visible failure
    path; the fix is one line with no wire or behavior impact.
- **Why:** found incidentally while reading the MUB-25/26 call sites;
  `SendBookingReply` returns a boolean only, so there is no transport detail
  to interpolate.
- **Revisit:** none needed; if a richer failure message is ever wanted,
  `SendBookingReply` can return a reason instead.

## 2026-12-21: MUB-22 version check redesigned to the FDJ messaging model (user-directed)

- **Decision:** redesign the MUB-22 version check to ForeverDungeonJournal's
  messaging model, per the user's explicit pick this session. This supersedes
  two recorded picks: the digit-sequence `ParseVersion` in the MUB-22..MUB-26
  filing entry above, and refinement 4 (the `answeredPeers` dampener) in the
  refinements entry.
  1. FDJ-style `ParseVersion`: only a bare `X.Y` or `X.Y.Z` is a version (at
     most 16 characters, major <= 99, minor and patch <= 999, copied from FDJ
     verbatim). A suffixed version like `0.13.0-beta.7` parses as nil, so a
     beta client neither announces nor warns nor answers, and peers ignore
     its announcements. The check stays dormant while Muber ships suffixed
     beta versions; the user explicitly accepted that.
  2. Newer-only replies: the newer side answers an older peer's announcement
     with a jittered copy of its own version; the older side warns once per
     peer and version, remembers it for three days, and never replies.
     Same-version peers stay fully silent. The ping-pong is removed at the
     source, so `answeredPeers` is gone entirely.
  3. Everything else stays: the per-peer 3-day `versionNotified` memory with
     keep-alive refresh, the login scan's prune-and-re-warn (now also
     pruning unparseable records), the 8s login broadcast, the roster-growth
     broadcast, the 10s throttle, the 1-5s jitter, and the send-time gates
     (parseable own version, presence enabled, not disconnected, faction
     available). The wire format is unchanged (`{"V", ProtocolVersion,
     factionCode, version}`), so the redesign is wire-compatible (hard rule
     13) and needs no schema bump.
- **Alternatives:**
  - Keep the digit-sequence parse and the dampener: 4/10. The user preferred
    FDJ's stricter model, and the dampener existed only to break the
    same-version ping-pong the two-way reply created.
  - Keep suffixed versions participating (`0.13.0-beta.7` as {0,13,0,7}):
    5/10. It would let beta builds warn each other, but the suffix-ordering
    question comes back, and the user picked FDJ's model where prerelease
    strings simply do not participate.
- **Why:** the user decided interactively on 2026-12-21 after comparing both
  models; the FDJ reference file was read in full. Implemented failing-first:
  six new behavior tests fail against the old module (red confirmed), three
  timing/gating tests pass against both, then `Core/Net/VersionCheck.lua` was
  rewritten to the FDJ model; gates green (134/134, check.lua ok).
- **Revisit:** everything is local to `Core/Net/VersionCheck.lua` and
  `tests/versioncheck_test.lua`; the user can reject any part in playtest.
  In-game proof needs two installs on pure `X.Y.Z` versions (suffixed betas
  are dormant by design); VERIFICATION.md section 12 carries the updated
  instructions.
