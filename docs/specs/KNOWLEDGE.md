# MuberX grounded knowledge

Facts discovered and grounded over time that MUST be retained so they do
not need to be re-analyzed: platform quirks, engine behavior, and design
decisions whose reasoning would otherwise be lost.

House rules for this file:

- Keep entries tight: one fact, one to three lines. The fact
  stands on its own; git history and the CHANGELOG carry the
  provenance.
- Do not duplicate what already has a home: AGENTS.md rules, the
  `.agents/skills/muberx-addon-workflow/references/` pages (taint,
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
  ()
- `CHAT_MSG_ADDON` carries no guid and the client exposes no name-to-guid
  API, so addons cannot build guid-based chat filters. ()
- `Interface\Icons\inv_12_mage_portal` exists in the Forever file index
  (FileDataID 7294992) but does not render in game: the addon list
  showed the default question mark, and the icon probe showed
  nothing. Index presence does not imply in-game render. Verified surfaces:
  `## IconAtlas:` (TOC) and `SetNormalAtlas` (frames); file-path icons that
  render: `INV_Misc_Map_01`, `INV_Misc_Gear_01`, and the city portal icons
  `spell_arcane_portal<city>` (on portal buttons since ). The
  production `MinimapButtonIcon` was repointed to
  `Interface\Icons\spell_arcane_portalstormwind` on the same evidence
  (<version>-); that constant has had no consumer since 
  (<version>-) removed the LibDBIcon path. The `dungeon` minimap atlas
  () renders as the addon-list icon after a full client
  restart. (; ; playtest)
- Forever has no `SetMotionScriptsWhileAllowed` and its CheckButtons have
  no `SetEnabled` (regular Buttons do); a mouse-disabled control can never
  show a tooltip (OnEnter never fires). MuberX hides unlearned portal checks
  entirely () and disables the Request Ride button while
  nothing is selected, accepting that its tooltip does not show in that
  state; disabled buttons rely on the native grey-out, the extra SetAlpha
  wash was removed ( ; <version>-).
  `SetEnabled`/`EnableMouse` are lockdown-sensitive and gated on
  `Util.CanMutateUI`. (, )
- Forever FontStrings accept `OnEnter`/`OnLeave` scripts but reject `OnClick` (the client raises "script type not supported by this object"); a clickable text label needs a transparent Button layered over the FontString. (<version>-)
- The `BasicFrameTemplate` family (`BaseBasicFrameTemplate`, the ancestor of `BasicFrameTemplateWithInset`) already ships a `CloseButton`; an addon that creates its own close button on top ends up with two overlapping X's. (<version>- playtest)
- A plain `CreateFrame("Button", ...)` with no template is a SimpleButton: `SetText` alone renders no label, because the label has no font object. `SetNormalFontObject("GameFontNormal")` (plus `SetHighlightFontObject`) before `SetText` is required; `GetFontString()` returns nil until then, and coloring its text after `SetText` (the `UI/Widgets.lua` `CreateButton` Modern branch) is the only coloring path. Templated buttons ship a `NormalFont` in the template and need neither. The harness models this (`tests/harness_world.lua` `GetFontString`, `tests/harness_strictness_test.lua`); `tests/beta10_test.lua` pins the factory. (<version>-)
- Frames have no `.width` / `.height` fields on the client: size lives
  behind `GetWidth()` / `GetHeight()`. The harness stores `self.width`
  and `self.height` on the frame table, so a direct field read passes
  offline and crashes in game ( rate-row refresh). Runtime code
  must use the accessors or the value just passed to `SetWidth` /
  `SetHeight`; `tools/check.lua` check 13 bans the field reads in TOC
  files. Tests may keep using the harness field. (<version>-)
- Inline chat icon probes (`/run print("|T...|t")`, `|A:...|a`) are not
  reliable evidence on Forever: the probes echoed the command
  text instead of rendering the escape sequences (a chat-frame or command
  entry quirk, not a texture verdict). Use the large-frame probe (a frame
  with `SetTexture`) or the `GetFileIDFromPath` / `GetAtlasInfo` dumps
  instead. ( playtest, VERIFICATION.md results table)
- MinimapButtonButton collects a frame only when `frame:GetName()` is
  non-nil; unnamed addon frames are invisible to it. ()
- No LibStub/LibDBIcon-1.0 dependency by design: (<version>-)
  removed the optional grouping path (a fragile cross-addon dependency that
  never engaged; hard rule 3 requires a dependency-free addon). MuberX draws
  its own minimap button and names the frame so button-manager addons can
  still list it. (<version>-)
- Minimap ring geometry (measured ): the FDJ ring atlas 136430
  (64x64, drawn 54x54) has its hole bbox center off the cell center, and
  the `mageportalalliance` glyph mass centroid sits 0.675px left / 1.3px
  below it; WoW `SetPoint` offsetY is y-up. FDJ's own TOPLEFT(-1, 1) lands
  the hole 1.2px right of a 31x31 button's center; MuberX's TOPLEFT(-2, 1)
  centers the hole to within 0.2px. ( revision 4)
- Forever's name APIs return two values: `UnitName`, `UnitFullName` and
  `UnitNameUnmodified` each return (firstname, surname); neither value
  alone is the display name and the second value is NOT a realm. The full
  display name is firstname .. " " .. surname. (field probe
  )
- Character names on Forever are first name + surname, each field
  capped at 12 letters (`letters="12"` on BOTH the first-name and
  surname edit boxes in the client's own Blizzard_CharacterCreate
  Camelot XML), so the longest display name is 12 + 1 space + 12 =
  25 chars, with no realm suffix and no hyphens. This cap applies
  everywhere a player name is sized, truncated, keyed or displayed:
  any UI column or label must fit 25 chars (the Find and Favorites
  name columns are 232px at a per-character pitch, the Find rate-row
  label measures the full display name with `GetStringWidth` so its
  stars hug the text at any length), and any keyed lookup goes
  through `NameKey` (lowercase, spaces and hyphens stripped), never
  a hand-typed key or a 12-char assumption. A shorter assumed cap
  truncates real players (the name column at 12 chars cut
  the user's own 14-char name; the rate row first budgeted
  12, then 7.5px/char clipped an all-caps 25-char name). (
  grounded )
- Forever display names are `First Last` in Title Case (first letter
  capital, the rest lower), letters only, each part at most 12 and the
  whole at most 25 (12 + 1 space + 12). Seeded names follow the same
  shape and are generated to sound real while being very unlikely to
  exist, so a seed never collides with a real player; repeated-letter
  stand-ins and numbered role labels are banned (AGENTS.md rule 21,
  enforced in `tools/check.lua` check 9).
- A listing's whisper address is a transport form and may be
  concatenated with a hyphenated suffix (`ZedArcher-Realm`); it is not
  an invite target. Invites go to the stored `First Last` display name
  only (`listing.name`, `record.name`, or the packet sender), gated
  through `Util.CleanPlayerName` so a key or hyphenated form is refused.
- Forever has no realm data: `GetRealmName` and `GetNormalizedRealmName`
  return empty strings and `GetRealmID` returns 0. Reading
  `UnitFullName[2]` as a realm yields the player's surname - that is
  exactly the "Realm identity: Ashbourne" bug. 
- Forever player names contain no hyphens (no realm names either; the
  user confirmed this on ). `Util.ShortName`'s
  `gsub("%-.*$", "")` hyphen-strip is a realm-name-era artifact that is
  unreachable on real Forever names, so it stays a dormant quirk, not a
  bug; `Util.CleanPlayerName` still accepts hyphens inside tokens but no
  real name exercises that. ()
- Forever's geographic identity is `GetCurrentRegion` (3) /
  `GetCurrentRegionName` ("EU"). No client API exposes the faction
  ruleset (PVP/Normal/RP-PVP); `C_GameRules.GetActiveGameMode` /
  `GetCurrentGameModeRecordID` are content game modes, not rulesets.
  `Util.Ruleset()` therefore always returns nil on Forever and the
  helper/seed registry accepts only GLOBAL data. 
- `UnitFactionGroup("player")` on Forever returns (faction, faction),
  e.g. "Horde", "Horde"; retail returns (group, race). MuberX reads only
  the first value. 
- `Util.PlayerKey()` reads both `UnitName` return values and rejoins them,
  so on Forever it is the FULL-NAME key ("tinksashbourne"), not
  first-name-only. ()
- The offline test harness default client returns a single full name from
  `UnitName` and (name, realm) from `UnitFullName`; the `nameSplit` client
  option models the real Forever shape ((firstname, surname), empty realm
  strings, region name) and the regression tests run against it.
  ()
- `C_ChatInfo.RequestCanLocalWhisperTarget` and
  `CAN_LOCAL_WHISPER_TARGET_RESPONSE` exist on Forever per the API tools
  (). The in-game probe was partial: the pcall
  registration steps returned true, but the listener snippet failed with
  `'=' expected near '<eof>'` (chat input truncated the command) and no
  response event was ever observed, so the request/response path stays
  unmeasured. closes as not feasible on API grounds instead: the
  signature is GUID-only, the flag is `AllowedWhenUntainted`, and Forever
  has no name-to-GUID API. ( evaluation)
- `UICheckButtonTemplate` exists on Forever (probe returned a
  template table) and is pure art: no OnClick script and no auto-toggle,
  so production must toggle explicitly via `SetChecked`. The arrow glyph
  `->` (U+2192) renders in the game font. (<version>-)
- `C_ChatInfo.AreOutgoingAddonChatMessagesRestricted()` is true on both
  the paid and the trial account on this realm, and has no impact on
  sending: the paid account's addon whispers and channel hellos arrive
  with the flag true. The flag is display-only (`/muberx debug`); never
  infer blocked sends from it. The trial restriction is account-based
  and narrower: the trial client's outgoing **addon** messages (channel
  and whisper alike) are accepted locally (`lastResult=0`) but dropped
  server-side and never reach a peer, and its invites are refused.
  Plain whispers from a trial account only arrive as a reply: an
  unprompted trial `/w` (or addon `ChatWhisper`) reaches nobody, while
  the trial can whisper back once a non-trial account has whispered it
  first. Grouping does not change
  this: the B->A addon whisper was dropped ungrouped and grouped alike,
  while A->B arrived in both states. Two-way addon presence needs a
  non-trial second account; one-way A->B addon traffic and plain-chat
  traffic both work. ( playtest, 0.23.0-beta.4; trial whisper
  response-only rule confirmed, 0.24.0-beta.1)
- `LeaveChannelByName` is a bare legacy global on Forever: there is no
  `C_ChatInfo.LeaveChannelByName` variant, and Blizzard's own `/leave` and
  the ChannelList UI call the bare global with a plain name. A channel
  leave must also set a persistent flag the maintenance ticker honors, or
  the 5s join retry re-joins behind the user's back. (
  <version>-)
- The chat command input caps every `/run` line at 255 characters: a longer
  snippet is truncated mid-token and the client raises a Lua syntax error
  (`'}' expected near '<eof>'`). Multi-step test injections must keep each
  `/run` line at or below 255 chars or deliver state through SavedVariables
  edits instead. ( playtest; the 
  `RequestCanLocalWhisperTarget` probe above hit the same truncation.)
- Test seed commands that write `MuberX.State.*` / `MuberXDB.*` tables directly
  bypass the production mutators and their refresh calls, so the seeded state
  never reaches the rendered UI on its own. Every seed snippet therefore ends
  with a trailing `; MuberX.UI:Refresh()` to force one redraw. Seed listings
  also expire with the normal ListingTTL, so a seeded proof must be run in the
  same session it is typed. ( feedback, section 22)
- Seeded listings and favorites must be keyed by `Util.NameKey(display name)`,
  never by the raw name: production keys every state table by the canonical
  key and the selection and toggle paths resolve by NameKey, so a raw-name
  key renders its row but breaks selection and removal (the session's
  max-name seed keyed "maxname" and the select-a-driver box stayed empty;
  seed-side only). A Lua table constructor's `name=value` field is a string
  key, so a seed's `prices={ORG=2}` needs no quoting. ( 
  round)
- The Forever client's TOC loader cannot open a non-Lua entry: listing a
  media asset in MuberX.toc raises "MuberX.toc:36 Couldn't open
  Interface/AddOns/MuberX/Media/Star.tga" at every login, even though the
  file is a valid TGA, byte-identical in repo, zip and install, and the
  runtime SetTexture loads it fine. It is not a copy race - a clean
  delete-then-copy install reproduced it on . Media must never be
  listed in the TOC; it ships through tools/package.lua's explicit list
  (CurseForge's .pkgmeta ships it independently), and check.lua fails any
  non-Lua TOC entry. (; the earlier "load race" reading
  was wrong)
- Lua truncates a function call that is not the last argument to a single
  value: SetColorTexture(unpack(gold), 1) passes only (gold[1], 1), and the
  Forever client rejects the two-component call with "bad argument #1 to
  SetColorTexture". Color components must be indexed explicitly
  (GoldColor[1], GoldColor[2], GoldColor[3]), never unpacked in a non-tail
  position; the harness SetColorTexture fake now requires colorR/G/B so this
  class of bug fails tests offline. ()
- The star-click path was audited and found clean (no reachable Lua
  error) and confirmed in game ( session): stars render, clicking
  rates, no error. UI:Refresh() pcall-guards the badge and the active
  tab, so any widget failure prints "MuberX's <Tab> tab refresh failed:
  ..." with the tab named instead of a bare error; that diagnostic plus
  `/muberx debug` grounds any future refresh error in one report.
  (closed)
- SOUNDKIT availability is not the fit criterion on Forever: modern kits
  (MoP and later) play fine on the Forever client - the user's criteria
  are era of origin and notification theme, never availability. For kit
  names, the era-partitioned Vanilla/TBC/Wrath SoundKitConstants.lua
  files in the UI source are contaminated (a shared repo across
  expansions) and are NOT an era oracle; the Forever mainline
  `Blizzard_SharedXML/Mainline/SoundKitConstants.lua` table is the only
  reliable name oracle, and a wrong name fails silently in game
  (`SOUNDKIT[kit]` nil, PlaySoundKit returns false), so every kit name
  must be grounded against that table. (grounded )
- Table headers and data cells must share an x origin: the Find/Favorites
  headers anchor to the tab frame while the rows sit in a scroll child the
  scroll frame places right of that anchor, so a cell anchored to the tab
  frame's x renders right of its header (the whole of ). Rule: anchor
  the header to the list left plus the column x, and put the cell at the
  column x inside the scroll child. (<version>-)
- ESC closes a window only when its frame name is in `UISpecialFrames`:
  `CloseSpecialWindows` (`UIParentPanelManager.lua`) hides every shown
  entry in that list before the game menu opens. Addons register the
  frame name on show; hidden entries are harmless since only shown
  frames are hidden.

## Not-found goal: the "never visible" lines (clock-origin fix)

 field data settled the platform question: the not-found lines arrive
PLAIN, not as secret values, so addon-side suppression is viable; the
secret-value chat-filter wall above is NOT what blocked . Root cause
(found ; present since the initial commit c19c867):
a clock-origin mismatch. `Transport.RememberWhisperAttempt` stamped whisper
attempts with `GetTime()` (seconds since boot) while
`NotFound.MatchRecentNotFound` correlated with `time()` (Unix epoch,
~1.8e9 larger), so the window test (`now - attempt.at <=
WhisperNotFoundWindow`) was always false: no MuberX not-found line was ever
hidden and the reactive `NOT_FOUND` back-off never ran. stamps
attempts (and the sweep) with `UtilMod.Now()`, the epoch clock every reader
uses; Transport keeps `GetTime()` only for its internal pacing. The test
harness models the two clock origins (`time() = GetTime() + a fixed
offset`) so a cross-clock regression fails loudly. `WhisperNotFoundWindow`
stays at the reasoned 60s.

Caution: the "60-120s server latency" reading was an
artifact of this mismatch, not a measurement - do not re-widen the window
on that theory; the drop in visible lines came from the B1
freshness gate and SILENT/NO_REPLY budgets, not from the window.

- User decision (): user-caused not-found lines stay visible; no
  candidate-table fallback suppression.
- Proactive back-off (N silent probes, then a 5/15/60 min schedule) was
  rejected by the user as insufficient: it delays but does not eliminate
  the visible lines.
- Current bounded behavior: a trusted silent peer gets at most one probe
  per silent episode, then goes offline with reason `SILENT` and a
  five-minute cooldown; inbound traffic or rediscovery restores it with
  a fresh budget. The first line of an episode may still be visible.
- Trade-off (60s window): a manual user whisper to a name MuberX probed
  within the window is hidden; the failure mode is a missing line, not
  wrong data.
- Full investigation, the branch-by-branch `/muberx debug` revisit
  playbook, and the rejected design:
  `git show 59fd533:docs/specs/13-not-found-reprobe-storm.md`.

## Removed features

- WHO Mage search removed in (): `/who` returned every
  online Mage, almost all without MuberX, and probing them burned the shared
  whisper budget (the storm); MuberXMesh `H`/`D` traffic and verified
  contacts already find MuberX Mages. Do not re-add without this history.
  (CHANGELOG <version>-)

## Whisper/not-found design prior art

- Wuber hides not-found lines with a claim-based CHAT_MSG_SYSTEM chat
  filter built from the client's own `ERR_CHAT_PLAYER_NOT_FOUND_S` format
  string (10 s window), plus a pre-send `RequestCanLocalWhisperTarget`
  check, freshness-gated targeting, and escalating back-off. MuberX's
   (Option B) adopted the freshness gate, back-off, and
  calibration; the pre-send check is deferred to . ( eval,
  wuber@55fb4fc)

## Transport: enqueue is not delivery

- Enqueueing a send into the outbox is not delivery: only a
  client-accepted send advances freshness and state, and a hard-failed
  send drops the record instead of claiming it was sent.

## Payment matching

- Payment confirmation matches a gold delta against the agreed total
  (portal plus quoted eats), not the portal price alone, within a
  0.5x to 1.5x band. The driver side uses the frozen `acceptedTotal`
  snapshot taken on accept, falling back to portal price plus quoted
  eats prices for records saved before the snapshot existed; the
  whispered amount stays the actual received delta.

## Goodbye freshness

- Goodbye whispers go only to verified contacts heard within `GoodbyeFresh`
  (1800 s, user decision ); the channel G broadcast is unchanged.
  Stale goodbyes (contacts up to `PeerTTL` = 14 days old) provoked not-found
  lines from peers who had long since logged out. (
  CHANGELOG <version>-)

## Driver/rider vocabulary

- Player-facing wording and identifiers use driver for the mages offering
  portals and rider for the users who request and use them; "Mage" stays
  for the class fact (the non-mage line, class gating), branding (window
  title, minimap tooltip), and the `Theme.Mage` name-accent colour.
  `sender` parameters stay: `sender` is the live event sender (the trust
  boundary), while `rider` is the persisted role field stored from it.
  New text and identifiers must follow the convention.

## Driver rating display

- The rating rides beacon field 10 and is stored on every listing, so the
  Find rows render each driver's star + one-decimal average for every user
  (UI-only, no extra packet); an unrated driver shows one dimmed grey star
  beside "(no rating)" - the five-star alternative was rejected .
  The driver's own rating stays in Statistics. (CHANGELOG
  <version>-, da6b432)

## Portal batching

- A portal cast lasts a minute and a whole group can pass through it,
  so the batch unit is the portal cast, not the rider: accepting a
  ride never makes the driver busy and there is no concurrent-ride
  cap or busy flag on the beacon. Accepted lines stay visible,
  grouped by destination, with price and booked Muber Eats
  snapshotted at acceptance.

## Close-out and seeding

- `Database.Initialize` expires every `New` incoming and `Pending`
  outgoing record on login by design, so pending requests seeded into
  the SavedVariables file are dead on arrival. Playtest request seeds
  are runtime-only `/run` lines (favorites and stats still go through
  `tools/seed.lua`). ( feedback; tools/seed.lua, playtest skill)
- Seed builds are local only: `Core/Seed.lua` auto-seeds on login via
  the `playtestSeed` flag and re-seeds with `/muberx seed`. The
  `tools/seed-build` switch file (untracked, never packaged) keeps it
  in local packages; both gates refuse it for non-prerelease versions,
  so published releases always strip seed code. ()
- `docs/archive/` was retired: closed proof and decision history are
  deleted on close (git history retains the text), durable facts move
  here, and `docs/DECISIONS.md` holds only the current cycle. No
  history files are written. ( decision, DECISIONS.md)
- Renaming a CurseForge project (same Project ID) and publishing a new
  root folder: the CurseForge client offers the update to existing
  installs and replaces the old addon folder rather than leaving both
  (confirmed on the 0.24.0-beta.1 update from 0.23.0-beta.7).
- The MuberX rebrand guards (`tests/identity_test.lua`, `tools/check.lua`
  check 19, `tests/check_fixtures/legacy/` and its self-test case) exist
  only to prove the network cut while old clients still matter. Remove
  them in one commit at the first minor bump above 0.24.0, any suffix
  included, folding the protocol-gate test into
  `tests/protocol_test.lua` first. Old and new builds cannot exchange
  traffic by construction: distinct addon prefix and hidden channel.
- Classic data rows backfill with a dark-neutral `RowFill` at 0.35 like
  every other theme. The rune layer is built and themed at 0.30 alpha
  in every theme (Classic in a neutral tint) but hidden; drawing it
  again is a one-line Show() in `UI/MainFrame.lua`. ()

## UI art and scrollbars

- A virtual XML template is an XML registry entry, never a Lua global:
  probing `_G.ListHeaderVisualTemplate` always reads nil. Prove a
  template by `pcall(CreateFrame, ...)` with its name, and use the
  mixin globals (`ListHeaderMixin`, `ListHeaderVisualMixin`,
  `CollapseButtonMixin`) directly. `ListHeaderVisualTemplate` sets
  both `NormalFont` and `HighlightFont` to `Game15Font_Shadow`, so a
  font swap must set both font objects or hover reverts the look.
  A collapse icon child of a plain Button must draw on `OVERLAY`,
  above the state textures, or it hides under the fill until pressed.

- MuberX's row pools are imperative with no data provider, so tab lists use
  `WowScrollBox` plus `MinimalScrollBar` (not the data-provider
  `WowScrollBoxList`); the bar is independent of box kind. The ScrollBox
  mixin methods (`FullUpdate`, `SetPanExtent`) are not in the API index;
  `tools/check.lua` allowlists them. (MUB-146)
- The rating star is the Auction House favorite pair on sheet 3046538:
  `auctionhouse-icon-favorite` (filled gold) and
  `auctionhouse-icon-favorite-off` (grey outline); lit/unlit is the atlas
  swap, never a vertex dim. (MUB-148)
- The profession UI offers no distinct window skin: `ProfessionsFrameBase`
  is a `PortraitFrameTemplate` (the same tiling rock `Bg` and
  `TopTileStreaks` as MuberX's `BasicFrameTemplate`), with a
  `NineSlicePanelTemplate` border in the shared `PortraitFrameTemplate`
  layout, a 62px portrait and a title container. Its only
  profession-specific art is content art (overview cards, progress
  bars, slot frames); no `FlatPanelBackgroundTemplate` use anywhere in
  the package. If the Classic frame skin is revisited, the borrowable
  piece is the `NineSlicePanelTemplate` child itself on MuberX's own
  frame (it stretches via `SetWidth`, as `ProfessionsMixin` does), not
  the profession template or its mixin.
- The profession background atlases are usable only as raw `SetAtlas`
  names, never via `Professions.GetProfessionBackgroundAtlas` (it needs
  a `professionInfo`; MuberX has none): `professions-recipe-background*`
  are native 675x548 painted scene art (generic plus 13 profession
  variants, the same art Blizzard stretches only ~1.17x onto its
  793x553 detail pane) and `professions-specializations-background*`
  are native 709x523 (used at atlas size). Both are roughly half
  MuberX's 1280x720 frame, so filling the window would upscale them
  ~2x over dense data rows. The quality pane's top/middle/bottom
  slices are a 263px-wide panel technique, not window art.
- The Classic skin composes `PortraitFrameTemplate` pieces on a plain
  frame instead of inheriting it: a tiling `Bg` texture (Rock or
  Marble) or a `FlatPanelBackgroundTemplate` child, a
  `NineSlicePanelTemplate` child with the shipped `PortraitFrameTemplate`
  layout applied via `NineSliceUtil.ApplyLayoutByName`, and a 62px
  portrait at `TOPLEFT -5, +7` on `PortraitFrameBaseTemplate`'s own
  anchors with masks inset by the template's (2, 0) / (-2, 4).
  `NineSlicePanelTemplate` carries a built-in `frameLevel="500"` and
  `useParentLevel="true"` is the shipped pattern for its child; MuberX
  pins levels relatively (tabs parent + 1, portrait parent + 2,
  border parent + 3) because child frames default to parent + 1 and
  a mouse-enabled parent wins hit tests over same-level children.
- Portrait masks (`TempPortraitAlphaMask`) need wrap modes, passed as
  `SetTexture` arguments: every shipped mask declares
  `hWrapMode`/`vWrapMode="CLAMPTOBLACKADDITIVE"`; omitting them
  repeats the mask outside its rect and shows edge artifacts. Tile
  flags for tiling backgrounds must be set after the points and
  before `SetTexture(path, true, true)`, or the client derives a 1px
  tile. `PANEL_BACKGROUND_COLOR`'s alpha is C-side and not readable
  from shipped Lua/XML; the Flat panel tint multiplies the theme
  window tint over its rgb and preserves the shipped alpha.
- The `UI-Frame-PortraitMetal-CornerTopLeft` atlas has a transparent
  circular hole, so the metal ring surrounds the portrait; the
  portrait only needs to sit below the border. (MUB-152)
