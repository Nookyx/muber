# MuberX - Mage Uber

Mage portal services for WoW Forever: find a Mage offering portals, or
advertise your own at your price.

MuberX connects Mages who need portals with Mages who cast them. Whether
you are a Mage without a portal spell stuck in a zone, or a Mage who
wants to earn gold casting portals for others, MuberX handles the
discovery, advertising and bookings over its own network channel,
`MuberXMesh`.

## Find a portal

- Browse every online driver: name, zone, destination icons, prices and rating stars.
- Drivers are grouped "In your zone" first, then "Elsewhere", and sorted by Cheapest, Highest rated or Name. A "Favorites first" toggle pins your favorites to the top of each group.
- Filter by destination with one click, search by name or zone, cap the price (Any, Free, up to 1g, up to 2g), show only drivers in your zone, or set a minimum star rating.
- Request a portal in one click. Your client whispers the driver ("Hey, a MuberX ride to Stormwind, please? 1g."), the driver accepts with one click and whispers back ("Hey, your MuberX ride to Stormwind is confirmed, 1g. Join my party, and I will get you there."). Both agreements are plain chat whispers, so everyone in the conversation can read them.
- Add conjured food and water to a request, cancel a pending request, and mark the ride as paid once it is done.
- Rate the driver 1 to 5 stars after a ride, and keep your favorite drivers in the Favorites tab with a personal note.

## Offer your portals

- One row per learned portal, with an offer toggle and a per-portal price box. Unlearned portals stay greyed out.
- Set any price, down to fractions of gold (0.50g), or check "Free portals" to offer everything at zero.
- Muber Eats: offer conjured food and water alongside your portals, with their own prices, a shared default price, or a free setting.
- Add a driver note that shows next to your listings, so riders know what to expect before they request.
- Pending requests are counted on a badge; accept or decline with one click, and pick a decline reason (Busy, Wrong zone, No runes, Changed mind) so the rider knows why.
- Mark accepted rides complete and track Paid/Unpaid, so you know who still owes you.
- Your last price per portal is remembered, so re-listing after a reset is one click. A rune guard warns when your Runes of Portals run low and pauses advertising at zero, resuming automatically when you restock (Settings, can be turned off).

## Network

- MuberX joins `MuberXMesh` automatically on login. No setup, no accounts, no seed lists: discovery runs over the channel and verified whispers.
- Presence and offering are separate controls: stay discoverable without advertising, or leave the network entirely with one button.
- Version warnings keep the network on current builds.
- All traffic is paced and bounded, and every addon message stays within 250 bytes. MuberX never floods chat.

## Statistics

- A Statistics tab tracks both sides of the trade on row-matched rows: rides given and taken, gold earned and spent, average gold per ride, reviews received, Muber Eats, requests sent and received, and the request acceptance rate.

## Quality of life

- Modern and Classic appearances, with a shared look for every tab.
- Draggable minimap button with a position saved per character.
- Combat-safe: window and offer actions are gated during combat lockdown.
- Dependency-free and GPL-3.0 licensed. MuberX does not depend on Wuber or any other addon, and it is not affiliated with the other Muber addons.

## Commands

`/muberx` opens the window. `/mx` is a short alias.

| Command | What it does |
| --- | --- |
| `/muberx help` | Show all commands |
| `/muberx on` / `/muberx off` | Start or stop offering portals (the network stays connected) |
| `/muberx connect` | Rejoin the network after a disconnect |
| `/muberx disconnect` | Leave the network |
| `/muberx scan` | Refresh `MuberXMesh` and known whisper contacts |
| `/muberx status` | Show network and offering status |
| `/muberx peers` | Show verified contacts, drivers and unverified suggestions by source |
| `/muberx price <gold>` / `/muberx price <destination> <gold>` | Set a price for all portals, or for one destination |
| `/muberx free` / `/muberx paid` | Offer everything free, or restore saved prices |
| `/muberx dest <destination>` | Toggle one portal on or off |
| `/muberx accept <number>` / `/muberx decline <number>` | Answer a pending request by its number |
| `/muberx minimap reset` | Restore the default minimap button position |
| `/muberx test` | Run a single-client network self-test |
| `/muberx debug` | Print network and diagnostics information |

Destinations: Stormwind, Ironforge, Darnassus, Orgrimmar, Undercity,
Thunder Bluff.

## A note on trust

MuberX never automates your character. It does not cast portals,
trade or move gold; the booking is a whispered agreement, and the
cast and the payment stay in your hands. Accepting a request sends
the terms whisper and, unless you turn it off in Settings, invites
the rider to your party.

Built for WoW Forever.
