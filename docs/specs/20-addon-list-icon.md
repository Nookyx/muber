# 20 - Addon list shows no icon for Muber

Status: decided.

## Playtest report (beta.7 batch)

The addon list (Esc → Interface → AddOns, and the character AddOns panel)
shows Muber without an icon: the default question mark instead of a
mage-portal icon.

## Mechanism grounded in the code

- `Muber.toc:4` declares `## IconTexture: Interface\Icons\inv_12_mage_portal`
  (the item 10 decision from the beta.4 batch).
- Forever's addon list reads both `## IconTexture:` and `## IconAtlas:`
  directives, with IconTexture taking precedence when both are present
  (Forever `AddonList.lua:390-400`).
- The declared texture path resolves in the community listfile (FileDataID
  7294992), but there is no local Forever install to verify the texture is
  present in Forever's cache, and the playtest result (question mark) says
  it is not resolving on the client. A wrong texture path fails silently:
  the list falls back to the default icon.

## Facts gathered from Forever's data

- Forever's atlas index contains `portalblue`, `portalred`, `portalpurple`
  (32x32, sheet FileDataID 1121272). They have zero references in Forever's
  shipped UI source, but they exist in the client's atlas data, so an
  `## IconAtlas:` reference is guaranteed to resolve.
- No faction-neutral mage-portal atlas exists in Forever's index; the
  faction portal atlases are the closest mage-portal art.
- `portalblue` is the neutral blue portal art and the only sane single
  choice for a static addon-list icon (the minimap button keeps its
  faction-specific atlas via `NS.MinimapIcons`; that path is untouched).

## Design (decided)

Replace the TOC directive:

```
## IconTexture: Interface\Icons\inv_12_mage_portal
```

with:

```
## IconAtlas: portalblue
```

Rationale:

- The atlas is verified present in Forever's atlas index; the texture path
  is not verified present on Forever and demonstrably does not render.
- IconAtlas is a first-class directive Forever's addon list reads; no
  precedence concerns since IconTexture is removed.
- This supersedes item 10's texture choice (the icon was the part that
  failed); item 11's `## Category: Mage Services` decision is unaffected.

## Residual risk (noted, not in scope)

`Constants.MinimapButtonIcon` (`Core/Constants.lua:81`) still hands the
same unverified texture path to LibDBIcon-1.0 when that library is
installed (LibDBIcon applies icons with `SetTexture`, which takes a path,
not an atlas, so an atlas cannot substitute there). No playtest has
reported a blank LibDBIcon button; if one appears, the in-game check is
`/run print(GetTextureInfo("Interface\\Icons\\inv_12_mage_portal"))` and
the fix would be a verified texture path or dropping the LibDBIcon icon.

## Test plan

No offline test surface exists: TOC directives are read by the client's
addon list, not by any Muber Lua, and the harness does not parse the TOC.
Verification is in-game (the addon list shows the portal icon after
`/reload` or relog) plus the two standard gates, which cover TOC
well-formedness and version sync.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` must both pass.