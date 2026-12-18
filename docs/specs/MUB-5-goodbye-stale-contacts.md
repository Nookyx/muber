# MUB-5: goodbye whispers go to stale contacts

Status: open, ready for implementation. Filed 2026-12-18 during the MUB-1
root-cause work; analysis 2026-12-18 against commit `89da3ed`. Re-read each
file before editing.

## Requirement

Leaving the Muber network whispers a goodbye only to contacts that were
heard from recently, so it does not whisper players who logged off long ago.

## Current behavior

- Trigger: only `/muber disconnect` -> `Services.Disconnect`
  (`Services/PortalServices.lua:296-304`) -> `Presence.SetEnabled(false)`
  -> `Presence.SendGoodbye` (`Core/Net/Presence.lua:70-84`). Logging out
  sends no goodbye.
- `SendGoodbye` sends `G` on MuberNet when joined, then whispers `G` to the
  first `GOODBYE_MAX_PEERS` (24) entries of `Discovery.ListPeers(false)`.
- `ListPeers(false)` returns `Discovery.Contacts()`: the saved
  `MuberDB.network.peers` table, filtered only by `PeerTTL` (14 days) and
  sorted newest `seenAt` first.
- A contact's `seenAt` is set by `Discovery.RememberPeer`, which runs on
  every valid inbound addon WHISPER (`Inbox` -> `Discovery.OnWhisperContact`).
  So `seenAt` is "last whisper heard from this contact".
- Contacts taken offline in this session (`MarkOffline`) are already removed
  from `peers`. The stale ones are contacts saved in earlier sessions and not
  heard from since login: early in a session, `/muber disconnect` whispers up
  to 24 of them, each a (hidden since beta.14) not-found line.

## Design

- `Core/Constants.lua`, `NS.Network`: add `GoodbyeFresh = 1800` with a short
  comment: a contact gets a goodbye whisper only when it whispered us within
  this many seconds. 1800 s matches `GossipFresh`, the existing "heard
  recently" bound; it covers three `ContactGap` (600 s) probe cycles.
- `Core/Net/Presence.lua`, `SendGoodbye`: build the target list from
  `ListPeers(false)`, keeping only entries with
  `now - (entry.seenAt or 0) <= ConstantsMod.Network.GoodbyeFresh`, then
  whisper the first `GOODBYE_MAX_PEERS` of them. `ListPeers` is already
  sorted newest first, so the cap keeps the freshest.
- The channel `G` is unchanged.
- No wire change, no saved-variable change.

## Test plan

Keep it short (`tests/network_test.lua`), failing before the fix:

- Seed two contacts with `Discovery.RememberPeer`; set one contact's
  `seenAt` to now minus 4000 s in `MuberDB.network.peers`. Call
  `Presence.SetEnabled(false)`. Exactly one `G` whisper goes out, to the
  fresh contact.

## Gates

- `lua5.1 tools/check.lua`, `lua5.1 tests/run.lua` (disposable Docker
  container, removed afterwards).
- `CHANGELOG.md` entry at release time.
- `VERIFICATION.md` section 2 (`/muber disconnect`): still passes.

## Decisions

- `GoodbyeFresh` is 1800 s, 30 min (user decision 2026-12-18).
