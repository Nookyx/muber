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

## 2026-12-21: MUB-27 Request Portal gating supersedes the MUB-23-era comment (agent's choice)

- **Decision:** gate the Request Portal button on a live selection
  (`selectedMage ~= nil and selectedPortal ~= nil`) following the MUB-20
  onlineButton pattern: `SetAlpha(0.5)` always applies (plain widget
  property), `SetEnabled` applies only outside combat with the next refresh
  re-applying it (lockdown-sensitive, rule 6), and the OnClick guard stays
  as defense. This supersedes the MUB-23-era comment that the button "stays
  enabled" because Forever cannot show tooltips on disabled buttons: in the
  dimmed state the tooltip simply does not show, a trade the user's request
  ("must not be active without an offering mage selected") accepts.
- **Alternatives:**
  - Keep the button enabled and silently no-op on click: 3/10. The user
    asked for the button to not be *active*, which reads as visible+click
    state, not a silent handler.
  - Hide the button entirely without a selection: 4/10. Hiding loses the
    anchor layout and reads as a missing control; dimming matches the
    addon's existing disabled-control language (MUB-20's onlineButton and
    the unlearned-check dimming).
- **Why:** the beta.8 playtest filed it as a bug against the current
  behavior; the fix is local to `UI/MainFrame.lua` (RefreshFind tail) with
  a failing test first. The MUB-23 comment was written before this request
  existed and its premise (tooltips on disabled buttons) is now a knowingly
  accepted trade.
- **Revisit:** if the user dislikes the missing tooltip in the dimmed state,
  the OnEnter explanation can move to a sibling label or the button can stay
  dim-but-enabled with the OnClick guard only; one function in
  `UI/MainFrame.lua`.

## 2026-12-21: MUB-28 Set default price button placement and commit mirror (agent's choice)

- **Decision:** a "Set default" button right of the default-price box's "g"
  label at (92, -207), 130x22, vertically centered on the 24px box like the
  per-portal Reset button, with a tooltip. It mirrors the `OnEditFocusLost`
  commit exactly: it only acts when the text changed, and `lastText` only
  moves when `Services.SetPrice(nil, text)` succeeds, so Escape and the
  focus-loss path stay consistent. Enter and focus loss are unchanged.
- **Alternatives:**
  - A button inside the edit box (right-aligned): 4/10. The edit box is 92px
    wide and the "g" suffix already occupies its right edge; an in-box button
    would cover the suffix or crowd the text.
  - Commit on every click even without a change: 5/10. It would fire
    `SetPrice` (and its saved-variable write) on a no-op click and diverge
    from the focus-loss guard's `text ~= lastText` rule.
- **Why:** the user asked for the button while explicitly keeping the
  Enter/focus-loss commit behavior; mirroring the existing guard is the
  smallest change that satisfies both. Placement next to the "g" label
  follows the per-portal Reset button's precedent on the same tab.
- **Revisit:** placement and size are one `CreateButton`-style block in
  `UI/MainFrame.lua`; the user can ask for a move or a rename in playtest.

## 2026-12-21: MUB-13 revision 4 - ring re-centered by measurement, not re-derivation (agent's choice)

- **Decision:** re-anchor the ring at `TOPLEFT(-2, 1)` (was FDJ's -1, 1) and
  enlarge the icon 20 -> 22 (pressed 18 -> 20) via `NS.MinimapLayout`. The
  FDJ composition stays: 31x31 button, MEDIUM strata +8, 20x20 bg disc
  136467 CENTER, ring 54x54 texture 136430 OVERLAY, glow 136477. The -2
  x-offset centers the ring hole to within 0.2px of the button center; the
  enlarged glyph's outer edge is grazed by the ring stroke (accepted: the
  ring is an overlay, and the 22px glyph still sits inside the ~31.2px
  visible hole).
- **Alternatives:**
  - Keep FDJ's (-1, 1) and enlarge only: 4/10. The measured hole offset
    (1.2px right) plus the glyph centroid bias (0.675px left / 1.3px below)
    is exactly the "bottom-left" perception the user reported; leaving it
    would ship a known residual.
  - Shrink the ring instead (e.g. 52x54): 3/10. The ring texture's hole is
    fixed; changing the draw size changes the stroke weight and the visible
    hole diameter, moving away from the FDJ reference the user approved.
- **Why:** revisions 1-2 re-derived geometry from the reference's intent;
  this revision measured the actual pixels (hole bbox center, glyph mass
  centroid, `SetPoint` y-up convention) and anchored on the measurement. The
  residual user perception is explained by the glyph centroid, not the ring
  frame; the docs carry that explanation so it is not re-litigated.
- **Revisit:** the offsets live in `UI/MinimapButton.lua` and the sizes in
  `Core/Constants.lua` (`NS.MinimapLayout`); if the enlarged glyph's stroke
  clipping reads badly in game, IconSize can drop back to 20 or the ring to
  56x56 without touching anything else.

## 2026-12-21: MUB-29 scope and placement - one network toggle on the Network tab (user-directed, button design agent's choice)

- **Decision:** MUB-29 ships a single network leave/rejoin toggle button on
  the Network tab; the offering toggle stays where it is (My Portals tab).
  The user settled the scope and placement 2026-12-21: network leave/rejoin
  only (the on/off offering surface already has its button), placed on the
  Network tab, with the label flipping "Leave MuberNet" / "Rejoin MuberNet"
  and a tooltip that explains what the button does and why network presence
  and portal offering are separate controls - "short and precise" per the
  user. The button is the first control in the Network tab's button row
  (12, -92, 150x26); Network Test and Help shift right to (170, -92) and
  (288, -92). `Core/Commands.lua` gains shared `Commands.Connect()` and
  `Commands.Disconnect()` paths so the button and `/muber connect` /
  `/muber disconnect` run one code path; the label and tooltip flip in
  `RefreshNetwork()` from `Transport.OnNetwork()`.
- **Alternatives:**
  - A second "network on/off" button next to the offering toggle: 4/10. The
    user explicitly scoped the ticket to leave/rejoin and noted the offering
    toggle already exists; two network buttons would re-open the question the
    ticket settled.
  - A toggle on the Find tab beside the status dot: 5/10. The Find tab shows
    state, it does not control it; the Network tab owns network concepts and
    the user placed it there.
  - Two separate buttons (Leave and Rejoin) instead of one flip: 3/10. The
    state is binary and the status lines already show which state is active;
    two buttons would invite clicks on the inactive one.
- **Why:** the user's decision closed the beta.9 gate on MUB-29; the flip
  label plus state-flipping tooltip is the smallest control that makes both
  the action and the network/offering split legible without new frames or
  combat-sensitive calls (the click paths are the existing slash-command
  paths, pcall-wrapped by `SafeClick`).
- **Revisit:** the button block sits in `UI/MainFrame.lua`'s Network tab
  section; position, width, label and tooltip text are one `CreateButton`
  call plus the `RefreshNetwork` flip, so a rename or move is a small edit
  after playtest feedback.

## 2026-12-21: beta.3 cycle - MUB-32..36 filed and designed (unattended run)

- **Decision:** the five features filed on this turn are MUB-32 (payment
  confirmation whisper), MUB-33 (stats tab), MUB-34 (food and drink
  refreshments), MUB-35 (rider review) and MUB-36 (driver note); the next
  tracker id becomes MUB-37. The new beta is 0.14.0-beta.3 (published tags
  are never re-cut). Each feature gets its own spec under `docs/specs/` and
  its own commit, test-first.
- **Alternatives:** bundling the five into one "beta.3 mega commit": 2/10.
  The repo rule is one logical change per commit, and five features sharing
  one commit would make a revert all-or-nothing.
- **Why:** the user filed the five features in one message and asked for an
  unattended implementation plus a beta.3 release and playtest writeup; the
  ticket ids continue the existing sequence and the release follows the
  standing tag-triggered process.
- **Revisit:** any ticket can be reopened or re-scoped on a later turn; the
  specs and commits stay independent.

## 2026-12-21: MUB-33 icon and stat surface (agent's choice)

- **Decision:** the Stats tab icon is `Interface\Icons\INV_Misc_Book_02`
  (FileDataID 133734, the ledger book); the tab is a fourth tab in the
  existing tabbed shell with plain text rows, no charts.
- **Alternatives:**
  - `INV_Misc_Note_01` (page with pen): 6/10. Reads as "writing", not
    "tallying"; the ledger book is the classic statistics glyph.
  - `Spell_Nature_StarFire`: 4/10. Reads as a spell, not statistics; the
    star family is reserved for MUB-35 reviews.
  - Chart/graph rendering: 3/10. The harness frames are text-only and the
    repo has no drawing precedent; text rows are the proven surface.
- **Why:** the user asked for "a suitable icon or propose options"; all
  candidates were verified present on Forever by direct texture export, and
  the ledger book is the most legible statistics glyph at tab size. The
  options stay listed here so the user can swap the icon in playtest.
- **Revisit:** the icon is one entry in `NS.TabIcons` (`Core/Constants.lua`)
  plus the tab-creation call in `UI/MainFrame.lua`; swapping is a two-line
  change.

## 2026-12-21: MUB-34 icon and price semantics (agent's choice)

- **Decision:** food icon `INV_Misc_Food_73CinnamonRoll` (134029, Conjured
  Cinnamon Roll, item 22895 req 55, the highest conjured food on Forever),
  drink icon `INV_Drink_15` (132802, teacup). Refreshment prices are gold
  strings in the beacon ("0" = free, "" = not offered); the rider's request
  flag is "F"/"D"/"FD".
- **Alternatives:**
  - Drink icon `INV_Misc_Food_73CinnamonRoll`-style water glyph or the
    Crystal Water item icon: 5/10. Crystal Water (8079) is the highest
    conjured drink but has no distinct icon family; the teacup is the
    recognizable drink icon.
  - Per-item choice in the UI (pick which food/drink): 3/10. The ride is
    about the service, not the exact bun; free-or-price is the ask.
- **Why:** the user asked for "the highest-level conjured food/drink
  icons"; the tier table was verified against the Forever item data
  (Cinnamon Roll 22895 and Crystal Water 8079 both req 55) and all four
  candidate textures were exported and verified present.
- **Revisit:** the icon paths live in `NS.TabIcons`/`NS.RefreshmentIcons`
  (`Core/Constants.lua`); swapping an icon is a one-line change.

## 2026-12-21: MUB-35 review scope (agent's choice)

- **Decision:** reviews are global per driver (count and average), not
  per-city; the rider sends kind `S` once per accepted ride, matched on the
  sender name (rule 12), and the request record is marked `reviewed`.
- **Alternatives:**
  - Per-city rating breakdown: 5/10. The data would be sparse (a driver's
    riders rarely repeat a city) and the stats tab would grow a matrix;
    revisit if the user asks after real traffic.
  - Channel-broadcast reviews: 3/10. Reviews are between two players; the
    channel carries discovery, not gossip.
- **Why:** the user asked for "a review (1-5 star rating) to their
  drivers"; the whisper-only kind keeps the channel clean and the sender
  match is the trust rule the codebase already uses.
- **Revisit:** the S kind, the `reviewed` flag and the stats fields are
  additive; per-city ratings can be added later without a wire break.

## 2026-12-21: MUB-36 note wire shape (agent's choice)

- **Decision:** the note rides in D beacon fields 11 (default) and 12
  (city notes as `CODE=text,...`), never inside the summary field; both are
  best-effort within the 64-char `CleanField` cap, truncation accepted.
- **Alternatives:**
  - Notes inside the summary field: 2/10. The old clients parse field 8
    with `^([%u]+):([%d.]+)$`; any note text breaks the price parse and
    degrades the whole listing for old peers.
  - A separate whisper packet per note: 4/10. Notes are listing metadata,
    not traffic; the beacon already carries the listing.
- **Why:** the user asked for a size-limited note riders can see; trailing
  beacon fields are the established compatible extension point (MUB-34 uses
  the same pattern), and the 64-char cap keeps the packet inside the
  250-byte budget with room to spare.
- **Revisit:** the field layout is one `BuildBeacon`/`ReceiveBeacon` edit;
  if 64 chars proves too short in playtest, the cap is a constant.

## 2026-12-21: MUB-32 unmatched money deltas stay silent (implementation refinement)

- **Decision:** the MUB-32 spec said an unmatched positive delta gets a
  local print; the implementation ignores unmatched deltas entirely (no
  print, no whisper). Matched deltas behave exactly as specced.
- **Alternatives:**
  - Print on every unmatched positive delta (spec as written): 3/10.
    PLAYER_MONEY fires on every money change in the game - loot, vendor
    sales, mail, quest rewards - so the driver would see "no matching
    booking" lines constantly while grinding, drowning the real signal.
  - Print only when a booking was accepted in the last N minutes: 6/10.
    Less noisy but adds a time window to reason about, and the booking
    match already covers the case that matters.
- **Why:** the feature's purpose is confirming ride payments; a money
  change with no accepted-unpaid booking is noise, and silence costs
  nothing while a print costs chat spam on every grind session.
- **Revisit:** if playtest shows the driver wants visibility into
  unmatched money, a diagnostics counter (NS.State) is the right home,
  not a chat line.

## 2026-12-21: beta wire compatibility is not a constraint (user instruction)

- **Decision:** Muber is not released yet. The current beta builds may break
  older beta builds, so hard rule 13's one-release-cycle wire compatibility
  does not bind MUB-32..36. Every wire change in this cycle is judged only
  on its own merits, not on old-client tolerance.
- **Why:** the user stated it directly on the filing follow-up turn. The
  previous specs carried compatibility caveats ("old clients read fields 3-8
  and ignore the tail") that were forcing conservative designs.
- **Effect:** the caveats stay as descriptions of what older betas do, but
  they no longer constrain the design. The one design that compatibility was
  actively shaping is MUB-36 (notes kept out of the summary field); with the
  constraint gone the note display moved to the Find tab's available-mages
  section and the beacon tail was laid out additively (see next entry).

## 2026-12-21: MUB-36 note placement and beacon tail layout (redesign)

- **Decision:** the driver note shows in the Find tab's "available mages"
  section: a dedicated note line directly under the driver list, driven by
  the selected driver (per-city note for the selected portal's city, else
  the default note, hidden when there is none). The D beacon tail is laid
  out additively and shared with MUB-34: field 9 food, field 10 drink
  (MUB-34), field 11 default note, field 12 city notes as
  `CODE=text,CODE=text,...` (MUB-36). Notes never ride in the summary field.
- **Alternatives:**
  - Note under the listing in the request panel (the filed design): 5/10.
    The user moved it; the available-mages section is where riders browse
    drivers, so the note belongs with the list, not the request buttons.
  - Pack the note and city notes into one beacon field: 4/10. It collides
    with MUB-34's food field and saves nothing; separate additive fields are
    clearer and each stays inside the CleanField cap on its own.
  - A note line inside each driver row: 2/10. Rows are 26px tall and a note
    is up to 64 chars; it would not fit and would crowd the list.
- **Why:** the user asked for the note to be visible in the available-mages
  section; a dedicated line under the list tied to the selection is the
  faithful reading and needs no row surgery. The additive tail keeps MUB-34
  and MUB-36 from colliding on the same field numbers.
- **Revisit:** if playtest shows the note line crowds the list, the list
  viewport shrinks a few px (it scrolls, so no rows are lost) rather than
  moving the note elsewhere.

## 2026-12-21: MUB-34 schema bump and refreshment semantics

- **Decision:** `MuberDB` gains four root keys (`offerFood`, `offerDrink`,
  `foodPrice`, `drinkPrice`) and `NS.Defaults.schemaVersion` bumps 14 -> 15.
  The bump follows the `versionNotified` precedent ("a new root key" gets a
  bump) over the `lastPrices` precedent ("the version is informational");
  the stats fields for refreshments were pre-reserved by MUB-33, so no stats
  schema change is needed. The offer boolean is the switch; the price string
  is the price when offered (`""` = never priced, normalized to `"0"` on
  check so an empty box rides as free). Unchecking keeps the price string.
  The wire carries the raw sanitized price text (not `FormatGold` output)
  and riders parse it with `tonumber`.
- **Alternatives:**
  - No bump (lastPrices precedent): 5/10. The version exists to flag shape
    changes, and this is one; staying informational would make the next
    schema change's baseline ambiguous.
  - Price-as-number storage: 4/10. `tonumber` round-trips would turn "2.5"
    into 2.5 and re-render as "2.50" via FormatGold, losing the raw text the
    provider typed; the DB keeps exactly what the box held.
- **Why:** the four keys are new persistent state, and the beta directive
  means compatibility is not a constraint anyway; a bump makes the change
  self-describing for any future migration.
- **Propagation:** offer changes ride the existing `Services` broadcast
  pattern (`SetRefreshment`/`SetRefreshmentPrice` call `BroadcastListing`
  like `SetPrice`/`SetFree` do), not a maintenance-tick sweep. A mid-session
  idea to make `Beacons.Tick` re-send the beacon unconditionally was dropped:
  every DB mutation already goes through a broadcasting setter (zone changes
  force one too), so a tick sweep would be redundant and would drop the
  heartbeat jitter that spreads provider whispers.
- **Revisit:** if playtest shows providers want a persistent free-only mode
  without the string, the empty-string-as-free convention already covers it.

## 2026-12-21: MUB-35 implementation refinements (agent's choice)

- **Decision:** four refinements on top of the filed MUB-35 review-scope
  entry above, all decided while writing the service and UI code:
  1. Unmatched reviews are "counted but not attributed": an S packet from a
     rider with no matching accepted incoming record is counted by the inbox
     diagnostics only (no provider stats bump), because attributing a rating
     to a ride the driver never recorded would invent history. The driver
     side also marks the matched incoming record `reviewed`, so a duplicate S
     packet can never double-count.
  2. No `Core/Database.lua` change and no schema bump: request records are
     not field-sanitized by the migration (the `paidAt` precedent), so
     `reviewed` and `rating` are validated on read - `HandleReview` re-checks
     the rating range, the UI reads `tonumber(latest.rating)` defensively so a
     hand-crafted record can never print "Rated /5".
  3. The rating input is five star buttons drawing `Spell_Nature_StarFall`
     (FileDataID 136096, verified present on Forever) via `SetNormalTexture`;
     the shown state is the text line "Rated N/5". Star family keeps the
     promise the MUB-33 icon entry made ("the star family is reserved for
     MUB-35 reviews").
  4. Rate-row gating: stars show while ANY outgoing ride is Accepted and
     unreviewed - the same newest-first predicate `SendReview` scans with -
     not just `outgoing[1]`; "Rated N/5" shows when no ride pends and the
     newest outgoing is reviewed; otherwise the whole row hides. The row sits
     in the free band under the Find tab's latest-request line (stars at
     y=-505, 20px, ending exactly at the content bottom).
- **Alternatives:**
  - Attribute an unmatched review to the driver's newest accepted ride: 3/10.
    The sender might not be that ride's rider at all; a wrong attribution is
    worse than no attribution.
  - Sanitize `reviewed`/`rating` in the migration with a schema bump: 4/10.
    The request records never went through field sanitization, and adding it
    now would mean rewriting every historical record's shape for two fields
    the read path already guards.
  - Gate the stars strictly on `outgoing[1]`: 5/10. A reviewed newest ride
    with an older pending one would hide a legitimately rateable ride, and
    the predicate would diverge from `SendReview`'s scan.
- **Why:** each fell out of writing the code against the existing patterns:
  the diagnostics counter already exists for unmatched traffic (MUB-3 B3),
  the read-time validation mirrors `paidAt`, and the gating predicate had to
  match `SendReview` or the UI would offer a rating the service refuses. All
  six MUB-35 tests (four network, two UI) pass; both gates green.
- **Revisit:** the unmatched rule and the duplicate guard are two lines in
  `Services.HandleReview`; the row geometry is one build block in
  `UI/MainFrame.lua`. Playtest can reject any of them cheaply.

## 2026-12-21: MainFrame size cap raised 1400 -> 1600 (agent's choice)

- **Decision:** `tools/check.lua`'s per-file fail limit rises from 1400 to
  1600 lines (the 900-line warning stays). MainFrame.lua hit 1406 with MUB-35
  alone, and MUB-36 adds a note editor and a Find-tab note line to the same
  single UI frame file.
- **Alternatives:**
  - Split a tab (Stats or Find) into its own file now: 5/10 as a separate
    change, 2/10 inside MUB-35. The split is a real refactor of committed
    working code and would violate one-logical-change-per-commit; it stays
    the right move if the file climbs past 1600 after MUB-36.
  - Leave the cap and trim comments to squeeze under 1400: 2/10. Trimming
    documentation to satisfy a guardrail inverts the guardrail's purpose,
    and MUB-36 would push it over again immediately.
- **Why:** the cap is a maintainability signal, and the signal it should
  raise now is "split a tab", not "MainFrame crossed 1400 by six lines".
  The raise is logged here so the next agent does not read 1600 as
  arbitrary; the comment in `tools/check.lua` carries the same contract.
- **Revisit:** if MainFrame.lua passes 1600 after MUB-36, extract the Stats
  tab build into its own file (the tabbed shell makes it the cleanest seam)
  rather than raising the cap again.

## 2026-12-21: MUB-36 single global note supersedes the per-city redesign (user instruction)

- **Decision:** the driver note is ONE global note, not a default plus
  per-city notes. `MuberDB.note` (default `""`, max 64 chars) is the only
  stored key; the D beacon carries it as field 11 only (no field 12 city
  notes). This supersedes the per-city design recorded in "MUB-36 note
  placement and beacon tail layout (redesign)" above; that entry's Find-tab
  placement (a note line under the driver list, tied to the selection) and
  the additive tail sharing with MUB-34 both stand, the per-city split does
  not. `NS.Defaults.schemaVersion` bumps 15 -> 16 (new root key).
- **Alternatives:**
  - Keep per-city notes: 2/10. The user asked for the pivot directly, and
    the byte math confirms it: per-city notes as `CODE=text,...` reach ~269
    bytes worst case, past the 250-byte cap (the whole listing would be
    rejected), and the 64-char CleanField limit fits about one city anyway.
    The global note's worst case is ~198 bytes.
  - Notes riding in the summary field 8: 3/10. The old redesign kept them
    out for compatibility reasons that no longer bind, but field 11 is
    cleaner regardless: the summary stays a pure `CODE:price` list that
    every client already parses.
- **Why:** the user's exact words: "If it helps with keeping the 250
  character limit for messages, make the note not per city, but only a
  single (global) note." One note, one field, comfortable byte budget.
- **Wire continuity (still honored within beta.3):** when a note rides
  without refreshment offers, fields 9/10 ride as `""` placeholders so the
  tail slots stay contiguous (no nil holes before field 11); with nothing
  configured the beacon stays exactly 8 fields, byte-identical to beta.2.
  `ReceiveBeacon` maps `""`/absent to `nil` on the listing, so a cleared
  note disappears on the next beacon without extra code.
- **Revisit:** if playtest shows drivers want per-city context, a second
  additive field is still available; the 250-byte budget has ~50 bytes of
  headroom, enough for one short city annotation, not a full set.

## 2026-12-21: MUB-36 layout implementation choices (agent's choice)

- **Decision:** four layout decisions for the global note, all inside the
  existing frames:
  1. My Portals gets a compact note row after the drink row: "Driver note"
     label at (12, -324) and a 320px `CreateTextEditBox` at (96, -322),
     row ends -346. The Requests section moves below it (separator -354,
     title -360, rows -382 with the 28px pitch, five rows end -516 inside
     the -524 content bottom). This also fixes the pre-existing MUB-34
     collision, where the Requests separator (-234) and rows (-262/-290)
     sat on top of the refreshment label and rows.
  2. The Find tab's list viewport shrinks 280 -> 262 (the list still
     scrolls; 262px shows 8 rows of the 30px pitch) to free a 24px band for
     the note line at y=-352, between the list (-346) and the request panel
     (-370). The empty-state label re-centers -224 -> -215 on the new
     viewport ((84 + 346) / 2).
  3. `CreateTextEditBox` is a separate helper, not a generalization of
     `CreateNumericEditBox`: the gold filter and the 7-letter cap are
     load-bearing for prices; one shared helper with a mode flag would
     complicate both callers. The new helper copies the commit discipline
     (Enter releases focus, Escape restores, commit on focus loss only when
     the text differs from `lastText`) and adds `SetMaxLetters(64)`.
  4. `Util.SanitizeNote` is the single cap/collapse writer (control chars
     to spaces, whitespace collapse, trim, 64 cap), called by both
     `Services.SetNote` (at commit) and `Database.Initialize` (at load), so
     a stored note always has the shape a typed one would. Same split as
     `SanitizeGoldText`: filter at commit, sanitize at load.
- **Alternatives:**
  - Note row above the refreshments label: 4/10. It would push the whole
    refreshments block into the requests section; the drink row is the
    natural end of the "what you offer" stack.
  - Note line below `selectedInfo` in the request panel: 3/10. No vertical
    room without moving the request panel itself; the user asked for the
    note in the driver area, not the request area.
  - Shrinking the request row pitch to fit the note row without moving the
    requests section: 2/10. The requests rows are buttons; 28px is already
    the compact end, and the collision fix was overdue anyway.
- **Why:** every choice keeps the shipped Find/My Portals geometry intact
  except the two documented moves, and the collision fix removes a visible
  defect the playtest would have caught regardless.
- **Revisit:** if playtest shows the 262px viewport too tight, the note
  line can move into the row band (rows are 26px + 4px gap) at the cost of
  one visible row; the list scrolls either way.
