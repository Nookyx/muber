# MUB-11: LibDBIcon minimap icon does not render on Forever

Status: open. Filed 2026-12-19 from the VERIFICATION.md section 10 icon
checks during the 0.12.0-beta.1 playtest. The MUB-7 spec anticipated this:
its open-questions section said to file a follow-up if the icon was missing.
Settled 2026-12-19; this is that follow-up.

## Requirement

Users with LibDBIcon-1.0 installed see a working Muber minimap icon instead
of the default question mark.

## Current behavior (grounded)

- `UI/MinimapButton.lua:129-146`: when LibStub resolves LibDBIcon-1.0,
  Muber registers with `icon = ConstantsMod.MinimapButtonIcon` (line 133).
  LibDBIcon applies that icon with `SetTexture`, which takes a texture path
  and not an atlas.
- `Core/Constants.lua:137`: `NS.MinimapButtonIcon =
  "Interface\\Icons\\inv_12_mage_portal"`. The comment above it (lines
  134-136) claims the file is "Verified present on Forever".
- `UI/MinimapButton.lua:167-170`: the own-button path (no LibDBIcon) uses
  `SetNormalAtlas` with the faction portal atlases (`Constants.MinimapIcons`)
  and renders. Only the LibDBIcon path is affected, so the default
  experience is fine.

## Evidence

- Forever file index: `interface/icons/inv_12_mage_portal.blp` exists
  (FileDataID 7294992), so the Constants comment is true about the index.
  The index is synced at build 1.60.1.71427; the maintainer's client build
  is unknown.
- It does not render in game, twice:
  - beta.7 playtest: the addon list showed the default question mark for
    the `IconTexture` path (that is why the TOC moved to `IconAtlas:`).
  - 2026-12-19 playtest (VERIFICATION.md section 10): the icon probe for
    this path showed nothing. In the same probe `INV_Misc_Map_01` and
    `INV_Misc_Gear_01` rendered and the `portalblue` atlas resolved.
- `KNOWLEDGE.md` records the settled fact: index presence does not imply
  in-game render.

## Root cause (unconfirmed)

Two hypotheses remain, neither grounded yet:

1. The file is registered in the CASC index but does not resolve on the
   client build the maintainer runs (a client-side data gap).
2. The path resolves but `SetTexture` fails for another client-side reason
   (format, path case, or how the installed LibDBIcon version applies it).

One probe on the maintainer's client separates them:

`/run print(GetFileIDFromPath("Interface\\Icons\\inv_12_mage_portal"))`

A number means the client resolves the file (hypothesis 2); `nil` means it
does not (hypothesis 1). Run it before implementing so the fix and the
comment reflect the real cause.

## Design options

| Option | Change | Rate |
| --- | --- | --- |
| A (recommended) | Repoint `NS.MinimapButtonIcon` at an in-game-verified icon: `Interface\Icons\spell_arcane_portalstormwind` (thematic; renders on portal buttons since beta.4) or `Interface\Icons\INV_Misc_Map_01` (freshly verified by the 2026-12-19 probe; matches the MUB-7 Find a Portal tab icon). Maintainer picks at implementation; both are cosmetic-only. Rewrite the Constants comment to state what is verified and how (in-game render, not index presence). | 9/10 |
| B | Run the probe first, then decide: if the file resolves on the client, keep the path and dig into why it does not render (possibly a client bug worth reporting upstream); if it does not resolve, option A applies anyway. Keeps the "correct" icon if hypothesis 2 is wrong, at the cost of one extra round trip. | 6/10 |
| C | Drop the LibDBIcon path entirely and always use the own-button atlas. Loses LibDBIcon grouping for users who want it; the library path is deliberate (beta.5 recipe, `UI/MinimapButton.lua:158-165`). | 3/10 |

Option A detail: the icon is cosmetic only (LibDBIcon users); no wire,
state, or protocol impact. Whichever icon is chosen, the comment at
`Core/Constants.lua:134-136` must be rewritten in the same change; that
comment is the source of the "Verified present" claim this ticket retires.

## Test plan

- `tests/ui_test.lua:349` asserts the icon registered with LibDBIcon equals
  `NS.Constants.MinimapButtonIcon`, so it passes with any constant value;
  no test change is needed unless the constant name moves.
- No unit test can prove rendering; the in-game check below is the gate.

## Gates

- `lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`.
- In game: with LibDBIcon-1.0 installed, the minimap button shows the icon
  (no question mark). Without it, the own-button atlas path is unchanged.
- `CHANGELOG.md` entry when the fix ships.