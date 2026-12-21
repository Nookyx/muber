# MUB-33: stats tab

Filed 2026-12-21. Status: **in implementation**.

## Requirement

A Stats tab with two sections (providers, riders): portals requested/accepted
and gold earned, total and per city, plus whatever else the tracked data
supports (reviews, refreshments). Icon picked by the agent, alternatives
proposed (unattended decision in `docs/DECISIONS.md`).

## Design (approved by the user on the filing turn)

- New `MuberDB.stats` root table (schema 13 -> 14), shaped:

```lua
stats = {
    provider = {
        portals = 0,          -- accepted incoming bookings
        gold = 0,             -- confirmed earnings (MUB-32)
        perCity = { ["SW"] = { portals = 0, gold = 0 }, ... },
        reviewsReceived = 0,  -- count
        reviewPoints = 0,     -- sum of star ratings
        refreshments = 0,     -- bookings that carried food/drink (MUB-34)
    },
    rider = {
        requests = 0,         -- outgoing portal requests sent
        accepted = 0,         -- requests that reached Accepted
        gold = 0,             -- confirmed spend (negative PLAYER_MONEY, MUB-32)
        perCity = { ["SW"] = { requests = 0, accepted = 0, gold = 0 }, ... },
        refreshmentsRequested = 0,
    },
}
```

- The fourth tab "Stats" with a ledger icon (`INV_Misc_Book_02`, FileDataID
  133734); rows are plain text, no charts (the harness frames have no texture
  surface and text is the proven surface).
- Provider section rows: accepted portals (total + per city), gold earned
  (total + per city), reviews received with average stars, refreshments
  provided.
- Rider section rows: requests sent, accepted, gold spent (total + per city),
  refreshments requested.
- The provider gold counters are fed by MUB-32's confirmed-payment path; the
  rider gold counter likewise by its spend path. Request/accepted counters are
  fed at the booking-flow points that already exist (RequestPortal,
  ReplyToRequest acceptance, incoming Accepted transition).
- No reset button in this iteration (revisit candidate).
- Old clients: the DB shape only; wire untouched.