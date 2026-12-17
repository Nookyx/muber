# Item 10: AddOns menu icon

Status: decided. The user chose the game-shipped `inv_12_mage_portal` icon.

## Requirement

The AddOns menu shows Muber with the default question-mark icon. Give Muber
a proper icon in the AddOns menu.

## Mechanism (grounded, Forever flavor)

- Forever's AddOns list reads `C_AddOns.GetAddOnMetadata(addon, "IconTexture")`
  (`Interface/AddOns/Blizzard_AddOnList/AddonList.lua:390` in the forever
  UI source) and falls back to a question mark when the metadata is absent.
- `## IconTexture:` in the `.toc` is accepted by the TOC validator for the
  forever flavor (verified). The value is a texture path or atlas markup;
  the menu renders it at roughly 20x20 (verify exact size when
  implementing; the validator accepted
  `Interface\AddOns\Muber\Assets\Muber.tga` as a test value).
- The minimap button already uses the `mageportalalliance` /
  `mageportalhorde` atlas elements (real Forever art from
  `interface/minimap/objecticonsatlas.blp`, verified via atlas search), but
  atlases are not a single texture path, so they do not fit `IconTexture`
  directly unless the client accepts atlas markup here (unverified; do not
  assume).

## Art candidates (grounded)

- `interface/icons/inv_12_mage_portal.blp` (FileDataID 7294992, verified
  present in the forever flavor): a neutral, generic mage-portal icon. Best
  single-file candidate for a TOC icon.
- A custom `Assets/Muber.tga` shipped in the repo: full control over the
  look, but requires creating art; the user may or may not want to make one.
- The city portal icons (`spell_arcane_portaldarnassus` etc.) are
  faction-specific and already used for the portal buttons; not suitable as
  the addon's identity.

## Design (recommended)

1. Use `## IconTexture: Interface\Icons\inv_12_mage_portal` in `Muber.toc`
   (game-shipped art, no new files, matches the portal theme).
2. If the user prefers a custom icon, ship `Assets/Muber.tga` (20x20 or
   larger, alpha) and point `IconTexture` at it; the TOC entry is the same
   shape.
3. Verify in-game after the change: the AddOns menu shows the icon instead
   of the question mark. This cannot be verified offline; it is a manual
   playtest check.

## Decision (user, this session)

Use `## IconTexture: Interface\Icons\inv_12_mage_portal` in `Muber.toc`
(game-shipped art, no new files, matches the portal theme). No custom TGA.

## Test plan

- `tools/check.lua`: if a new `Assets/` path is added, it must be listed in
  the TOC and in `.pkgmeta` runtime content (the pkgmeta coverage gate
  fails otherwise).
- `wow_wow_toc_validate` on the final `.toc` (offline validator).
- Manual: in-game AddOns menu screenshot during the next playtest.

## Out of scope

- Item 11 (category): separate TOC directive, separate spec.
- Minimap button art: unchanged.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` must both pass.