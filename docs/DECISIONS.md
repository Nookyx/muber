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