# MuberX - Mage Uber

MuberX is a standalone World of Warcraft Forever Mage portal-services addon. It has no Wuber runtime dependency. Its network uses its own `MuberXMesh` channel and `MUBERX` addon-message prefix.

## Install

1. Extract the `MuberX` folder into `World of Warcraft/_forever_/Interface/AddOns/`.
2. Enable MuberX on the character selection AddOns screen if it is not already enabled.
3. If MuberX is already installed, type `/reload`; a full game restart is only needed when the update adds new Lua files to the TOC.
4. Log in and type `/muberx`.

## Networking model

- Every MuberX installation joins `MuberXMesh` automatically and announces H presence independently of portal availability.
- A valid incoming `CHAT_MSG_ADDON` event's sender is the only source used as the identity of a directly heard client. Names carried in payloads never become verified contacts.
- Direct addon whispers establish verified contacts. Channel presence establishes a directly heard client but not a verified whisper contact.
- K gossip contains only recently and directly heard MuberX clients. Gossip, helper and static-seed names remain unverified candidates until they answer a MUBERX whisper.
- D driver beacons are the only way to enter the portal-driver directory. A normal MuberX presence announcement never creates a driver listing.
- Whisper queries are paced through one outbox. Every MuberX addon message is limited to 250 bytes.
- `CHAT_MSG_SYSTEM` not-found responses caused by recent MuberX addon whispers are hidden from chat and create temporary offline cooldowns. Unrelated not-found messages remain visible; repeated unanswered probes also create temporary cooldowns.
- Optional `MuberXSeedData` and `MuberXHelperData` registries may be supplied by a MuberX distribution maintainer using schema `{ v = 1, faction = "Horde" or "Alliance", ruleset = "GLOBAL" or a realm ruleset, made = UnixTimestamp, names = { ... } }`. Each registry is limited to 40 entries, must be current, and is faction/ruleset checked. All names remain candidates until the named character answers a MUBERX whisper; lists never grant privileges.
- Built-in static seed lists are intentionally empty until MuberX operators have verified volunteers and explicitly maintain a MuberX-specific list. There are no bundled personal names or founder accounts. No Wuber channels, identifiers, communities or seed identities are reused.
- To provide a private helper/seed registry, use a small companion addon that sets the appropriate global (`MuberXHelperData` or `MuberXSeedData`) before `PLAYER_LOGIN`. Each value uses the schema above. The companion must be loaded before MuberX's login-time bootstrap; do not edit the live saved-variable tables.

## Commands

- `/muberx` - open the interface
- `/muberx on` / `/muberx off` - start or stop portal advertising (network presence stays enabled)
- `/muberx disconnect` - leave network presence
- `/muberx test` - run the local diagnostics
- `/muberx scan` - refresh known peers and channel presence
- `/muberx peers` - list verified contacts, direct clients, drivers and unverified suggestions by source
- `/muberx status` / `/muberx debug` - inspect service and transport status
- `/muberx price <gold>` or `/muberx price <destination> <gold>`
- `/muberx free` / `/muberx paid`
- `/muberx dest <destination>`
- `/muberx accept <number>` / `/muberx decline <number>`

## Tests and limitations

- `lua5.1 tools/check.lua` validates TOC order, module dependencies, hard-rule patterns and Lua 5.1 syntax constraints.
- `lua5.1 tests/run.lua` runs the two-client fake-WoW regression harness. It covers channel-local discovery, cross-layer addon whispers, sender identity, gossip trust boundaries, helper/seed candidates, driver-only D beacons, driver withdrawal, not-found matching, offline cooldowns, `/muberx peers`, and the 250-byte protocol limit.
- A test harness is a simulation. Live channel membership, WHISPER routing, name formatting and layer crossing still require in-game verification.
- The addon does not automatically cast portals, conduct trades or move gold. Accepting a request invites the rider to your party unless the auto-invite setting is off (in which case the Invite button on the Accepted row invites by hand); casting and payment remain manual.
- A faction-wide mesh is emergent: discovery depends on active MuberX clients, valid channel visibility and directly reachable whisper contacts. No addon API can guarantee global visibility if the client/server hides all bootstrap paths.
- The fake game is a simulation. The two-client tests do not replace a live Forever test for channel visibility, addon whisper delivery or cross-layer reachability.

## Licence and attribution

MuberX is distributed under GPL-3.0-only. Its network design adapts relevant architecture and behaviours from the Wuber project; see `NOTICE` and `LICENSE`. MuberX uses its own channel, prefix and protocol.
