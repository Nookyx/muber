# Muber - Mage Uber

Muber is a standalone World of Warcraft Forever Mage portal-services addon. It has no Wuber runtime dependency. Its network uses its own `MuberNet` channel and `MUBER` addon-message prefix.

## Install

1. Extract the `Muber` folder into `World of Warcraft/_forever_/Interface/AddOns/`.
2. Enable Muber on the character selection AddOns screen if it is not already enabled.
3. If Muber is already installed, type `/reload`; no full restart is required for this update.
4. Log in and type `/muber`.

## Networking model

- Every Muber installation joins `MuberNet` automatically and announces H presence independently of portal availability.
- A valid incoming `CHAT_MSG_ADDON` event's sender is the only source used as the identity of a directly heard client. Names carried in payloads never become verified contacts.
- Direct addon whispers establish verified contacts. Channel presence establishes a directly heard client but not a verified whisper contact.
- K gossip contains only recently and directly heard Muber clients. WHO, gossip, helper and static-seed names remain unverified candidates until they answer a MUBER whisper.
- D provider beacons are the only way to enter the portal-provider directory. A normal Muber presence announcement never creates a provider listing.
- Whisper queries are paced through one outbox. Every Muber addon message is limited to 250 bytes.
- `CHAT_MSG_SYSTEM` not-found responses caused by recent Muber addon whispers are hidden from chat and create temporary offline cooldowns. Unrelated not-found messages remain visible; repeated unanswered probes also create temporary cooldowns.
- Optional `MuberSeedData` and `MuberHelperData` registries may be supplied by a Muber distribution maintainer using schema `{ v = 1, faction = "Horde" or "Alliance", ruleset = "GLOBAL" or a realm ruleset, made = UnixTimestamp, names = { ... } }`. Each registry is limited to 40 entries, must be current, and is faction/ruleset checked. All names remain candidates until the named character answers a MUBER whisper; lists never grant privileges.
- Built-in static seed lists are intentionally empty until Muber operators have verified volunteers and explicitly maintain a Muber-specific list. There are no bundled personal names or founder accounts. No Wuber channels, identifiers, communities or seed identities are reused.
- To provide a private helper/seed registry, use a small companion addon that sets the appropriate global (`MuberHelperData` or `MuberSeedData`) before `PLAYER_LOGIN`. Each value uses the schema above. The companion must be loaded before Muber's login-time bootstrap; do not edit the live saved-variable tables.

## Commands

- `/muber` - open the interface
- `/muber on` / `/muber off` - start or stop portal advertising (network presence stays enabled)
- `/muber disconnect` - leave network presence
- `/muber test` - run the local diagnostics
- `/muber scan` - refresh known peers and channel presence
- `/muber peers` - list verified contacts, direct clients, providers and unverified suggestions by source
- `/muber status` / `/muber debug` - inspect service and transport status
- `/muber price <gold>` or `/muber price <destination> <gold>`
- `/muber free` / `/muber paid`
- `/muber dest <destination>`
- `/muber accept <number>` / `/muber decline <number>`

The UI's **Scan for Mages** control launches the Blizzard WHO query from a real button click. WHO results are suggestions only; they are quietly verified through Muber addon whispers.

## Tests and limitations

- `lua5.1 tools/check.lua` validates TOC order, module dependencies, hard-rule patterns and Lua 5.1 syntax constraints.
- `lua5.1 tests/run.lua` runs the two-client fake-WoW regression harness. It covers channel-local discovery, cross-layer addon whispers, sender identity, gossip trust boundaries, helper/seed candidates, provider-only D beacons, provider withdrawal, not-found matching, offline cooldowns, `/muber peers`, and the 250-byte protocol limit.
- A test harness is a simulation. Live channel membership, WHISPER routing, WHO throttling, name formatting and layer crossing still require in-game verification.
- The addon does not automatically cast portals, invite players, conduct trades or move gold. All payment and party actions remain manual.
- A faction-wide mesh is emergent: discovery depends on active Muber clients, valid channel visibility, WHO suggestions and directly reachable whisper contacts. No addon API can guarantee global visibility if the client/server hides all bootstrap paths.
- No new Lua files were added in this release. `/reload` is sufficient; a full restart is not required.
- The fake game is a simulation. The two-client tests do not replace a live Forever test for channel visibility, addon whisper delivery, WHO behaviour or cross-layer reachability.

## Licence and attribution

Muber is distributed under GPL-3.0-only. Its network design adapts relevant architecture and behaviours from the Wuber project; see `NOTICE` and `LICENSE`. Muber uses its own channel, prefix and protocol.
