# MUB-4: beacon whispers keep going to logged-out riders

Status: open, ready for implementation. Filed 2026-12-18 during the MUB-1
root-cause work; analysis 2026-12-18 against commit `89da3ed`. Re-read each
file before editing.

## Requirement

A provider Mage stops whispering beacons to a rider as soon as Muber knows
the rider is gone: after the first not-found line for that rider, or after
the rider's goodbye packet.

## Current behavior

- A rider is any Muber client that sent this client a `Q` query by whisper.
  `Beacons.HeardQuery` (`Core/Net/Beacons.lua:125-150`, WHISPER branch)
  stores `riders[key] = { name, address, at = now }`. Every other client's
  probe rounds (`Discovery.Probe`) send these queries, so most known peers
  become riders.
- `SendToRiders` (`Core/Net/Beacons.lua:58-76`) whispers to every rider whose
  `at` is within `RiderKeep` (330 s, `Core/Constants.lua`), at most 24,
  sorted by name. Callers:
  - `Beacons.SendBeacon` (`:78-98`) when the beacon changed or the heartbeat
    is due. `Beacons.Tick` (`:167-181`) calls it every `HeartbeatSeconds`
    (60) plus 0-10 s jitter while the player is an online provider.
  - `Beacons.SendOffline` (`:100-108`), the `X` withdrawal.
- `riders` is local to `Core/Net/Beacons.lua` (also exposed as
  `NS.State.riders`). The only pruning is the `RiderKeep` expiry inside
  `SendToRiders`, `Tick` and `StatusText`.
- Since beta.14 the not-found line from a beacon whisper correlates:
  `Transport.SendRaw` records every WHISPER in `recentWhispers`,
  `Discovery.OnSystemMessage` matches the line, hides it and calls
  `Discovery.MarkOffline(name, "NOT_FOUND")`. `MarkOffline`
  (`Core/Net/Discovery.lua`) clears peers, direct, candidates and providers,
  but cannot reach `riders`.
- A goodbye `G` (`Inbox` -> `Presence.ReceiveGoodbye`) forgets direct and
  provider entries, but not the rider.
- Net effect: a rider who logs out keeps getting a beacon whisper about every
  65 s for up to 330 s after their last query, so up to 5 wasted whispers,
  each producing a (hidden) not-found line and a `MarkOffline` call that
  escalates the rider's back-off.

## Design

- `Core/Net/Discovery.lua`: add `Discovery.IsOffline(name)`. It returns true
  when `offline[key]` has `untilAt > now` or `rejectedUntil > now`, the same
  test `Discovery.Probe` and `WhisperRound` already inline. Use it in those
  two places too only if that reads simpler; otherwise leave them.
- `Core/Net/Beacons.lua`, `SendToRiders`: while collecting names, delete and
  skip every rider for which `DiscoveryMod.IsOffline(entry.name)` is true.
  Beacons already depends on Discovery at load time (TOC order), so no new
  dependency.
- `Core/Net/Beacons.lua`: add `Beacons.ForgetRider(sender)`, deleting the
  rider by `UtilMod.NameKey(sender)`.
- `Core/Net/Inbox.lua`, `kind == "G"` branch: after
  `PresenceMod.ReceiveGoodbye(sender, fields)`, call
  `BeaconsMod.ForgetRider(sender)`. Inbox already holds `BeaconsMod`. Only
  the event sender is used (AGENTS.md rule 12).
- Result: a logged-out rider costs at most one beacon whisper, the one whose
  not-found line takes the rider offline. A rider who sent a goodbye costs
  none.
- No wire change, no saved-variable change, no new timer.

## Test plan

Keep tests short (`tests/network_test.lua`), failing before the fix:

- An online provider (Mage with portals, `/muber on`) receives
  `Beacons.HeardQuery("Gone Rider", { "Q", "1", <own faction code>, "" }, "WHISPER")`
  for a name that is not a client in the world, so the harness answers every
  whisper with a not-found line. Advance 300 s; whispers to "Gone Rider" in
  `client.sent` equal 1 (before the fix: about 5).
- A second client sends a goodbye (`Presence.SetEnabled(false)` on it) after
  querying the provider; `NS.State.riders` no longer holds it.

## Gates

- `lua5.1 tools/check.lua`, `lua5.1 tests/run.lua` (disposable Docker
  container, removed afterwards).
- `CHANGELOG.md` entry at release time.
- `docs/VERIFICATION.md` section 6: as a provider, have a second client query you
  and log out; `/muber debug` shows at most one whisper to it afterwards.

## Decisions

- Riders heard on MuberNet recently keep getting their whisper beacon; this
  ticket only stops whispers to riders who are gone (user decision
  2026-12-18). Riders exist for clients the channel may not reach.
