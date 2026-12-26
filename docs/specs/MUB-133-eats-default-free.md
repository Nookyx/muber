# MUB-133: My Portals default price 0 shows FREE; Muber Eats gets a default price and a free checkbox

Status: open, filed 2026-12-26 from beta.4 playtest feedback. Distinct
from MUB-128 (FREE suffix position and row alignment, confirmed on
beta.4): this adds the default-price behaviour to Muber Eats and makes
the portal default-price row and the free-portals check drive it.

## Requirement

- Portal default price 0: the golden "g" is replaced by a green FREE,
  same as the Muber Eats rows.
- Checking "Free portals (all prices 0)": the default-price field is set
  to 0 and sent (the broadcast carries it); the default row reads FREE.
  Unchecking restores the previous default price.
- Muber Eats section, below the Food/Water rows, same overall layout
  and behaviour as the portal default/free line: a Default price box
  (empty own-price boxes fall back to it) and a "Free Muber Eats"
  checkbox that sets the eats default to 0 and sends it.

## Current behaviour (grounded)

- `Services.PortalPrice` returns 0 in `MuberDB.free` mode, else the
  portal's own price or `MuberDB.defaultPrice`. Portal rows already
  swap "g" for FREE when the effective price reads free.
- `Services.SetFree(enabled)` only flips `MuberDB.free` and
  broadcasts; `defaultPrice` is untouched. The default-price row has
  only a "g" label (`UI/PortalsTab.lua` build) and is never resynced
  in `RefreshPortals`.
- Eats prices are strings (`foodPrice`, `waterPrice`); empty means
  "free when offered" (`Util.MuberEatsIsFree` treats empty/zero/
  unparseable as free). `SetMuberEats` normalizes an empty box to "0"
  on check; `Beacons.MuberEatsWirePrice` rides "" as "0". The FREE
  markers in `RefreshPortals` key on the stored string only.
- `Core/Constants.lua` `NS.Defaults`: `defaultPrice = 1`, `free =
  false`, `foodPrice/waterPrice = ""`, schema 19.

## Design

Additive saved-variable fields (schema 20, backfilled by
`CopyDefaults` on every Initialize; no wire shape change):

- `eatsDefaultPrice = 1` (number, clamped like `defaultPrice`),
  `eatsFree = false`.
- `freeStashDefaultPrice` and `eatsFreeStashDefaultPrice`: set only
  while the respective free switch is on; cleared when it turns off.
  This makes checking free non-destructive on reload.

Services:

- `Services.EatsPrice(kind)`: the effective eats price: the own price
  string when non-empty, else `eatsDefaultPrice`. `Beacons` wire
  prices, the FREE markers and the request rows all read through it.
- `Services.SetEatsDefaultPrice(text)`: `SetPrice(nil, ...)` pattern
  for `eatsDefaultPrice` (sanitized, clamped, broadcast when online).
- `Services.SetEatsFree(enabled)`: mirrors `SetFree` with the stash:
  on, stash the default and set it to 0; off, restore the stash
  (fallback 1) and clear it; broadcast either way.
- `Services.SetFree(enabled)`: same stash behaviour for
  `defaultPrice`, so the field itself reads 0 while free.

UI (`UI/PortalsTab.lua`):

- Portal default row gains a green FREE label in the "g" position;
  `RefreshPortals` resyncs the default-price box (typing guard) and
  swaps g/FREE when the default reads 0.
- New eats line at the -553 band, mirroring the portal line: coin at
  x=634, "Default price" label, 40px edit at x=746, g/FREE in the
  suffix position, "Free Muber Eats (all prices 0)" checkbox with
  label. Empty own-price boxes now mean "use the eats default"
  (tooltip updated); FREE markers key on the effective price.
- Request rows (MUB-132) read eats prices through `EatsPrice`.

Behaviour change to state plainly: an empty eats price box now means
the eats default (1g out of the box) instead of free; set the default
to 0, or type 0, for a free offer. Existing saves keep their stored
strings untouched.

## Test plan

- Failing first: `Services.SetFree(true)` sets `defaultPrice` to 0
  and broadcasts; `SetFree(false)` restores the previous default;
  reload-while-free (stash in DB) restores too. Default row FREE at
  0, g otherwise. `EatsPrice` falls back to the default; wire price
  follows. `SetEatsFree` mirrors. Eats line geometry: coin/edit/
  checkbox on the -553 line, g/FREE anchors midpoint to the edit.
- Both gates green; in-game proof on the next beta (My Portals tab,
  single client).

Beta.7 feedback round (2026-12-26): the eats Default Price label
overlapped its price box. The box moves 746 to 762 (label ends at
758) and the free check 848 to 864 (FREE label ends at 856);
proof pending on the next beta.
