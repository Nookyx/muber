# MUB-12: Remember the last set price per portal

Status: **withdrawn** (2026-12-22, by the user's decision during the beta.4
playtest round). The feature was implemented per the option A design below
and never confirmed in game; the user then withdrew it and had the whole
last-price memory removed: the price box prefills the effective price
(custom-or-default) on its own, typing saves it, and clearing the box
restores the default - no second memory, no "last: Xg" affordance, and the
per-portal Reset button went with it (folded into MUB-40's scope). Removed
with the MUB-40/41/42 batch: the `Services.SetPrice` lastPrices write, the
`Services.LastPrice` accessor, the `MuberDB.lastPrices` default and sanitize
pass, and the UI's lastLabel/lastLabelButton widgets; the MUB-12 tests went
with the feature. The tracker row is gone (the tracker holds live issues
only); this spec and git history carry the record. The MUB-15 crash fix for
the "last: Xg" click became moot when the widget went. No wire impact; no
migration (the maintainer wipes SavedVariables, and an old save's stale
`lastPrices` key is simply ignored). The analysis below is kept as filed.

## Requirement

When a mage sets a portal's own price, remember that price for that portal so
it can be restored with one click after a reset or a new session, without
changing the default-price behavior or the wire format.

## Current behavior (grounded)

- `Services/PortalServices.lua:324-341` (`Services.SetPrice`): validates
  0..1,000,000, floors, then writes `MuberDB.prices[portalCode]` on the portal
  path (line 332) or `MuberDB.defaultPrice` on the default path (line 335).
  Nothing is remembered anywhere: once `prices[code]` is cleared, the last
  typed value is gone for good.
- `Services/PortalServices.lua:345-353` (`Services.ResetPrice`): clears
  `MuberDB.prices[portalCode]` and is the only reset path (the UI never writes
  `MuberDB.prices` itself; see the comment at lines 343-344).
- `Services/PortalServices.lua:59-64` (`Services.PortalPrice`): effective
  price = own price if set, else `defaultPrice`, clamped.
- `UI/MainFrame.lua:525-536` (`RefreshPortals`): the default state shows the
  grey effective price plus the grey "default" label; the own-price state
  shows the white price and the Reset button. The "default" label (line 836)
  and the Reset button (lines 837-839) share the slot at x=336, and exactly
  one is visible at a time.
- `UI/MainFrame.lua:520-524`: the resync guard only rewrites the price box
  when the box still holds the last synced text, so a network refresh never
  eats an in-progress edit.
- `Core/Database.lua:21-22` (`Initialize`): `CopyDefaults` plus
  `EnsureTable(MuberDB, "prices")`. There is no `lastPrices` table.
  `Core/Constants.lua` `NS.Defaults` (schemaVersion 12) carries
  `prices = {}` only. `schemaVersion` is informational (stamped at
  `Database.lua:52`, never read for migration) and three tests pin it at 12.
- The Find tab's "Your offer (gold)" box (`UI/MainFrame.lua:748`) is a
  separate, ephemeral input: it is a tip for one request, not a portal price,
  and it is the only gold input truly forgotten today.

## Design (decided)

Additive: a new per-portal memory table, recorded by the existing price path,
restored through the existing price path.

1. `Core/Constants.lua`: add `lastPrices = {}` to `NS.Defaults`, next to
   `prices`. No `schemaVersion` bump: the version is informational and the
   `EnsureTable` in `Initialize` is idempotent for old saves (the same pattern
   the `minimap` table uses).
2. `Core/Database.lua` (`Initialize`): `EnsureTable(MuberDB, "lastPrices")`,
   then drop entries that are not whole-gold numbers for a known portal code
   (the sanitizing spirit of the `minimapPos` clamp at lines 38-40).
3. `Services/PortalServices.lua`:
   - `SetPrice`: on the portal path, after `MuberDB.prices[portalCode] =
     price`, also write `MuberDB.lastPrices[portalCode] = price`. The default
     path does not record: the default price is global and already persisted,
     and storing it per portal would duplicate it and mislabel it as "your
     last price".
   - `ResetPrice`: unchanged. It clears `prices[code]` only; the memory
     survives by design (add a comment saying so).
   - New `Services.LastPrice(portalCode)`: returns the remembered price
     clamped through `UtilMod.ClampWholeGold`, or `nil` when never set. This
     is the read accessor the tests and the UI go through.
4. `UI/MainFrame.lua`:
   - Row build (next to `defaultLabel` at line 836): a new `lastLabel`
     FontString at x=392, right of the "default" label, inside the row's 700px
     width (`LIST_WIDTH`). The Reset button's slot (x=336, width 52) is hidden
     in the grey state, so nothing collides.
   - Click: `ServicesMod.SetPrice(portal.code, ServicesMod.LastPrice(portal.code))`
     inside `SafeClick`, so the whole existing path runs (validation, print,
     broadcast when online, refresh) and the row flips to the own-price state
     through the existing refresh logic.
   - `RefreshPortals`: in the paid branch, when the state is default
     (`MuberDB.prices[portal.code] == nil`) and `LastPrice` is non-nil, show
     `lastLabel` with "last: Xg"; otherwise hide it. The unlearned and free
     branches hide it like `defaultLabel`.
   - Mouse: a FontString needs `EnableMouse(true)` to receive clicks, and
     EnableMouse is lockdown-sensitive (AGENTS.md rule 6), so apply it only
     when `UtilMod.CanMutateUI()` (the pattern at lines 544-548); the next
     refresh re-applies it. The OnClick handler itself needs no gate, matching
     the existing reset/check handlers.
   - Color: cyan (`|cff00ccff`) so the affordance reads as interactive, with a
     tooltip ("Set <city> back to your last price (Xg).") via
     `SetControlTooltip`.
   - The grey box keeps showing the default price and the resync guard
     (lines 520-524) stays untouched: the memory is an extra affordance, not a
     change to what the grey box means.

## Alternatives considered

| Option | Change | Rate |
| --- | --- | --- |
| A (decided) | Per-portal `lastPrices` memory plus a clickable "last: Xg" in the grey state. | 9/10 |
| B | Remember the last tip in the Find tab's "Your offer (gold)" box instead. | 4/10 |
| C | Account-wide SavedVariables (not per-character) so the memory crosses characters. | 2/10 |
| D | Propagate the remembered price into the grey box itself (grey box shows the last price instead of the default). | 3/10 |

- B: the offer box is the only gold input truly forgotten today, but it is
  labeled an offer (a tip for one mage's listing), not a price; remembering it
  as "your last price" conflates the two concepts, and the box has no
  reset/default semantics to anchor a "last" affordance. It also does nothing
  for the reported pain (a portal price lost on reset).
- C: `MuberDB` is deliberately `SavedVariablesPerCharacter` (AGENTS.md module
  rules); an account-wide table would split the schema and contradict the
  per-character design.
- D: changes the meaning of the grey box (it documents "this number is the
  default"), breaks the resync guard's assumption and the existing
  default-state test, and silently presents a price the player did not set for
  this portal.

## Test plan

All through module boundaries (`NS.Services`, `NS.Database`, the UI row
records), following the existing patterns in `tests/ui_test.lua` (the price
tests at lines 676-735 and 869-890, the minimap tests at 910-959).

- Service level (new tests, failing before the implementation):
  - `SetPrice("SW", 7)` records `MuberDB.lastPrices.SW == 7`.
  - `ResetPrice("SW")` clears `prices.SW` and preserves `lastPrices.SW`.
  - `LastPrice("SW")` returns 7 after set and reset; `nil` for a never-set
    portal.
  - `SetPrice(nil, 5)` (the default path) records no `lastPrices` entry.
  - `LastPrice("XX")` (unknown code) returns nil.
- Database level: an old save without `lastPrices` migrates to an empty table;
  a corrupt `lastPrices` entry (non-number, out of range, unknown code) is
  dropped by `Initialize`.
- UI level:
  - Grey state with a memory: `lastLabel` shown with "last: 7g".
  - `RunScript("OnClick")` on `lastLabel`: `prices.SW == 7` and the row flips
    to the own-price state (resetButton shown, defaultLabel and lastLabel
    hidden).
  - After `ResetPrice`: grey state again with `lastLabel` shown (the memory
    survived the reset).
  - No memory: `lastLabel` hidden in the grey state; hidden in the free and
    unlearned states.

## Gates

- `lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`.
- In game: docs/VERIFICATION.md section 3 (offer/price lifecycle) and section 8
  (persistence): set a price, reset it, confirm "last: Xg" appears and
  re-applies; `/reload` and confirm the memory survives; the grey box still
  shows the default price.
- `CHANGELOG.md` entry when the change ships (no version bump: the TOC and
  `NS.Version` stay 0.13.0-beta.1; `check.lua` only enforces TOC-vs-Constants
  sync).