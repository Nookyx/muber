# MUB-36: driver note for riders

Filed . Status: **implemented, awaiting in-game confirmation**.

## Requirement

Drivers can set a note that riders see when browsing listings. The text
field is size-limited.

## Design revision (user-directed)

The original filing asked for a default note plus optional per-city notes.
The user then asked to drop the per-city notes and keep ONE global note:
"If it helps with keeping the 250 character limit for messages, make the
note not per city, but only a single (global) note."

The byte math confirms the pivot was the right call:

- D beacon fields after MUB-34: 8 base fields plus the refreshment tail.
  A 64-char note on top of that tail keeps the worst case around 198
  bytes, inside the 250-byte packet cap.
- Per-city notes packed as `CODE=text,...` would reach roughly 269 bytes
  worst case: the whole listing would be rejected by the cap, and the
  64-char per-field CleanField limit would fit about one city anyway.

## Design (revised)

- `MuberXDB.note` only (default `""`, max 64 chars), sanitized in
  `Database.Initialize` like the MUB-34 refreshment keys. Schema bump
  15 -> 16 (new root key). No `cityNotes`.
- Offer Rides tab gains a notes section with ONE global-note edit box,
  capped at 64 characters (`SetMaxLetters`), committed on Enter/focus
  loss like the price boxes. The edit box uses a new non-gold helper
  (`CreateTextEditBox`): `CreateNumericEditBox` is gold-specific
  (`SetMaxLetters(7)` + `SanitizeGoldText`).
- The same change fixes the pre-existing MUB-34 layout collision: the
  refreshment rows (-238..-296) overlapped the Requests section
  (separator -234, title -240, rows from -262). The Requests section
  moves down to make room.
- Wire: the D beacon grows additively; field 11 is the note. Field 11
  rides only when a note is set; fields 9/10 (food/drink) then ride as
  "" placeholders even with no refreshment offers standing, keeping
  fields 9-11 contiguous (the MUB-34 tail shape rule). With nothing
  configured the beacon stays exactly 8 fields. Notes never ride inside
  the summary field (8): that field stays the bare `CODE:price` list.
- The note is visible to riders in the Request a Ride tab: a note line sits
  directly under the driver list and shows the selected driver's note.
  Selecting a different driver updates it; no note means the line hides.
  The list viewport shrinks (280 -> 262) to make room; the list still
  scrolls.
- Older beta clients read fields 3-8 only and ignore the tail; breaking
  them is accepted per the user's instruction (hard rule 13's
  one-cycle compatibility does not bind the current betas).

## Implementation plan (working notes)

Verified facts and exact edit targets, recorded so the work can proceed
without re-reading the codebase. Sub-tasks run in order; each ends with
the named gate check.

### Sub-task 1: failing tests first

Pin updates (mechanical):

- `tests/database_test.lua:9` and `:77`: `T.eq(db.schemaVersion, 15)` ->
  16. (Seeds at `:74` use schemaVersion 3; leave.)
- `tests/module_test.lua:31`: `T.eq(db.schemaVersion, 15)` -> 16.
- `tests/ui_test.lua:1652`: "schema stamped to 15" -> 16, value 15 -> 16.
  (Seeds at `:1649` schemaVersion 11 and `:1668` schemaVersion 13 are
  migration scenarios; leave.)
- `tests/ui_test.lua:666`: the geometry pin test "mage list scales past
  the old seven-row cap" (starts `:655`) mirrors `ROW_PITCH, VIEWPORT =
  30, 280`; VIEWPORT 280 -> 262.

New network tests (append after the MUB-34 beacon test, `network_test.lua`
ends `:383` for that test; template = "MUB-34: the beacon carries
refreshment offers..."):

- Note round-trip: `SetOnline(true)` -> `Beacons.BuildBeacon()` has 8
  fields; `Services.SetNote("Back alley teleports")` -> `beacon[9] ==
  ""`, `beacon[10] == ""`, `beacon[11] == note`; after `T.settle`, the
  customer's `State.listings.testa.note` equals the note.
- Note + offers together: with `SetRefreshment("drink", true)` and
  `SetRefreshmentPrice("drink", "2")`, beacon 9/10 carry real values and
  11 carries the note; `listing.food == nil`, `listing.drink == "2"`,
  `listing.note` set.
- Clearing: `SetNote("")` + unchecking offers -> `#beacon == 8` again and
  `listing.note == nil`.
- Sanitization at the service boundary: `SetNote(" a\tb\u{001}c ")`
  stores collapsed text ("a b c"); a >64-char input stores exactly 64.
- Byte budget: with a 64-char note set, `NS.Protocol.Pack(beacon)`
  returns non-nil (fields ride within the 250-byte cap; `Pack` caps
  field 3+ at 64 anyway, `Core/Protocol.lua:23-34`, joins with "~").

New UI tests (append at the end of `tests/ui_test.lua`, after the MUB-35
section; helpers: `openWindow` builds the UI for a client,
`injectListings` at `:25-37` copies listing fields wholesale so a `note`
field injects directly; commit precedent at `:880-899`:
`edit:SetText("7")` then `RunScript("OnEditFocusLost")`; harness
`ClearFocus` is a no-op, `SetMaxLetters`/`SetAutoFocus` supported at
`harness.lua:175-176`):

- Offer Rides: `ui.noteEdit` initial text equals `MuberXDB.note`;
  commit-on-focus-loss with changed text calls `Services.SetNote` (DB
  updates, `noteEdit.lastText` resyncs); unchanged text does not commit;
  the edit box declares `maxLetters == ConstantsMod.NoteMaxChars` (the
  harness stores it as `edit.maxLetters`).
- Request a Ride tab: inject two listings, one with `note = "..."`, one without;
  select the noted driver (`ui.selectedDriver = ...; ui:Refresh()`) ->
  `ui.noteText` shown with text "Note: ..."; select the driver without a
  note -> hidden; no selection -> hidden.

Run: `lua5.1 tests/run.lua` -> the new tests and pins FAIL (red first).

### Sub-task 2: core (Constants, Util, Database, Beacons, Services)

- `Core/Constants.lua`:
  - Add `NS.NoteMaxChars = 64` next to `NS.MaxVisibleRequests` (`:21`).
  - `NS.Defaults`: `schemaVersion = 15` (`:180`) -> 16; add `note = ""`
    with a MUB-36 comment after the MUB-34 block (`:191-194`).
  - CHECK the mirror section at the tail (~`:251-253`:
    `Constants.Version = NS.Version` etc.): if constants are mirrored
    explicitly onto the module table, add `Constants.NoteMaxChars` there
    too (consumers read `ConstantsMod.NoteMaxChars`).
- `Core/Util.lua`: add `Util.SanitizeNote(value)` after
  `SanitizeGoldText` (`:283-295`): `Util.Plain` guard, non-string ->
  `""`, `gsub("[%c]", " ")`, collapse `%s+`, trim both ends, cap at
  `NS.NoteMaxChars` (read via the same pattern the file already uses for
  constants; if Util has no Constants reference, reference
  `NS.NoteMaxChars` directly - Constants loads first per the TOC).
- `Core/Database.lua`: after the MUB-34 pass (`:91-94`), add
  `MuberXDB.note = UtilMod.SanitizeNote(MuberXDB.note)` with a MUB-36
  comment (runs on every Initialize, old saves included).
- `Core/Net/Beacons.lua` `BuildBeacon` (`:51-70`): replace the tail with
  - read `note = MuberXDB and MuberXDB.note`; `nil` it when not a string
    or `""`;
  - `if offerFood or offerDrink then fields[9]/[10] as today
    elseif note then fields[9] = ""; fields[10] = "" end` (placeholders
    keep 9-11 contiguous);
  - `if note then fields[11] = note end`.
  `SendBeacon`'s signature `table.concat(fields, "|")` (`:102`) needs no
  change: no nil hole precedes a set slot in any of the three shapes.
- `Services/PortalServices.lua`:
  - `ReceiveBeacon` (`:328-353`): read `local note = fields[11]`; add to
    the replaced listing table `note = (type(note) == "string" and
    note ~= "") and note or nil,` (mirrors the food/drink lines).
  - New `Services.SetNote(text)` after `SetRefreshmentPrice` (`:557`),
    SetRefreshmentPrice template: `MuberXDB.note =
    UtilMod.SanitizeNote(text)`; `if MuberXDB.online then
    Services.BroadcastListing(true) end`; print "Driver note saved." or
    "Driver note cleared."; `NS.Mod("UI.MainFrame"):Refresh()`; return
    true.

Run: `lua5.1 tests/run.lua "network"` + `"database"` + `"module"` ->
green.

### Sub-task 3: UI (MainFrame)

- `UI/MainFrame.lua:39`: `local LIST_VIEWPORT = 280` -> 262 (driverScroll
  now spans -84..-346).
- New `CreateTextEditBox(parent, width, initialValue, tooltip, onCommit)`
  after `CreateNumericEditBox` (`:133-160`): InputBoxTemplate, height 24,
  `SetAutoFocus(false)`, `SetMaxLetters(ConstantsMod.NoteMaxChars)`,
  `SetText`/`lastText` = initial; NO OnTextChanged filter (plain text);
  OnEscapePressed restores `lastText` + ClearFocus; OnEnterPressed
  ClearFocus; OnEditFocusLost commits only when `text ~= self.lastText`;
  all scripts SafeClick-wrapped; SetControlTooltip.
- Request a Ride tab:
  - `emptyState` (`:991-995`) y -224 -> -215 (re-center on the 262px
    list: (84+346)/2 = 215). CHECK no test pins -224 (grep ui_test for
    "emptyState|-224").
  - New `self.noteText = CreateLabel(find, "", 12, -352, LIST_WIDTH,
    "GameFontHighlightSmall")`, built hidden; sits between the list
    (-346) and selectedInfo (-370).
  - `RefreshRequestRide` selection block (`:448-456`): in the `selected` branch
    show `self.noteText` with "Note: " .. selected.note when
    `selected.note` is truthy, else hide; in the else branch hide.
- Offer Rides tab (build `:1113-1346`):
  - Note row after the drink row (drink ends -316): label "Driver note"
    at (12, -324, w72, GameFontNormalSmall); `self.noteEdit =
    CreateTextEditBox(portals, 320, MuberXDB.note, tooltip, commit)`
    anchored (96, -322), commit = `if ServicesMod.SetNote(text) then
    self.lastText = text end`. Row ends -346.
  - Requests section moves down (fixes the pre-existing MUB-34
    collision): separator (`:1326`) -234 -> -354; requestsTitle (`:1329`)
    -240 -> -360; request rows (`:1331`) `-262 - ((index - 1) *
    REQUEST_ROW_PITCH)` -> `-382 - ...`. Rows land -382/-410/-438/-466/
    -494, last ends -516, inside the -524 content bottom.
  - `RefreshOfferRides`: resync `noteEdit` with the typing-guard pattern
    (`if edit.lastText == nil or edit:GetText() == edit.lastText then
    edit:SetText(MuberXDB.note) end`) wherever the price edits resync.
    CHECK the exact resync block (MainFrame ~`:566-744`, not yet read).
- CHECK no existing field named `noteText`/`noteEdit`/`noteLabel`
  collides (grep MainFrame for "note").

Run: `lua5.1 tests/run.lua "ui"` -> green.

### Sub-task 4: gates, decisions, commit

- `lua5.1 tools/check.lua` + `lua5.1 tests/run.lua` both green.
- `docs/DECISIONS.md` entries (agent's-choice items only; the global-note
  pivot itself is user-directed):
  1. Requests section moved to separator -354 / title -360 / rows -382
     pitch 28 (ends -516): fixes the MUB-34 collision and fits the note
     row; alternatives (shrink request pitch, move note above
     refreshments) rejected.
  2. Request a Ride tab viewport 280 -> 262 with the note line at -352 and
     emptyState re-centered to -215; alternative (note below selectedInfo)
     rejected - no vertical room without moving the request panel.
  3. `CreateTextEditBox` as a separate helper instead of generalizing
     `CreateNumericEditBox`: the gold filter and the 7-letter cap are
     load-bearing for prices; one shared helper with a mode flag would
     complicate both callers.
  4. `Util.SanitizeNote` as the single cap/collapse writer, called by
     both `Services.SetNote` and `Database.Initialize` (same split as
     SanitizeGoldText: filter at commit, sanitize at load).
- Commit MUB-36 as one logical change: code + tests + this spec +
  `docs/specs/ISSUES.md` row update (both spec files carry uncommitted
  edits from the design pivot; verify the ISSUES.md row before commit).

### Sub-task 5: release 0.14.0-

- `docs/VERIFICATION.md`: add the section (note round-trip A->B, note
  line in Find, 64-char cap, collision fix visual check).
- Bump `NS.Version` (`Core/Constants.lua:10`), `Muber.toc` version,
  `CHANGELOG.md` new section (release commit is the only CHANGELOG touch).
- `lua5.1 tools/package.lua` smoke; push main (7 unpushed feature commits
  + MUB-36 + release); tag `v0.14.0-`; verify workflow + prerelease
  via gh (muber-release skill).

### Sub-task 6: playtest writeup + handoff

- Writeup: MUB-32..36 in-game checks + outstanding MUB-13/30/31
  confirmations; compact decision handoff; stats-tab icon options.

### Verified code facts (do not re-read)

- D beacon: fields 1 "D", 2 ProtocolVersion, 3 FactionCode, 4 NS.Version,
  5 ChannelFlag, 6 RealmName, 7 ZoneName, 8 summary (`CODE:price` list);
  9/10 ride together once either offer stands (MUB-34). Note = field 11.
- `Protocol.Pack` (`Core/Protocol.lua:23-34`): fields joined with "~",
  field 1 cleaned to 1 char, field 2 to 4, fields 3+ capped at 64 by
  CleanField (control chars and `~|` become spaces, whitespace
  collapses); >250 bytes -> nil. `Unpack` (`:36-44`) requires kind `^[A-Z]$`
  and numeric version.
- Beacon signature coalescing: `table.concat(fields, "|")` in
  `SendBeacon` (`Beacons.lua:102`); a changed signature forces an
  immediate (5s-coalesced) rebroadcast, so a note edit propagates at once.
- `ReceiveBeacon` replaces `NS.State.listings[canonicalKey]` wholesale
  (`PortalServices.lua:342-350`), so cleared notes/offers disappear on
  the next beacon without extra code.
- Mutator template (`SetRefreshmentPrice`, `:544-557`): sanitize ->
  `if MuberXDB.online then Services.BroadcastListing(true) end` ->
  Refresh -> return true.
- Database sanitize passes run on every Initialize and stamp
  `schemaVersion` at `:119`; the MUB-34 pass (`:91-94`) is the template.
- `CreateNumericEditBox` (`MainFrame:133-160`): SetMaxLetters(7),
  OnTextChanged gold filter with userInput guard, Escape restore, Enter
  ClearFocus, commit on focus loss only when `text ~= lastText`.
- Offer Rides y-map: state -6, online button -26, portal rows
  -54-(i-1)*34, freeCheck -160, default price label -186 / edit -206 /
  button -207, refreshments label -238, food row -260..-286, drink row
  -290..-316; COLLIDING requests: separator -234, title -240, rows
  -262-(i-1)*28 (holder 808x22, label w620, accept 640, decline 718).
- Find y-map: status -8/-10, filter/Scan -36, headers -66, driverScroll
  (12,-84) 808xVIEWPORT, emptyState (12,-224) w808 centered,
  selectedInfo (12,-370) w430, destButtons -392 / prices -428,
  requestButton (170,-395) 140x26, food row -450..-474, drink row same,
  outgoingInfo -482, rateLabel -508, stars -505 (end -524/-525 = content
  bottom). Content bottom = -524 (600 - 64 - 12).
- Commit-on-change pattern: `if ServicesMod.SetX(...) then edit.lastText
  = text end` (defaultPriceButton `:1265-1269`).
- Harness: `frameMeta:SetMaxLetters` stores `self.maxLetters`
  (`harness.lua:175`); `ClearFocus` no-op (`:203`); EditBox SetText/
  GetText work; tests drive scripts via `frame:RunScript("OnEditFocusLost")`.