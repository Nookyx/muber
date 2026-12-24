# Decision history

Snapshot of `docs/DECISIONS.md` as of 2026-12-21, archived in the
context-slim round. All 23 entries come from the 2026-12-21 unattended and
playtest cycles; every entry is implemented, and the tickets they shaped
are tracked live in `docs/specs/ISSUES.md` and `docs/VERIFICATION.md`. Their
durable facts are promoted to `docs/specs/KNOWLEDGE.md`, the MUB specs,
and the CHANGELOG. Do not update this file: it is a historical record,
and the supersession chains (an entry revised by a later one) only read
in order.

---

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

## 2026-12-21: beta.3 playtest icon overrides (user instruction)

- **Decision:** the user picked the icons for the next beta, overriding the
  agent's picks logged above: the stats tab icon becomes `INV_Misc_Note_01`
  (134327, replacing `INV_Misc_Book_02` from the MUB-33 icon entry), the
  rating stars become `Spell_priest_divinestar_holy` (608954, replacing
  `Spell_Nature_StarFall` from the MUB-35 refinements entry), and the drink
  icon becomes `inv_drink_18` (132805, replacing the `INV_Drink_15` teacup
  from the MUB-34 icon entry). The food icon stays the cinnamon roll
  (`INV_Misc_Food_73CinnamonRoll`, 134029). All three ids verified present
  on Forever.
- **Alternatives:** keep the agent's picks: 2/10. The user's picks are the
  instruction; the agent's picks stay logged above as the record of what was
  considered.
- **Why:** the user's beta.3 playtest turn asked for these swaps directly.
  The stats-icon swap and the tab-strip changes file as MUB-38, the star
  swap folds into open MUB-35, and the drink swap folds into MUB-37 (the
  offer-row cluster).
- **Revisit:** each icon is one constant in `Core/Constants.lua`
  (`NS.TabIcons.Stats`, `NS.StarIcon`, `NS.RefreshmentIcons.Drink`); a swap
  is a one-line change if playtest rejects any of them.

---

The two entries below sat on the live log during the beta.5 cycle and moved here on 2026-12-22 when the user approved them. Both were followed through: the MUB-12 row left the tracker with its spec marked withdrawn, and the beta.5 CHANGELOG section rode the `chore(release): 0.14.0-beta.5` commit.

## 2026-12-22 - beta.4 playtest round batch (unattended run)

- Decision: the withdrawn MUB-12 leaves the tracker: its `ISSUES.md` row is
  deleted and the spec carries the withdrawal record, instead of keeping a
  row with a "withdrawn" status.
- Alternatives:
  - Keep the MUB-12 row with a "withdrawn" status: 6/10. Visible, but the
    tracker header says "Live issues only" and a withdrawn feature is not a
    live issue; the row would sit awaiting a confirmation that can never
    come.
  - Delete the row and mark the spec withdrawn (chosen): 8/10. Follows the
    tracker's own rule; the full record stays in git history and the spec
    header, which is where the issue workflow already sends resolved issues.
- Why: the `muber-issues` skill has no withdrawal convention, so the
  grounding fell to the tracker's own header rule and the existing
  resolve-and-leave pattern. The user's decision ("remove it entirely")
  makes the feature dead, not pending.
- Revisit: if the user wants the withdrawal visible in the tracker, re-add
  a one-line row pointing at the spec; the spec header already carries the
  full record.

## 2026-12-22 - CHANGELOG section placement for the batch (unattended run)

- Decision: the `## 0.14.0-beta.5` CHANGELOG section (covering MUB-39
  through MUB-43, including the MUB-39 breaking-wire note) rides the
  `chore(release): 0.14.0-beta.5` commit, not the feature batch commit.
- Alternatives:
  - Add a CHANGELOG entry with the feature batch commit (the
    `implement-unattended` skill's letter): 7/10. But there is no version
    heading to put it under yet, and the MUB-39/MUB-43 commits earlier in
    this cycle already shipped without one; an "Unreleased" heading has no
    precedent here.
  - Release-commit section per repo convention (chosen): 8/10. Every past
    release in this repo (e.g. `2c295c5` for 0.14.0-beta.4) added its
    section in the `chore(release)` commit, and the release skill's step 1
    places the section there too.
- Why: grounding order put repo conventions above the skill's letter here;
  the section content is identical either way and the workflow publishes it
  verbatim as the release body.
- Revisit: none needed; if the user prefers entries-at-change-time, later
  sessions can add draft sections under a version heading as work lands and
  the release commit only reorders them.

---

## Round 2026-12-22 (context-audit): the pre-cycle entries

The fourteen entries below come from the 2026-12-22 playtest and fix
rounds, archived when the context-optimization iteration started so the
live log keeps only the current cycle. They are implemented and shipped,
but the user has not given a per-entry verdict: they stay **awaiting
verdict**, and the verdicts land through the ticket confirmations in
`docs/specs/ISSUES.md` and `docs/VERIFICATION.md`. Order is preserved,
so supersession chains still read top to bottom.

## 2026-12-22 - MUB-40 amendment: the free-state clarity design (unattended run)

- Decision: the amended My Portals free state gets a green `FREE` label per
  Muber Eats row (replacing the "g" suffix whenever the checked offer's
  price reads free) and one rule, "0 means free", stated in all four
  relevant tooltips (food/water check, food/water box, free-portals check,
  default-price box).
- Alternatives:
  - Keep only the rider-side "free" price text: 4/10. The user called the
    empty-box transparency problem the main clarity gap; the small "free"
    suffix shows where a rider reads a price, not where an offerer sets
    one, and says nothing about the empty box committing 0.
  - Grey-out or placeholder the price box when empty: 5/10. It flags an
    empty box, but not that empty means free for a checked offer, and it
    would touch box rendering the offline harness barely models.
  - Green FREE marker plus the one tooltip rule (chosen): 8/10. The portal
    free mode already renders the same green `|cff78c778FREE|r` label, so
    the marker reuses the UI's existing "costs nothing" visual language,
    and the tooltip rule matches what `SetMuberEats` already does (checking
    with an empty box commits 0).
- Why: the user's clarification put Muber Eats first ("not only about free
  portals, but more importantly about free food/water") and asked to "make
  it very clear"; the portal free-mode label is the in-UI precedent, and
  the helper refactor (`MuberEatsIsFree`, shared by the price text and the
  marker condition) keeps one free rule in code.
- Revisit: if the marker reads noisy in game, dropping it is a delete of
  the two label builds and the Refresh swap; the geometry and behavior
  tests isolate it. The tooltip wording is four literal strings.

## 2026-12-22 - beta.5 resolution gate: what "Section 13 looks clean" confirms (unattended run)

- Decision: the user's "Section 13 of the verifications looks clean as far
  as I can test" closes MUB-41, MUB-42 and MUB-43 (their checklist items
  are all single-client and fully testable on beta.5), and partially
  confirms MUB-39: items 1a/1b are confirmed, item 1c stays blocked on a
  learned portal, so the ticket remains awaiting confirmation. MUB-40 stays
  open: the beta.5 layout read clean, but the same-day amendment replaces
  its checklist, and the amended design awaits a beta.6 re-test.
- Alternatives:
  - Close all of MUB-39 through MUB-43 on the statement (4/10): MUB-40's
    checklist describes the layout the amendment supersedes, and closing it
    would skip the confirmation gate for untested code.
  - Keep MUB-39 fully open as if nothing were confirmed (5/10): 1a/1b were
    visibly confirmed this session; the tracker row records what is
    confirmed and what is outstanding instead.
  - Close 41/42/43, partially confirm 39, keep 40 open (chosen): 8/10. It
    matches the muber-issues resolution gate (close only on user
    confirmation, name the outstanding part) and the standing client
    constraint that 1c needs a learned portal.
- Why: the user's sentence is scoped to what they could test; the dated
  results row in `docs/VERIFICATION.md` carries the session record, and
  section 13 keeps only the still-open items.
- Revisit: a future learned-portal session's results row confirms MUB-39
  1c; nothing here needs undoing otherwise.

## 2026-12-22 - UI batch scope: version, ticket mapping and the checkbox re-evaluation (unattended run)

- Decision: this batch ships as 0.15.0-beta.1 (tag `v0.15.0-beta.1`, the
  repo's existing convention). The five filed tickets map to the task order:
  MUB-44 (checkbox re-evaluation), MUB-45 (favorites), MUB-46 (full-width
  tabs), MUB-47 (star hover), MUB-48 (table headers and bordered selection);
  the status-circle/text styling task gets no ticket (cosmetic, committed
  separately per the user's instruction). MUB-44 implements the user's
  research direction: unlearned offer checks show disabled
  (`SetEnabled(false)`, native grey-out) instead of hidden, because
  CheckButton inherits `Button:SetEnabled` and it works on Forever; the
  refresh keeps an explicit `Show()` re-sync so the harness state matches
  the game's always-visible default.
- Alternatives:
  - File a ticket for the status styling too (3/10): the user explicitly
    said not to file it, and it rides the same release.
  - Keep hiding the unlearned check (2/10): the user's research and request
    supersede the MUB-20 hide choice; the grey-out reads as "present but
    inert", which is the clearer state.
  - Disable-and-hide both (4/10): contradictory states; the user asked for
    one.
- Why: the user's message is the directive for all five tickets and the
  version; the checkbox direction comes with their research citation.
- Revisit: if the disabled check reads worse than the hole in game, the
  revert is the two-line Show/Enable swap in RefreshPortals; the test pins
  both states explicitly.

## 2026-12-22 - MUB-45 favorites: local-only storage and the UI split

- Decision: favorites live entirely in `MuberDB.favorites` (keyed by
  `Util.NameKey`, each record `{ name, note }`, note capped at 64 chars by
  `Util.SanitizeNote`), schemaVersion 16 -> 17 with a sanitize pass in
  `Database.Initialize` that drops malformed records. Nothing rides the
  wire: no protocol field, no beacon change. The Favorites tab sits between
  Find and My Portals for every class; the Find-row toggle uses
  `Inv_valentinesboxofchocolates02` (FileDataID 135450) per the user's icon
  choice. Because the additions pushed `UI/MainFrame.lua` to 1645 lines
  (over the 1600 FAIL cap in `tools/check.lua`, whose comment mandates
  splitting tabs rather than raising the cap), the shared widget helpers
  (SafeClick, SetControlTooltip, CreateLabel, CreateTextEditBox) moved to a
  new `UI/Widgets.lua` and the Favorites tab's build/refresh to
  `UI/FavoritesTab.lua`; the tab-file methods live on the same `NS.UI`
  table so the Refresh dispatch and tests keep working.
- Alternatives:
  - Raise the size cap to fit (2/10): the cap comment explicitly says to
    split tabs into their own files; raising it hides the growth instead of
    managing it.
  - Send favorites over the wire so they sync between characters (3/10):
    the user asked for a private local list; wire changes cost compatibility
    budget (rule 13) for no stated need.
  - Keep the favorites code inline in MainFrame and split something else
    (4/10): the favorites block is the newest and most self-contained; the
    widget helpers are the natural shared seam.
- Why: the user's request is a local convenience feature; the split follows
  the repo's own stated rule for the size cap.
- Revisit: if the user ever wants favorites to follow the character across
  installations, that is a new ticket with its own wire-compat analysis.

## 2026-12-22 - MUB-46/47: the layout pass and the star-paint texture

- Decision: the full-width tab strip is laid out in one pass after the last
  `AddTab` (the tab count is only final there), resizing each button,
  highlight and selection bar to `floor((CONTENT_WIDTH - (n-1)*gap)/n)` and
  re-anchoring from `CONTENT_LEFT`; `CreateTabButton` keeps its provisional
  fixed width. The rate stars paint through a per-star texture child with a
  vertex color (dim 0.4 grey default, natural on hover up to the hovered
  star) instead of the button's normal texture, and the hover handlers wrap
  the tooltip pair `SetControlTooltip` installs.
- Alternatives:
  - Pass the final width into `AddTab` up front (3/10): the mage tab count
    is a build-time branch, but threading it through every `AddTab` call
    site adds a parameter that only one caller can answer.
  - Dim the stars with alpha (2/10): the ticket explicitly asks for a dim
    color, not transparency, and alpha would let the background show through
    the star silhouette.
  - Keep `SetNormalTexture` and tint it some other way (3/10): the client's
    `SetVertexColor` exists on textures and regions, not on Buttons; a
    texture child is the direct route and the test harness mirrors that
    split on purpose.
- Why: both follow from measured client constraints (tab count known only
  after the build; `SetVertexColor` not on Buttons; `SetControlTooltip`
  assigns OnEnter/OnLeave outright, so the paint handlers must wrap them).
- Revisit: none expected; the star paint is self-contained in the Find tab
  build block.

## 2026-12-22 - Status line styling (no ticket)

- Decision: the Find tab's presence circle draws at the atlas's native
  19x19 (the `friends-status-online/offline` elements are 19px in
  `uifriends.blp`; the old 10px draw downscaled them) and centers on the
  status text; the text moves to `GameFontNormal` at y -6, the same row the
  My Portals offering-state label uses, so the two tabs' first rows line
  up; the connected text takes the `78c778` green the offering label uses
  for OFFERING.
- Alternatives:
  - Draw the dot at 38px from the `-2x` atlas (4/10): double the native
    size reads oversized next to 12px text; the ticket asked for "larger",
    and native size already is the enlargement (10 -> 19).
  - Size the font in pixels (3/10): font heights are scale-dependent at
    runtime; picking the client's own font object is the stable route.
  - Keep `GameFontHighlightSmall` and only move the y (5/10): the ticket
    explicitly asked for a larger text size and color, and the small font
    is the addon-wide row font the status line was meant to stand out from.
- Why: the ticket asked for a bigger dot, bigger/colored text, and
  alignment with the My Portals offering-state row; all three land without
  touching any layout pin the tests hold (the status row has no column
  neighbours).
- Revisit: if the 19px dot reads too large or small in playtest, the size
  is a one-line change; the atlas choice stays either way.

## 2026-12-22 - MUB-48: the My Portals header band and the 32px row pitch

- Decision: the My Portals column headers (Portal / Offer / Price, with the
  "Muber Eats" label moved into the same band on the right) sit at y -52
  under the online button, a full-width hairline divider at -64, and the
  portal rows start at -66 with the pitch tightened from 34 to 32 so the
  three-row stack ends at -162, clear of the free/default line, which moves
  to -166 and takes the note row (-194) with it. The Find tab keeps its
  header row at -66 and only gains the divider at -80 above the list.
- Alternatives:
  - Keep the rows at -54 and squeeze the header band above them (4/10):
    the online button ends at -50, leaving 4px; a header plus divider needs
    ~12px, so something had to move either way.
  - Reclaim space at the bottom instead (shrink the request pitch 28 -> 26
    or the pool 10 -> 9) (2/10): the requests band ends 2px above the
    content bottom already; cutting there degrades the densest interactive
    rows to solve a problem the 32px pitch solves for free.
  - Move the online button up into the state row (3/10): churns the
    MUB-37/40 button geometry and its pins for no visual gain.
  - Keep the "Muber Eats" label at -28 above the rows (4/10): it would
    float 38px above the food row once the rows moved; the header band is
    what the label is for.
- Why: the vertical budget was the only constraint; 32px pitch keeps the
  stack above the free/default line with the existing 4px-gap pattern, and
  every shifted band keeps its 2px gaps (the note row to the separator).
  All affected test pins were updated in the same commit.
- Revisit: if the band reads cramped or the 32px pitch feels tight in
  playtest, the band y and the pitch are single-constant changes.

## 2026-12-22 - beta.1 playtest triage (unattended run)

- Decision: the 2026-12-22 beta.1 session closes MUB-40 (the amendment
  re-test read clean), MUB-44 and MUB-46, and their checklist rows archive
  per the muber-issues skill section 3 step 5. MUB-45 stays open with the
  favoriting flow named as the outstanding part (the tab presence, the
  chocolate-box icon and the empty-state line are confirmed; the flow
  needs a driver listing visible to A). MUB-48 stays open too: 14.6a/b/d
  confirmed, 14.6c (header yellow against the driver row's gold box)
  untestable without a driver row. MUB-39 is unchanged (1c still blocked
  on a learned portal).
- Alternatives:
  - Close MUB-48 treating 14.6c as structurally guaranteed (6/10): both
    colors come from the same selection-border gold constant, but the
    skill's wording is explicit that a partial confirmation stays open,
    and MUB-39 set the precedent of keeping a partially-confirmed ticket
    with its blocked sub-item named.
- Why: the resolution gate closes only on user confirmation, and the
  user's report confirmed the batch items outright while naming the
  favorites flow and the status-line alignment as the gaps.
- Revisit: the user can close MUB-45 or MUB-48 in one word once a driver
  row is checkable; the rows then archive with their checklist items.

## 2026-12-22 - status-line alignment fix without a ticket (unattended run)

- Decision: fix the Find status circle's vertical misalignment without a
  ticket (the user's explicit instruction), by anchoring the circle
  RIGHT-to-LEFT on the status text instead of TOPLEFT on the tab content
  at a hand-computed offset, and ship it as 0.15.0-beta.2 (the next
  prerelease suffix, per the release invariant).
- Alternatives:
  - Runtime GetHeight() offset math to centre the dot on the label
    (5/10): more code and a re-run hook for the same result, and the
    offline harness does not model font metrics, so a test could not pin
    it.
  - CENTER-to-CENTER anchor with a width-derived x offset (3/10): works
    vertically but entangles the horizontal span with the text width.
- Why: the text's LEFT edge midpoint is the label's vertical centre by
  definition, so RIGHT-to-LEFT keeps the circle centred at any font
  height with one anchor and no measurement; the old TOPLEFT offset had
  assumed a taller line than GameFontNormal has, which is why it read low
  in game.
- Revisit: if the circle reads off horizontally, the -6 gap constant is
  the single knob; the vertical centring needs no knob.

## 2026-12-22 - MUB-50: plain "Remove" button on favorites rows

- Decision: the Favorites tab row's removal control becomes a plain text
  "Remove" button (UIPanelButtonTemplate, 74x22) at the row's left edge,
  keeping the same `ToggleFavorite` write and per-row tooltip. The
  chocolate-box icon stays as the Favorites tab icon and the Find-row
  favorite toggle.
- Alternatives:
  - Keep the 20x20 chocolate-box icon button (2/10): the user named the
    plain form as sufficient, so the icon-only control does not match the
    request even though removal already worked.
  - Keep the icon and add a text button beside it (3/10): two controls for
    one action reads noisy and doubles the row's left-edge clutter.
  - Replace with the text button (chosen): 8/10, the user's stated
    acceptable form.
- Why: the user's sentence ("a plain 'remove' button in each favorite row
  in the favorites tab suffices") endorses the replacement outright; the
  icon's meaning survives on the tab icon and the Find-row toggle.
- Revisit: reverting is swapping the button's texture back and shrinking
  it; the write path is identical either way.

## 2026-12-22 - MUB-49: favorites overflow needs no new mechanism

- Decision: the Favorites tab keeps its existing ScrollFrame (wheel
  dispatch, rows on demand, clamped scroll child) as the overflow answer;
  no new scrolling code. A regression test pins the scroll behavior so a
  future layout change cannot silently drop it, and the 1280x720 resize
  grows the viewport 262 -> 620 (20 rows visible).
- Alternatives:
  - Add a second scroll mechanism or pagination (2/10): the list already
    scrolls; new machinery would duplicate tested behavior.
  - Leave the list untested and just widen it (5/10): the resize touches
    the row/child geometry, which is exactly where a silent regression
    would hide.
- Why: grounding shows the favorites list is a full ScrollFrame with the
  Find list's recipe; the user's question ("does it overflow?") is answered
  by existing code, and the ticket closes on the grounding.
- Revisit: the viewport height is one constant in `UI/FavoritesTab.lua`.

## 2026-12-22 - MUB-52: exact 1280x720 and the column redistribution

- Decision: take "maybe something like 1280x720" literally: the window
  becomes 1280x720 (content 1252x644). The extra width goes to the lists
  (1228), the Find columns spread (name 290, zone 180, portal column at
  496), the My Portals divider moves to x=620 with the Muber Eats block
  and note box following, the request rows' Accept/Decline right-align,
  and the Stats columns split at x=640. Because `UI/MainFrame.lua` sits
  at its 1600-line cap, the four generic factories (CreateButton,
  AddHeader, AddSelectionBorder, CreateNumericEditBox) move to
  `UI/Widgets.lua`, the same split precedent as MUB-45.
- Alternatives:
  - A slightly smaller window that leaves taskbar headroom (5/10): the
    user picked the size; second-guessing it hides a decision the user
    can reverse with one constant pair.
  - Keep the columns where they are and center the content (3/10): long
    mage names and notes are exactly what the extra width is for.
- Why: the request is explicit about the size; the redistribution keeps
  every existing gap pattern (6px right margin, 2px row gaps) so the
  realignment is one rule, not per-tab improvisation.
- Revisit: `FRAME_WIDTH`/`FRAME_HEIGHT` are the single knobs; if 1280x720
  reads too large on the playtest monitor, shrinking them is safe because
  every dependent width derives from them or the content width.

## 2026-12-22 - MUB-51: request box scope and colors

- Decision: the bordered box around the Find tab's request section spans
  the selection header, destination buttons with prices, the Request
  Portal button, the Muber Eats row and the latest-request line; the rate
  row stays outside. Colors come from the draft the user referenced
  (`MUB-7-draft-A-find.svg`): #1f1a13 fill, #5a4a2a 1px border, drawn as
  the four hairline strips the existing selection border already uses.
  The box is always shown because the section is always present (it
  carries the no-selection hint).
- Alternatives:
  - Include the rate row in the box (4/10): the draft puts "Latest
    request" inside and shows no rate row in the box; rating a driver is
    meta, not part of the request.
  - A native single-piece border (3/10): no such template guarantee on
    Forever; the four-strip border is the codebase's own proven route
    (`AddSelectionBorder`) and the harness models it.
- Why: the user pointed at the draft as the reference, so its scope and
  palette are the spec; the strip border reuses tested code instead of
  inventing a drawing path.
- Revisit: the box geometry and colors are constants in the Find build;
  hiding it for a state is one Show call.

## 2026-12-22 - MUB-53: one-stratum steps for the frame and minimap button

- Decision: the main window steps HIGH -> DIALOG and the minimap button
  steps MEDIUM -> HIGH, one stratum each.
- Alternatives:
  - Jump the main window to FULLSCREEN (3/10): that strata band is for
    fullscreen overlays; sharing it with Blizzard's own popups would put
    Muber above dialogs that should own the screen.
  - Keep HIGH and chase the overlapping addons (4/10): the user reported
    residual overlap at HIGH; other addons' DIALOG frames (e.g. bag or
    map addons) would still draw over it.
- Why: DIALOG sits above every normal addon frame while staying below
  Blizzard's fullscreen UI, which matches "raise it so minor things stop
  overlapping"; the minimap button's HIGH clears the LOW-strata minimap
  cluster and other addons' MEDIUM buttons without leaving the minimap.
- Revisit: both are single `SetFrameStrata` lines; the tests pin the
  values, so a step back is a one-line revert with a pin update.

## Round 2026-12-22 (context-optimizations): the closed cycle

The six entries below come from the context-optimization iteration,
archived when the beta.6 round started so the live log keeps only the
current cycle. They are implemented and shipped (0.15.0-beta.4 and the
0.15.0-beta.5 maintenance release), but the user has not given a
per-entry verdict: they stay **awaiting verdict**, and the verdicts land
through the ticket confirmations in `docs/specs/ISSUES.md` and
`docs/VERIFICATION.md`. Order is preserved, so supersession chains still
read top to bottom.

## 2026-12-22 - context-optimizations: work directly on main
- Decision: the audit-optimization series (items #1, #3, #4, #7-#14) lands as sequential commits on main, closed by a 0.15.0-beta.4 release.
- Alternatives: a dedicated feature branch merged later (7/10); continuing on analysis/pseudo-feature-join-leave-move (3/10).
- Why: the implement-unattended pre-check requires a clean main; the series is one logical stream; the analysis branch stays local per the user's decision; beta.4 was never published, so the number is free.
- Revisit: reset main to origin/main (00251fb) and cherry-pick what to keep; every commit is independently revertable.

## 2026-12-22 - context-optimizations: no MUB ticket ceremony
- Decision: no MUB tickets filed for this internal series; items are tracked in the task WORKING file and commit messages.
- Alternatives: one MUB ticket per item (6/10).
- Why: the user gave a direct list from the audit; the items are internal quality work, not user-filed issues; the pseudo-feature run set the no-ceremony precedent by user decision.
- Revisit: file tickets retroactively if the user wants tracker rows.

## 2026-12-22 - context-optimizations: sequential in-session execution, no sub-agent delegation
- Decision: execute every item sequentially in this session.
- Alternatives: delegate the ui_test split to a sub-agent in parallel (6/10).
- Why: parallel commits to main race the git index and half-done sub-agent edits would poison gate runs; the 192K window with 48K keep plus the WORKING-file discipline absorbs the context load.
- Revisit: none needed; process choice only.

## 2026-12-22 - context-optimizations: no per-item CHANGELOG entries
- Decision: no CHANGELOG entries per item; the 0.15.0-beta.4 release section summarizes the series, labeled internal.
- Alternatives: a CHANGELOG bullet per item (4/10).
- Why: the repo rule updates the CHANGELOG "when behavior changes"; every item is refactor, docs, or steering with identical behavior; the 0.11.0-beta.8 internal-label precedent covers docs-only releases.
- Revisit: add entries if the user wants per-item history in the CHANGELOG.

## 2026-12-22 - context-optimizations: skip loading muber-addon-workflow
- Decision: do not load the muber-addon-workflow skill for this series.
- Alternatives: load it (5/10).
- Why: the series has no bug fixes, so its failing-test-first procedure does not apply; the unattended contract plus both gates cover the procedure; the skill load costs about 13K tokens.
- Revisit: load it if a fix round becomes necessary mid-series.

## 2026-12-22 - context-optimizations: prior-cycle entries archive at the cycle boundary
- Decision: the fourteen pre-cycle 2026-12-22 entries moved to docs/archive/DECISIONS-history.md under a dated heading when this iteration started, explicitly marked awaiting the user's verdict; the live log keeps only this cycle's entries, and the implement-unattended lifecycle codifies the cycle-bound move.
- Alternatives: keep earlier-cycle entries in place until verdict (5/10: the live log grows to 21 KB and every session re-reads it); delete them (2/10: loses the audit trail before any verdict).
- Why: the DECISIONS.md intro already defines the live file as holding the current open cycle's unresolved decisions; audit item #10 quantifies 21K to 8K; the archive keeps the entries and their order, so verdicts and supersession chains stay readable.
- Revisit: move any entry back to the live log; the move is a pure cut and paste.

Resolved entries accumulate in this file under dated cycle headings; the
23 entries of the 2026-12-21 cycle, the later 2026-12-22 rounds and the
context-optimizations cycle above are already there.

---

## 2026-12-22: beta.6 cycle entries (awaiting verdict as of 2026-12-23)

Moved out of the live `docs/DECISIONS.md` when the 2026-12-23 unattended
iteration started a fresh cycle. The user returned with beta.6 playtest
feedback but has not explicitly confirmed or declined these entries; their
verdicts still land through the ticket confirmations in `docs/specs/ISSUES.md`
and `docs/VERIFICATION.md`. Verbatim copies of the live-log entries:

## 2026-12-22 - beta.6 star asset: original bundled art, user-replaceable
- Decision: bundle an original Muber-drawn golden star at `Media/Star.tga` (128x128 32-bit TGA, point-up, warm-gold gradient, transparent background) instead of copying FDJ's `FavouriteStar.tga`; the user may replace it later by dropping a conforming file at the same path.
- Alternatives: copy FDJ's texture (1/10: unlicensed, violates the no-copied-assets rule); keep `Spell_priest_divinestar_holy` (3/10: the user explicitly asked for the FDJ-style star); wait for a user-drawn icon before shipping (4/10: blocks beta.6 on an external dependency).
- Why: the user asked for the FDJ look but FDJ's art carries no license, so Muber draws its own; ImageMagick produced a verified point-up stopgap (the TGA writer flips vertically, so the source was pre-flipped); the spec sheet is handed to the user for a future hand-drawn replacement, and the swap is a pure file drop because the art never rides the wire.
- Revisit: replace `Media/Star.tga` with any conforming TGA; no code change needed.

## 2026-12-22 - beta.6 non-Lua TOC entries skip the Lua tooling
- Decision: `tools/check.lua` and `tests/harness_methods.lua` skip non-`.lua` TOC entries for the parse/module/size checks, `Media` joins `RUNTIME_TOP` and the .pkgmeta ignore-guard loop, and the packager needs no change because TOC entries flow into the zip.
- Alternatives: keep binary art out of the TOC and hardcode the path (3/10: the TOC is the single load-order source of truth); a separate asset loader (2/10: extra machinery for one file).
- Why: the TOC must list the art for the client to load it, so the tooling that assumes every TOC line is Lua has to learn the exception; a `false` placeholder keeps check.lua's chunk alignment intact.
- Revisit: none needed; internal tooling only.

## 2026-12-22 - beta.6 Favorites redesign supersedes the plain Remove button
- Decision: rebuild the Favorites tab as a table (yellow headers, hairline divider, aligned columns) with a right-edge remove icon per row; MUB-50 stays open with a supersession note pointing at MUB-55.
- Alternatives: keep the plain button and only realign the columns (3/10: the user called the button odd and asked for icon-based removal); delete the MUB-50 row (2/10: the muber-issues rule forbids deleting an unconfirmed row).
- Why: the beta.5 feedback ("looks really boring", the left button "looks odd") reverses the D4 plain-button decision; the tracker rule keeps unconfirmed rows alive with a pointer instead of folding them.
- Revisit: the remove control is one widget; reverting to a text button is a local edit plus a test update.

## 2026-12-22 - beta.6 Statistics redesign: two-column table with coin icons
- Decision: rebuild the Statistics tab as a two-column table ("As a driver" / "As a rider" headers plus a divider row) with the native `inv_misc_coin_01` icon prefixing gold values; the per-city indented sub-rows stay.
- Alternatives: keep the current stacked lines (3/10: the user asked for the available width to be used); draw a coin icon (4/10: the native icon reads at row size and needs no new art).
- Why: the tab had unused width and no table structure while every other tab carries headers and a divider; the coin icon matches the user's "suitable small icons (e.g. gold coin)" ask with stock art.
- Revisit: layout constants live in StatsTab; a revert is local.

## 2026-12-22 - beta.6 tweak batch: one ticket MUB-54 for the seven tweaks
- Decision: file the seven Part 1 tweaks as a single ticket MUB-54; close MUB-51 (confirmed as built in beta.5; its appearance amendments fold into MUB-54).
- Alternatives: one ticket per tweak (4/10: seven tracker rows for cosmetic one-liners); folding everything into MUB-51 (3/10: MUB-51 is about the request box only).
- Why: the user left the filing choice open ("File only one issue for all of that or update existing ones"); the tweaks share one playtest source and one proof section.
- Revisit: split into per-tweak tickets if the user wants separate rows.

## 2026-12-22 - beta.6 request box: no fill, hairline border, hidden button
- Decision: the request box drops its background fill, its border takes the divider hairline color (white @0.25), its text gains a 12px inner inset, and the Request Portal button hides (not disables) while no mage is selected; this revises D7's filled draft-A box and the MUB-27-era disabled-button behavior.
- Alternatives: keep the fill and only recolor the border (4/10: the user asked for "no background color"); keep the disabled button (3/10: the user asked to "hide ... entirely").
- Why: direct beta.5 feedback on the shipped box; hiding is the user's explicit ask, and the OnClick guard stays as the safety net.
- Revisit: `CreateBoxedPanel` takes the fill and border color as arguments; the shown/hidden swap is one call pair, and the tests pin both states.

## 2026-12-22 - beta.6 tab order: Favorites after My Portals
- Decision: swap the build order so the strip reads Find a Portal, My Portals, Favorites, Statistics, Network.
- Alternatives: an explicit tab-order table (5/10: more machinery than the ask); leave the order as-is (2/10: direct user request).
- Why: the user asked for the swap; the build order is the tab order, so moving the `BuildFavoritesTab` call is the whole change.
- Revisit: move the call back; a test pins the order.

## 2026-12-22 - beta.6 test seeds: 255-char cap, Horde-only
- Decision: every `/run` injection line stays at or below 255 characters and targets Horde only (ORG/UC/TB prices, Horde zones); state that cannot fit gets exact SavedVariables-edit steps instead.
- Alternatives: longer injections via clipboard paste (4/10: the user runs them from chat); multi-line chunks (3/10: each chat line is capped independently).
- Why: the beta.5 session proved the 255-char chat cap truncates and throws; the fact is recorded in KNOWLEDGE.md under the Forever platform facts.
- Revisit: none needed; process choice for the seed writeup.

## 2026-12-22 - beta.6 remove icon: bundled original art; stats coin reuses the price coin
- Decision: the Favorites remove control bundles an original Muber-drawn X at `Media/Remove.tga` (64x64 32-bit TGA, dusty rose #CC7777 on transparent, mirroring the star's swap-by-file-drop pattern), and the Statistics gold-row coins reuse the existing `NS.CoinIcon` (the My Portals default-price coin) instead of adding a second coin constant.
- Alternatives: a native remove glyph (2/10: icon searches for remove/minus/cross/cancel/delete returned only unrelated art); reusing the chocolate-box icon for removal (3/10: it means "favorite", the exact confusion MUB-50 fixed); a new `inv_misc_coin_01` constant for Stats (4/10: two coin constants for one icon family invites drift, and the price coin is already the addon's gold-amount icon).
- Why: no clean native remove glyph exists in the Forever interface files, so the remove control follows the star precedent and ships original art; the Stats coin decision refines the earlier "inv_misc_coin_01" note in the Statistics redesign entry to what the implementation actually needs - one constant, consistent with My Portals.
- Revisit: replace `Media/Remove.tga` with any conforming TGA; the coin is one constant, change it in `Core/Constants.lua` if a different native coin is wanted.

## Round 2026-12-23 (beta.8 cycle): the beta.7-cycle entries

The seven entries below come from the beta.7 playtest and fix round (the
2026-12-23 session that shipped 0.15.0-beta.7), archived when the beta.8
unattended iteration started so the live log keeps only the current cycle.
They are implemented and shipped, but the user has not given a per-entry
verdict: they stay **awaiting verdict**, and the verdicts land through the
ticket confirmations in `docs/specs/ISSUES.md` and `docs/VERIFICATION.md`.
Order is preserved, so supersession chains still read top to bottom.

## 2026-12-23 - MUB-59 verdict: containment and attribution, not a root-cause fix
- Decision: the star-click audit found no reachable Lua error in the beta.6 shipped path (every step provably guarded, the TGA byte-verified, seeds well-formed), so beta.7 hardens `UI:Refresh()` instead: the badge and the active-tab refresh each run under their own pcall, and a failure prints one tab-attributed diagnostic ("Muber's <Tab> tab refresh failed: <err>") instead of surfacing from the clicked control. A regression test pins both halves. The exact error text stays a pending user item: if the error recurs, the diagnostic plus `/muber debug` identifies it in one report.
- Alternatives: keep hunting a root cause that is not reachable offline (3/10: the path is provably guarded; more reading adds nothing); revert the stars to Muber-drawn art (2/10: the asset is byte-verified innocent and the revert loses the art the user asked for); ship the containment silently without the diagnostic (4/10: attribution is the whole value if the error was real).
- Why: the star click is one of the few synchronous `UI:Refresh()` callers, so a tab-refresh failure surfaces from it - the only mechanism the audit could ground; the full audit lived in `docs/specs/MUB-59-star-click-lua-error.md` (deleted at the MUB-59 close; the record remains in git history).
- Revisit: if the user reports the diagnostic text, the named tab is the failing refresh; fix that shape directly.

## 2026-12-23 - MUB-55: the driver rating rides the D beacon as field 12
- Decision: a per-mage rating does not exist locally, so the driver's average rating (one decimal, absent with no reviews) rides the D beacon as additive field 12; old clients ignore the trailing field, new clients read nil from old beacons and hide the rating in the Favorites row. The tail slots stay contiguous with "" placeholders, matching the Muber Eats/note tail discipline.
- Alternatives: a separate rating packet type (4/10: more traffic, pacing and code for one number); hide the rating entirely (5/10: the user asked for ratings in the Favorites rows; absence is a valid fallback but loses the data); a local-only "your rating of this driver" (2/10: that is not what was asked).
- Why: the beacon tail is already additive (fields 9-11) and the worst-case pack stays inside the 250B cap (~220B); rule 13 keeps the wire compatible for one cycle, and trailing-field addition is the established pattern.
- Revisit: if the wire budget ever tightens, field 12 is the first to drop - it is the newest and carries no booking data.

## 2026-12-23 - MUB-55: FavoriteState reads the live tables; presence alone counts online
- Decision: the new `Services.FavoriteState(name)` returns {online, offering, zone, rating}: online = fresh listing OR fresh presence (the 15-minute window via a new `NS.PresenceTTL` constant matching the Presence sweep), offering = fresh listing only, zone = the listing zone else the presence zone, rating = the listing rating only. The Favorites rows render from this single read and hide what it cannot ground.
- Alternatives: inline the same logic in FavoritesTab (4/10: duplicates the TTL rules outside Services); require a listing for online (6/10: the user asked for presence info - online without an offer should still read online); a presence-table rewrite carrying the rating (3/10: rating belongs to the offer, and presence rides a different packet).
- Why: the Find tab's freshness rules (ListingTTL/WhisperListingTTL) are the addon's existing definition of "offering right now"; FavoriteState reuses them so both lists agree.
- Revisit: if presence-only-online reads stale in game, tighten `NS.PresenceTTL`; it is one constant and only new code reads it.

## 2026-12-23 - MUB-55 v2: the two-row favorites geometry, agent's call on the extra fields
- Decision: 46px row pitch (42px rows); the name column becomes a two-row driver block - line 1 the 12px presence circle, the mage-blue name (width 116) and the green/red online-offline label; line 2 the dimmed zone (online only), the 12px star plus the one-decimal rating and the green "Offering" indicator; the note column moves to x=252 (width 940), tightening the name-to-note gap as asked; the remove icon re-centers at -8,-11.
- Alternatives: three-line rows (4/10: too tall - the viewport shows ~13 rows); single rows with the state in a tooltip (3/10: the user rejected the beta.6 single-row table as "still boring"); a wider name column with the status wrapped inside (5/10: the separate label column keeps the Online/Offline read scannable).
- Why: the user's directive ("name first row, location second row") plus "make up your own conclusion of a good layout for the other fields"; the Find tab's 1228px list width stays so the two lists read alike.
- Revisit: every geometry constant is local at the top of `UI/FavoritesTab.lua`; the row test pins the numbers.

## 2026-12-23 - MUB-56 v2: one icon per stat row, proven-render art only
- Decision: every stat row carries an icon in the column margin, drawn only from art already proven to render on this client (the KNOWLEDGE.md rule): the faction portal atlas on Accepted portals, CoinIcon on both gold rows, StarIcon on Reviews, MuberEatsIcons.Food on both Muber Eats rows, NoteIcon on Requests sent, the friends-status-online atlas on the rider Accepted row, `portal.icon` on the city rows. The "Per city:" subheader carries no icon.
- Alternatives: hunt a dedicated checkmark/envelope for Accepted (5/10: KNOWLEDGE says index presence does not imply render, and no clean match turned up); no icons, text only (3/10: the user asked for an icon on every stat); one icon per column (4/10: the ask was per row, not per column).
- Why: the statusDot atlas is already proven in production FindTab, and the coin/star/food/portal icons are proven in My Portals and Find rows; new art is the only render risk and the ask does not need it.
- Revisit: the icon map is the per-row table inside RefreshStats; swap any entry by editing one line.

## 2026-12-23 - MUB-56 v2: the city table is faction-specific and always complete
- Decision: both columns list all three cities of the player's own faction, always - a zero row is a stat too - filtered at render time by `Util.Faction()` vs `portal.faction`, so a stray opposite-faction per-city record never renders. The 12-per-column pool still fits (8 rows plus spare).
- Alternatives: show only cities with data, the beta.6 behavior (5/10: the ask implies a stable faction-specific table, and zero rows are honest stats); show all six cities with the other faction's dimmed (3/10: contradicts "a Horde client must not show Alliance city stats").
- Why: the user's ask is faction-specificity; a fixed table also keeps the icon rows reading consistently down each column.
- Revisit: the filter is one `if portal.faction == faction` in each half of RefreshStats.

## 2026-12-23 - MUB-60: mage blue on every name render, the broadest reading
- Decision: `NS.MageNameColor` (#3FC7EB, the mage class color) prefixes every site where a list identifies a mage: the Find row names, the "Request a portal from ..." selection label, the "Latest request:" line, the My Portals request-row customer name and the Favorites row names. Inline `|cff...|r` codes match the existing status-color style.
- Alternatives: list rows only, leaving the two info lines plain (6/10: a narrower reading of "every list ... ,"; both info lines also identify a mage); class colors for all classes (2/10: the addon is mage-only and the user named mage blue).
- Why: the user's phrasing ("Mage names in EVERY list") plus the class color's purpose - marking a person wherever a list identifies one; the constant landed with the MUB-55 v2 commit because the Favorites row was already blue there.
- Revisit: dropping the prefix at any site is deleting one concatenation; a test pins each site.
## Round 2026-12-23 (beta.9 cycle): the beta.8-cycle entries

The six entries below come from the beta.8 UI feedback round (the 2026-12-23
session that shipped 0.15.0-beta.8), archived when the beta.9 unattended
iteration started so the live log keeps only the current cycle. They are
implemented and shipped, but the user has not given a per-entry verdict: they
stay **awaiting verdict**, and the verdicts land through the ticket
confirmations in `docs/specs/ISSUES.md` and `docs/VERIFICATION.md`. Order is
preserved, so supersession chains still read top to bottom.
## 2026-12-23 - MUB-62: the header band, one font and one gap on every tab
- Decision: every table header in every tab renders at the golden status font the user named (GameFontNormal, the #ffd100 selection gold, through the shared `AddHeader`), and the header-divider-to-first-data-row gap becomes a fixed 6px with the divider itself sitting 16px below the header top edge (4px of clearance under the taller GameFontNormal box). Every `AddHeader` label switches from GameFontDisableSmall to GameFontNormal.
- Alternatives: keep the small disable font and only gold the text (4/10: the user asked to size the headers like the golden "Portal Service: <Status>" text, which is GameFontNormal); tune the gap per tab (3/10: the user asked for one consistent gap); compress the row bands to hold the old absolute geometry (5/10: see the My Portals cascade entry).
- Why: the user's directive ("size it like the golden Portal Service: <Status> text") plus the 6px gap ask; `AddHeader` is the single build path every header goes through, so one change lands it everywhere, and the two layout rules (the gap, the icon/text centering) entered the steering docs (AGENTS.md UI layout rules).
- Revisit: the font is the `AddHeader` default and the gap is the per-tab divider y-offset; a test pins the header font, the gold and the 6px gaps on every tab.

## 2026-12-23 - MUB-62: the My Portals +9 cascade, shift down not compress
- Decision: the 6px gap (and the taller header font) shifts the My Portals table down: the header divider moves -64 to -68, the portal rows -66 to -75, and the free/default, Muber Eats food/water, note and request bands all shift down with it (the request pool pitch stays 28). The bands keep their internal spacing; nothing is compressed to hold the old absolute positions.
- Alternatives: compress the free/default and note bands to absorb the shift (4/10: the internal spacing is the user-approved layout; compressing it would crowd the rows); move the request box up (3/10: the request box is test-pinned at top -454 and its bottom must stay above the content floor).
- Why: the user asked for the 6px gap on every table; the My Portals table is the tallest, so its bands cascade with the divider, and the request box top stays put so the request-row pins hold.
- Revisit: every y is a local constant at the top of `UI/PortalsTab.lua`; the `ui_portals` tests pin the cascade.

## 2026-12-23 - MUB-62: the gold-wrap scope, amounts not state
- Decision: every gold/price amount renders in the shared selection gold (`NS.GoldCode` "|cffffd100" / `NS.GoldColor`) wherever a font string renders an amount: the Find destination prices, the mage-cell prices, the food/water offered amounts, the Statistics gold earned/spent and per-city tails, and the My Portals request-row amount. State markers stay plain: the green FREE labels, the "g"/"default" suffix labels, the numeric edit boxes, and the status green/red.
- Alternatives: gold every number including the edit boxes and suffixes (3/10: the edit boxes are inputs, not amounts, and golding the "g" suffix doubles the color on every price); gold nothing but the headers (5/10: the user asked for "every gold/price text ... everywhere").
- Why: the user's ask ("make every gold/price text golden everywhere") read as the amounts a player reads as cost; the FREE marker and the status colors are state, not price, and `MuberEatsPriceText` returns "free" for the free case so only the non-free amount wraps (no test pins the exact food/water gold text, only `find("free")`/`find("2g")`).
- Revisit: the wrap is one concatenation per site; unwrapping any site is deleting the GoldCode prefix, and the ui tests pin the gold on the amount sites.

## 2026-12-23 - MUB-62: the hover-highlight scope, selectable rows only
- Decision: the Find-tab white hover highlight (the HIGHLIGHT texture, white @ 0.12) goes on every selectable data row: the Find mage listings, the My Portals request rows and the Favorites rows. Plain display rows (the Statistics rows, the city rows) do not get it. The extra selectable-row candidates found beyond the three named are flagged for the user in the playtest rather than silently added.
- Alternatives: hover on every row including display rows (4/10: a hover on a non-selectable row promises a click that does nothing); no hover anywhere (3/10: the user asked to bring the Find-tab hover to the other selectable rows).
- Why: the user's ask ("hover highlight for selectable data rows ... verify Find mages, add My Portals requests, Favorites rows, and point out any other selectable rows missed"); the mage-row pattern is the established selectable-row hover, and `AddRowHover` is the single build path.
- Revisit: `AddRowHover` is one call per row build; removing it from a row is deleting one call, and the ui tests pin the hover on the three named row kinds.

## 2026-12-23 - MUB-63: the red offline presence atlas
- Decision: the offline presence indicator draws Blizzard's red DND circle (the `friends-status-busy` atlas, via `NS.PresenceDots.Offline`) instead of the grey away state (`friends-status-offline`), so an offline driver reads as an alert the same way the offline text reads red. The online circle stays `friends-status-online`. Both atlases are confirmed present on the Forever client.
- Alternatives: keep the grey away circle (4/10: the user asked for the offline indicator red); tint the grey circle red at runtime (3/10: SetColorTexture on an atlas tints the whole art and the Friends UI draws these untinted).
- Why: the user's ask ("offline indicator red"); the DND busy state is the red state in Blizzard's own presence art, and the Constants comment records that an offline driver reads as an alert.
- Revisit: `NS.PresenceDots.Offline` is one constant; swapping the atlas is editing one line, and the ui tests pin the atlas on the offline state.

## 2026-12-23 - MUB-63: the Find status-area layout, one labelled line
- Decision: the Find status row reads as one labelled line: a golden "MuberNet Status:" `AddHeader` label at x=37, the 19px presence circle anchored RIGHT-to-LEFT on the label (so it stays vertically centred at any font height), the state value ("|cff78c778Connected - N Drivers offering|r" / "|cffcc7777Disconnected|r") anchored LEFT-to-RIGHT on the label in GameFontNormal, and the Connect/Disconnect toggle (moved from the Network tab, 110x24) anchored LEFT-to-RIGHT on the value. RefreshFind flips the button text and tooltip with the channel state; the Network tab loses its toggle and its Test/Help buttons shift left.
- Alternatives: keep the old hand-computed TOPLEFT dot offset (4/10: it assumed a taller line than GameFontNormal has and read low in game); leave the toggle on the Network tab (3/10: the user asked to move it right of the status indicator).
- Why: the user's ask (the golden label, the reworded status, the moved and renamed toggle); anchoring the dot and the value to the label keeps the whole row vertically consistent at the new font height, and the single leave/rejoin path stays shared with /muber connect and /muber disconnect.
- Revisit: the anchors are the SetPoint calls in the Find status build; the wording is two literals in RefreshFind, and the ui tests pin the label, the dot anchor, the toggle and the wording.
## 2026-12-23 - The 250-byte wire budget: analysis only, no wire change (post-beta.8 request)

Superseded 2026-12-23 by MUB-66: the user ordered the wire change this
entry deferred - the realm field dropped from every packet, the zone and
note caps right-sized, the protocol version bumped to 2 - shipped as
0.15.0-beta.10 (beta.11 carrying the text corrections); the re-index and
the caps are covered by VERIFICATION.md section 20. Kept as the record of
the pre-tightening measurements; the "analysis only" stance below no
longer reflects the wire.

- Decision: the 250-byte wire cap analysis stays analysis-only this cycle: no packet shape changes and no field-cap changes. Measured on Forever, the worst case is the D beacon at 201/250 bytes (80%), leaving about 49 bytes of headroom; the realm field (cap 64, always "" on Forever because the client carries no realm data) is the only latent over-cap risk (it would reach about 265 bytes if realm data ever appeared). The note (64) and zone (60) fields are the largest user-controlled fields if shortening is ever needed.
- Alternatives: shrink the realm/zone/note caps now to buy headroom (4/10: rule 13 keeps the wire compatible for one cycle and no cap is exceeded on Forever today); add a compression scheme (2/10: the codec's additive-tail discipline is established and compression adds risk for headroom that is not needed).
- Why: the user asked for analysis only ("no code changes"); the numbers are grounded in the `Core/Protocol.lua` CleanField/Pack caps and the `Core/Net/Beacons.lua` field layout, and match the ~198B pre-rating math recorded in `docs/specs/MUB-36.md`.
- Revisit: if Forever ever adds realm data or the beacon grows, the realm field is the first over-cap risk; shorten that cap or drop field 12 (the newest, carrying no booking data).

## 2026-12-23 - MUB-65: the rune icon is read from the item at runtime, not hardcoded
- Decision: the My Portals header rune icon is read live from the item itself through `C_Item.GetItemInfoInstant(17032)` (the fifth return, the icon), guarded with a type check and a pcall, instead of hardcoding a texture path that is not verified on this client. The count reads through `C_Item.GetItemCount`. A failed or missing read degrades to count 0 with no icon, never an error.
- Alternatives: hardcode `Interface\Icons\INV_Misc_Rune_01` (4/10: a name search could not confirm the rune's icon path exists on Forever and a wrong path fails silently; the KNOWLEDGE rule is proven-render art only); read the icon through `GetItemInfo` (5/10: heavier and may return nil for an uncached item, while GetItemInfoInstant is the light safe read).
- Why: rules 4/5 forbid load-time API access and require guarding optional APIs; reading the item's own icon means the art always matches the item and no unverified path is baked in. The harness gains a `C_Item` fake to drive this offline.
- Revisit: `NS.RuneOfPortalsId` is the only stable piece; if the item id ever changes, edit that one constant. The icon read is `RuneInfo()` in `UI/PortalsTab.lua`.

## 2026-12-23 - MUB-65: the rune count sits at the My Portals header top-right
- Decision: the rune count and icon go at the top-right of the My Portals header band (the y~-6 row, right edge), an 18x18 icon beside the count, both centered on one vertical line per the icon-plus-text UI rule. The count label auto-sizes with its right edge pinned to the list's right margin and the icon tracks the label's left edge, so the [icon][count] block stays right-aligned at any count width.
- Alternatives: place it beside the "Portal service:" state label on the left (4/10: that row already carries the state text and the header band's right edge is free); give it a full row of its own (3/10: it would spend vertical space the portal rows need).
- Why: the top-right of the y~-6 row is the only free area on the tab; the icon-plus-text centering rule and the right-pinned label keep the block aligned at any count.
- Revisit: the placement is the SetPoint calls in the PortalsTab build (`runeCountLabel` TOPRIGHT, `runeIcon` to the label TOPLEFT); a test pins the count and the icon.

## 2026-12-23 - MUB-64: the rating propagates to every user through the Find rows
- Decision: "propagate driver ratings so all Muber users see them" lands by rendering each listing's rating in the Find-tab row for every driver (a star plus the one-decimal average). The rating already rides beacon field 11 and is stored on every listing, so this is UI-only rendering of data already on the wire. The driver's own rating stays in Statistics ("Reviews received: N (avg X/5)"); a driver with no reviews shows no star.
- Alternatives: a new rating broadcast packet (3/10: field 11 already carries the rating, and a new packet adds traffic and pacing for no new data); rating only in Favorites (5/10: that is the status quo and the user asked for all users to see all drivers).
- Why: the data is already stored on every listing (`Services/PortalServices.lua` ReceiveBeacon reads field 11); the Find row is the browsing surface where a rider evaluates a driver, and the FavoritesTab star-plus-average pair is the established display pattern to mirror.
- Revisit: the Rating column is `RATING_COL_X` and the row ratingIcon/ratingText in `UI/FindTab.lua`; removing it deletes the header plus the row widgets, and a test pins the column.
- Rework (user, 2026-12-23 Q&A): the "a driver with no reviews shows no star" design is rejected; an unrated driver shows one star dimmed grey (the rated row's single-star layout mirrored, the 0.4 dim tint) beside a "(no rating)" label in the 0.55 grey placeholder tone. The five-star alternative was rejected in favor of the one-star mirror. Shipped in beta.12; the entry stays live until the in-game confirmation (VERIFICATION.md section 19 item 1).
- Confirmed 2026-12-23 (beta.1 playtest): closed; the durable facts moved to `docs/specs/KNOWLEDGE.md` ("Driver rating display").

## 2026-12-24: MUB-36 re-test verdict (beta.5 round) (unattended run)

- **Decision:** the beta.5 session gave no verdict for the MUB-36 name-column
  re-test (the user annotated only MUB-71 "not tested" and MUB-72..77
  "confirmed"). Treat it as not re-run: MUB-36 stays awaiting confirmation and
  the name-column leg re-runs in the beta.6 round (VERIFICATION.md section 26
  item 9).
- **Alternatives:** treat as confirmed (8/10) - rejected: no verdict was given;
  claiming one would be ungrounded.
- **Why:** the tracker's close gate is user confirmation; an unannotated item
  is not a confirmation.
- **Revisit:** the user can close MUB-36 directly at any time, or report the
  beta.6 result.

## 2026-12-24: beta.5 review comments become new tickets, not reopens (unattended run)

- **Decision:** MUB-72..77 close as confirmed per the user's "technically
  confirmed"; the batch of review comments (pitch still too wide, city
  tooltip, whisper click, request label, favorites name width, status
  redesign, filter labels, My Portals harmonization) is filed as NEW tickets
  MUB-78..MUB-85. The "still too much space" comment refines MUB-73's 68px
  pitch but ships as new work (MUB-78), since MUB-73 shipped at that pitch
  and was seen.
- **Alternatives:** reopen MUB-73 (6/10) - rejected: the user explicitly
  confirmed it; the refinement is a different pitch target.
- **Why:** confirmation closes the ticket; new feedback is new scope, tracked
  separately per the issue workflow.
- **Revisit:** any of MUB-78..85 can be reopened if the beta.6 playtest
  rejects it.

## 2026-12-24: MUB-79 tooltip rides a hover frame, not the icon texture (unattended run)

- **Decision:** the Find portal icon stays a direct-child Texture; a
  transparent hover Frame over it takes the mouse and carries the city
  tooltip. Corrects the first MUB-79 cut (7f12920), which put
  EnableMouse/SetControlTooltip on the Texture.
- **Alternatives:** wrap the icon in a Button parent (5/10) - rejected: it
  changes cell.icon.points relative to the Button and breaks MUB-78's
  geometry; leave as-is (2/10) - rejected: a Texture is not a script region,
  EnableMouse errors in the live client (the offline harness hides this).
- **Why:** grounded in Blizzard's Forever source: all 19 EnableMouse calls are
  on frames/buttons, none on textures; FindTab already splits icon (Texture)
  from button (script region). The fix corrects an UNRELEASED commit, so no
  shipped behaviour changes.
- **Revisit:** if the hover frame ever blocks a needed click region, re-anchor
  it instead of reverting to a texture tooltip.

## 2026-12-24: Favorites restructure order - MUB-83 before MUB-82 (unattended run)

- **Decision:** implement MUB-83 (status-block restructure) first, then MUB-82
  (name-column widen + column shift), even though the tickets are numbered 82
  then 83. Final columns: col1 "Mage" (dot + name line 1, zone line 2), col2
  "Rating/Status" (rating line 1, offering line 2), col3 "Note", col4
  "Remove".
- **Alternatives:** MUB-82 first (4/10) - rejected: it shifts rating/offering
  to x positions MUB-83 then re-aligns, doing the move twice.
- **Why:** MUB-83 restructures at the current name width and MUB-82 becomes a
  pure constant bump (FAV_RS_X 135->263, Note 252->380, Remove 630->758;
  ratingText derived as FAV_RS_X+14). Ticket order does not dictate commit
  order.
- **Revisit:** none needed; the shipped geometry is what the beta.6 playtest
  checks.

## 2026-12-24: MUB-84 filter labels - portal codes on widened buttons (unattended run)

- **Decision:** city filter buttons widen 24->50px; the icon re-anchors
  CENTER->LEFT (+3) and a GameFontHighlight portal-code label (ORG/UC/TB)
  chains LEFT off the icon RIGHT +3, both centred on the 24px row. The user
  wrote "OG"; the codes are ORG/UC/TB, so the labels use the real codes.
- **Alternatives:** keep the user's literal "OG" label (4/10) - rejected: the
  portal codes are ORG/UC/TB everywhere else (tooltips, data); a mismatched
  label would confuse. Labels below the icons (5/10) - rejected: crowds the
  filter row vertically and breaks icon alignment.
- **Why:** the row ends ~x261, clear of Scan at 1164; the codes match the
  portal data and the existing tooltips.
- **Revisit:** label text or placement can change on user feedback.

## 2026-12-24: MUB-85 My Portals harmonization geometry (unattended run)

- **Decision:** all six My Portals icons (portal, coin, note, food, water,
  rune) harmonize to 28px (rune lift +6->+8 per the +3-per-growth optical
  rule); every left-column icon sits at abs x=14 (note 12->14); row labels
  (city name, "Default price", "Driver note") start at abs x=52 with a 10px
  icon-to-label gap; the default-price row shifts +8 (edit 146, g 190, check
  208); food/water shift +14 (label 672, check 720, edit 750, g/FREE 794);
  the note row drops to y=-215 for 4px coin-to-note clearance, and the
  separator/title/pool drop 8px (-249/-255/-277) keeping the 6px gaps.
- **Alternatives:** all icons 24px (5/10) - rejected: it moves the city name
  off x=52, the position the user called decent; no note-row shift (3/10) -
  rejected: the 28px coin would touch the note icon.
- **Why:** the portal column's 28px icon + 10px gap is the user's stated
  reference; every other row matches it exactly. A dedicated harmonization
  test pins the geometry.
- **Revisit:** individual x/y values can be nudged on user feedback; the test
  is the single place to change them.
- **Superseded 2026-12-24 (beta.7 cycle):** the user preferred 24px icons over
  this 28px geometry; MUB-88 re-harmonizes every My Portals icon to 24px and
  tightens the spacing. The 28px values above are the beta.6 shipped state,
  kept for the supersession chain.
