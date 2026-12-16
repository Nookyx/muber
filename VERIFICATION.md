# Muber In-Game Verification Checklist

Manual verification steps for MUBER on **WoW Forever** (Interface 16001, Classic
content on the modern Midnight-engine client). Run through this after any change
to networking, protocol, or UI code.

Recommended setup:

- **Client A**: a Mage (or any character) with Muber loaded.
- **Client B**: a second character/account, ideally also a Mage, in the same
  party/raid or nearby so channel/whisper delivery is realistic.
- **Client C** (optional): a non-Mage alt for negative tests.
- Keep the chat filter showing addon messages if the client has one, and watch
  for red error text (`/console scriptErrors 1`).

---

## 1. Load and basic wiring

- [ ] Enable Muber in the addon list on the Forever client. The addon must load
      with **no "out of date" warning** (Interface 16001 matches) and no
      dependency errors.
- [ ] `/console scriptErrors 1`, then `/reload`. No Lua errors on load.
- [ ] `/muber help` prints the command list (open window, on/off, disconnect,
      test, scan, status, peers, price, free/paid, dest, accept/decline).
- [ ] `/muber` opens the main window.
- [ ] `/muber status` reports network state and does not report join failures.
- [ ] `/muber scan` completes and reports MuberNet/whisper contact refresh.
- [ ] `/muber test` (single-client self-test) completes without errors.

## 2. Join, presence, and identity

- [ ] After load, `/muber status` shows the addon is on the MuberNet channel.
- [ ] `/muber peers` lists self only (no bogus entries).
- [ ] With client B also loaded, within one heartbeat each client sees the other
      listed as a **direct client** (whisper-verified), not just a suggestion.
- [ ] A third client joining later appears for existing clients without a
      `/reload` on either side.
- [ ] `/muber disconnect` removes the client from the network (others drop it
      from peers after the presence timeout); `/muber on` rejoins cleanly.

## 3. Offer/price lifecycle (single client)

- [ ] `/muber price 5000` → window destination button shows a price; status
      reflects "offering".
- [ ] `/muber free` → price becomes FREE.
- [ ] `/muber paid` → price returns to a paid value (asks or uses last price).
- [ ] `/muber dest Stormwind` (and each other supported destination) → the
      destination button label updates to that destination.
- [ ] `/muber off` → stops offering portals; network stays connected
      (`/muber status` still shows connected); other clients stop receiving
      this client's portal beacons.
- [ ] `/muber on` → offering resumes.

## 4. Two-client portal flow (A = requester, B = provider)

- [ ] B offers portals (`/muber on`, a destination, a price).
- [ ] A's window lists B as a provider for that destination (via provider-only
      D beacons).
- [ ] A clicks Request (or uses the request flow) → B receives the request.
- [ ] `/muber accept <number>` on B → A gets the portal; A's portal actually
      opens/teleports correctly on the Forever client (Classic destination
      behavior — verify each supported destination at least once: Stormwind,
      Ironforge, Darnassus, Orgrimmar, Undercity, Thunder Bluff).
- [ ] `/muber decline <number>` on B → A is told the request was declined; no
      portal opens.
- [ ] **Sender-of-event identity**: with both A and B offering, B requests from
      A — the portal that opens must be **A's** (A's destination/price), never
      B's own or a spoofed third party's.
- [ ] Price shown to A matches B's current advertised price after B changes it
      with `/muber price` (update propagates without relogging).

## 5. Negative tests (provider-only beacons, untrusted senders)

- [ ] Client C (non-Mage / not offering) never appears as a portal provider for
      anyone, even if it sends channel chatter.
- [ ] A client that only *requests* portals does not advertise itself as a
      provider.
- [ ] Requests/beacons appearing to come from a character not in B's verified
      contacts are treated as **unverified suggestions** only — they never
      auto-populate the trusted portal list (check `/muber peers` source
      labels: verified contacts, direct clients, providers, unverified
      suggestions).

## 6. Message limits and pacing

- [ ] Send many messages rapidly (spam `/muber scan` / price toggles, or have
      many peers trigger beacons): no chat spam errors, no "message too long"
      failures — the 250-byte limit plus coalescing must keep every send
      under the limit.
- [ ] With several peers connected, watch that D beacons are coalesced (no
      per-peer message floods) and `/muber status` shows sends succeeding with
      drops/hard-fails at 0.
- [ ] If a channel send is ever rejected (`cantSend` set), the transport falls
      back to whispers for known contacts and recovers when the channel works
      again — observable as WHISPER route counters increasing in status.

## 7. Combat and lockdown behavior

- [ ] Enter combat (or a BG/arena) as a client that is connected. No Lua errors
      from Muber during combat.
- [ ] While in combat, `/muber status` and `/muber peers` still work and report
      the connection as alive.
- [ ] A portal **request** while the requester is in combat is deferred or
      cleanly refused (no protected-frame error spam); verify the exact
      behavior matches Transport.lua's lockdown handling.
- [ ] After combat ends, the client is still on MuberNet without relogging.

## 8. Persistence and recovery

- [ ] Set a price and destination, then `/reload`: values persist (MuberDB
      saved variables).
- [ ] Disable and re-enable the addon (or `/reload`): rejoining happens
      automatically; peers reappear on other clients.
- [ ] Simulate a channel drop: `/muber disconnect` then `/muber on` — join
      succeeds, prefix re-registers, status clean.

## 9. WoW Forever client compatibility

- [ ] All of the above runs on the **WoW Forever** client (Interface 16001),
      not just a retail/era test client.
- [ ] Portal destinations resolve to Classic-era cities on Forever (no missing
      spell/tooltip errors for Classic portal spells).
- [ ] `C_UnitAuras`-style modern API availability: any aura-dependent code path
      (currently none in Muber core) must be availability-checked before use if
      added later — re-verify this checklist item if aura logic is introduced.

---

Record results below when run:

| Date | Client | Result | Notes |
| ---- | ------ | ------ | ----- |
|      |        |        |       |