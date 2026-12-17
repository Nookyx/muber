# Item 11: AddOns menu category

Status: decided. The user chose the category `Mage Services`.

## Requirement

Muber should appear under a suitable category in the Forever AddOns menu
tree, not in the unnamed/default group.

## Mechanism (grounded, Forever flavor)

- `Interface/AddOns/Blizzard_AddOnList/AddonList.lua:456` (forever UI
  source): `local category = C_AddOns.GetAddOnMetadata(i, "Category")`,
  used for tree-view organization and filter matching. The value is a
  free-form string.
- `## Category:` is a real TOC directive in Forever: the validator accepts
  it, and Blizzard's own `Blizzard_AccountSaveUI.toc` uses
  `## Category: Character Utils` (verified).
- Grouping note from the same source (line 450-453): `## Group:` is for
  child addons under a parent; not needed for Muber.

## Design (recommended)

Add to `Muber.toc`:

```
## Category: Mage Services
```

Rate against goals: 9/10 (one line, uses the client's own mechanism,
descriptive). The category string is free-form; alternatives the user might
prefer: `Teleport Services`, `Portals`, `Utilities`. Recommend `Mage
Services` (matches the addon's identity; "Mage Services" also reads as the
service Muber provides, not just the class).

## Decision (user, this session)

Add `## Category: Mage Services` to `Muber.toc`.

## Test plan

- `wow_wow_toc_validate` on the final `.toc` (offline validator accepts
  `## Category:`; verified).
- `tools/check.lua` TOC-vs-modules gate is unaffected (no new file).
- Manual: in-game AddOns menu shows Muber under the category during the
  next playtest.

## Out of scope

- Item 10 (icon): separate directive, separate spec.
- Runtime behavior: none; this is metadata only.

## Gates

`lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` must both pass.