# MUB-34: food and drink refreshments

Filed 2026-12-21. Status: **in implementation**.

## Requirement

Mages can optionally offer food and/or drink with their portals, free or at a
price. Riders can optionally request food and/or drink with a portal request.
Use the highest-level conjured food and drink icons.

## Design (approved by the user on the filing turn)

- `MuberDB` gains `offerFood`, `offerDrink` (booleans) and `foodPrice`,
  `drinkPrice` (gold strings, "" = not offered).
- My Portals tab: two refreshment rows with a checkbox and a price edit box
  each (the existing numeric edit box, optional now).
- D beacon gains fields 9 (food) and 10 (drink): each "" or a price string
  ("0" = free). Old clients read only fields 3-8 and ignore the tail.
- R packet gains field 7: the refreshment flag, nil (none), "F" (food), "D"
  (drink) or "FD" (both). Old clients read fields 3-6 only.
- Find tab: a food/drink request row whose checkboxes enable only when the
  selected listing offers that refreshment; the request carries the flag.
- Provider side: on accepting, the beacon-advertised prices ride along in the
  accept flow already (the rider sees the price from the listing); the
  provider's stats count refreshments (MUB-33).
- Icons: food `INV_Misc_Food_73CinnamonRoll` (FileDataID 134029, Conjured
  Cinnamon Roll, item 22895, req 55 - the highest conjured food on Forever),
  drink `INV_Drink_15` (FileDataID 132802, teacup; the highest conjured water
  is Crystal Water 8079 req 55, but the teacup icon is the drink-family pick).
  Static texture paths, verified present on Forever by direct export.
- The rider's request flag is informational for the provider; no wire change
  to A/N.