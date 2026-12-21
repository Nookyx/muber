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
