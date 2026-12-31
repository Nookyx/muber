# MUB-71: pause network traffic inside dungeons, raids and battlegrounds

## Requirement

While the player is inside a party instance (dungeon), a raid instance, or a
battleground, Muber must not send or receive any network traffic: no channel
packets, no whispers, no heartbeats, no beacons, no discovery rounds, no
booking or review handling. The requester floated "maybe even force leave
MuberXMesh". When the player leaves the instance, Muber resumes.

Both design decisions are resolved (user):

1. Mechanism: gate traffic in code, stay joined to MuberXMesh (Option 1).
   No chat print on pause entry.
2. Transparency: the Find status line only: "Paused - Disabled in
   Instances" with the yellow away dot (never the red offline one), no
   BG/Dungeon/Raid split, no chat print, no settings toggle.

The user also confirmed: Forever has battlegrounds but no arenas, and the
rider-wants-a-portal-out-of-the-instance case does not make sense (inside
an instance group, a mage portals the group for free at the end of runs
anyway), so the pause narrows no real use case.

## Grounded current behavior (file:line)

- All periodic traffic is driven by the 5s maintenance ticker
  (`Muber.lua:19-39`): `Transport.CheckChannel(AutoJoinEnabled())`,
  `Discovery.Maintain()`, `Beacons.Tick()`, `Presence.Tick()`,
  `Services.PruneListings()`.
- Every zone change fires `PLAYER_ENTERING_WORLD` (`Muber.lua:83`), which 2s
  later runs `RefreshAfterLogin` (`Muber.lua:41-51`): rejoin plus a FULL
  discovery whisper round (`Discovery.WhisperRound("full")`). Entering a
  dungeon/raid/BG therefore currently triggers a rejoin attempt and a full
  whisper round from inside the instance - the loudest single argument for
  the pause.
- `ZONE_CHANGED_NEW_AREA` (`Muber.lua:10`, handled at `93-96`) calls
  `Transport.OnChannelEvent()` = `CheckChannel(true)` (`Transport.lua:688`)
  plus a UI refresh.
- Send chokepoint: `Transport.Enqueue` (`Transport.lua:514`) is the single
  entry for `SendChannel`/`SendWhisper` (`Transport.lua:561-573`); the
  outbox drains in `FlushQueue`/`Transmit` (`Transport.lua:467-512`).
- Receive chokepoint: `Inbox.OnAddonMessage` (routed from `Muber.lua:86-87`)
  is the single entry for all incoming MUBER packets; it also updates
  `NS.State.channelOthersAt` and the incoming counters.
- Existing state layers the pause must stay orthogonal to:
  - `Transport.disconnected` - the manual disconnect; `Transport.Disconnect`
    (`Transport.lua:267-287`) really leaves the channel via
    `LeaveChannelByName` and `CheckChannel` refuses to rejoin while set
    (`Transport.lua:222`).
  - `MuberXDB.online` - the advertising flag
    (`Services.SetOnline`/`BroadcastListing`, `PortalServices.lua:448-485`,
    `194-195`). `Services.Disconnect` (`PortalServices.lua:487-498`) is the
    full manual-off flow (offline beacon, `online=false`, presence off,
    channel leave, print).
- Peer-side listing TTL is 150s (`NS.ListingTTL`), heartbeats every 60s plus
  jitter (`NS.HeartbeatSeconds`). A pause longer than 150s lets the driver's
  listing expire on peers; resume must re-broadcast it.
- Find status row (`UI/RequestRideTab.lua:525-548`): `Transport.OnNetwork()` picks
  "Connected - NNN Drivers offering" (green) vs "Disconnected" (dusty);
  `STATUS_VALUE_WIDTH = 230` reserves the longest string so the
  Connect/Disconnect toggle keeps its x position (MUB-63). A paused string
  must fit that width.

## Instance detection on Forever (grounded)

- `IsInInstance()` EXISTS on Forever: returns `(isInInstance: bool,
  instanceType: cstring)`. ForeverDungeonJournal (a shipped local addon)
  uses it behind a `type(...) == "function"` guard and tests
  `kind == "party"` / `kind == "raid"` (`RunLog.lua:537-540`,
  `Raids.lua:666-668`). Battlegrounds (and arenas, if any exist) report
  `kind == "pvp"`. Must be type-checked per AGENTS.md rule 5.
- `IsInBattleGround` does NOT exist on Forever (verified via the API tool);
  the `IsInInstance` kind "pvp" is the battleground signal.
- `GetInstanceInfo()` exists, but its name can be a secret value on this
  client (FDJ guards `issecretvalue`, `Raids.lua:674`). Use the kind, not
  the instance name, for the pause reason.
- Events: `ZONE_CHANGED_NEW_AREA` and `PLAYER_ENTERING_WORLD` both fire on
  instance entry/exit and both are already registered. Re-evaluating
  `IsInInstance()` on each, plus a self-heal check on the 5s maintenance
  tick, is robust to event-timing quirks and teleports.

## Design

### Mechanism (OPEN decision)

Option 1 (RECOMMENDED): gate traffic in code, stay joined to the channel.

- A Transport-level flag (e.g. `Transport.instancePaused` plus a reason
  string) set by an evaluate helper: `IsInInstance()` kind in
  {party, raid, pvp} -> paused; otherwise resumed.
- Gate points:
  - `Transport.Enqueue` rejects while paused, and the outbox queue is
    dropped on pause entry so queued items cannot leak out afterwards.
  - `Inbox.OnAddonMessage` early-returns while paused, before the
    counters and `channelOthersAt` updates.
  - The maintenance ticker skips the traffic calls (`CheckChannel`,
    `Discovery.Maintain`, `Beacons.Tick`, `Presence.Tick`) but keeps the
    local `PruneListings` and the pause self-heal.
  - `RefreshAfterLogin` skips the discovery round while paused;
    `OnChannelEvent` (the `CheckChannel(true)` on zone events) is gated.
- Resume on exit: clear the flag; if not `Transport.disconnected`,
  `CheckChannel(AutoJoinEnabled())`; `Presence.Announce(true)`; if
  `MuberXDB.online`, `Services.BroadcastListing(true)` (the listing expired
  on peers); UI refresh.
- Rating 9/10: fully satisfies "no send/receive" with zero channel churn,
  instant resume, and no join-fail warning risk inside a BG.

Option 2: also leave MuberXMesh on pause (the requester's "force leave").

- Reuse the `Transport.Disconnect` leave machinery on pause entry; rejoin
  on resume.
- Rating 6/10: stricter "genuinely off the network" semantics, but adds
  churn: roughly 3s rejoin on exit, join-fail counter and the "Couldn't
  join MuberXMesh" warning risk inside a BG, and the Inbox gate already
  prevents processing any channel packet that arrives while joined. Only
  worth it if the user wants the client truly off the channel, not just
  silent.

Recommendation: Option 1. The functional requirement is "no send/receive",
which gating fully satisfies; leaving the channel adds cost without adding
functional benefit.

### Transparency (OPEN decision)

Verdict: yes, lightweight transparency. A silent self-initiated network
shutdown confuses users (listings vanish, peers vanish, no explanation),
but heavy chat spam violates the MUB-1 precedent (suppress chat noise).

- Option A: Find status line only. A paused state ("Paused - Battleground"
  / "Paused - Dungeon" / "Paused - Raid", offline dot) in the existing
  status row. Zero chat noise. Rating 8/10.
- Option B (RECOMMENDED): status line plus ONE system print on pause entry
  (e.g. "Muber paused inside a battleground; traffic resumes when you
  leave."). Silent on resume: the status line returning to "Connected" and
  the listings reappearing are feedback enough. Rating 9/10.
- Option C: silent. Rating 5/10 (confusing state change).
- Option D: settings toggle. Rating 6/10 (schema plus UI overkill for an
  almost-universally-desirable behavior; add later if a user objects).
- Not recommended: entry plus exit prints (spam; the exit leg is redundant
  with the status line).

Status-line width: the paused string must fit `STATUS_VALUE_WIDTH = 230`
(MUB-63 toggle position); kind-based strings are short and stable.

## State interactions (must hold)

- The pause is orthogonal to `Transport.disconnected` (manual) and
  `MuberXDB.online` (advertising). The pause never overwrites either.
  Resume only auto-rejoins when the user has not manually disconnected.
- The pause does not change `MuberXDB.online`; a paused driver is still
  "online" in DB terms, so resume re-broadcasts the listing.
- No wire change (`ProtocolVersion` stays 1); no SavedVariables/schema
  change (the flag is runtime state) unless a settings toggle is chosen.

## Unverified (flag, do not block)

- Whether Forever blocks addon-channel sends inside BGs: affects severity,
  not design (the pause makes it moot).
- Whether the "rider inside an instance requests a portal out" case works
  on Forever at all (portal use inside an instance). The pause narrows
  this rare edge case; the maintainer proposed the pause, so it is
  accepted. Flag for awareness.
- Whether Forever has arenas (Vanilla-classic content suggests no); if so,
  kind "pvp" covers them too (almost certainly desirable).

## Test plan (test-first, per the workflow skill)

- Harness: fake `IsInInstance`/`GetInstanceInfo` (return party/raid/pvp/
  false as the test needs) plus the zone events.
- Regression tests: paused blocks `Enqueue` on both routes and Inbox
  dispatch; the queue is dropped on pause entry; the ticker skips traffic;
  resume restores send/receive and re-announces and re-broadcasts the
  listing; a manual disconnect takes precedence over auto-resume; the
  status line shows the paused reason.
- Both gates green: `lua5.1 tests/run.lua`, `lua5.1 tools/check.lua`.

## Gates

- `lua5.1 tests/run.lua` and `lua5.1 tools/check.lua` must pass before the
  row moves on.
