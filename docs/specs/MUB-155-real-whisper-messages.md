# MUB-155: inventory of real (plain-chat) whisper messages

Status: **open, audit only**. No copy has been changed. This file records
every whisper Muber itself sends as readable plain chat, so the wording can
be revised in one pass. It is an inventory, not a design for new copy: no
replacement wording is decided here.

## Definition used

"Real" whisper messages are plain-chat whispers sent with
`SendChatMessage(text, "WHISPER", nil, target)`. They are the only addon
sends a recipient reads as ordinary chat. Everything else that is called a
"whisper" in the codebase is excluded, see "Not real whisper messages"
below.

## Where they go out

All three go through one local helper, `ChatWhisper`, in
`Services/Bookings.lua:58-64`:

- Skips silently when the target or text is empty.
- Skips silently when `UtilMod.ChatMessagingLocked()` is true: the note is
  dropped, not queued or deferred. The booking itself still proceeds on the
  addon outbox, so a locked chat never loses the booking.
- Skips silently when the `SendChatMessage` global is missing, and wraps the
  send in `pcall`.

The three call sites are the only `ChatWhisper` callers and the only
`SendChatMessage` callers in production code. A search for
`SendChatMessage`, `SendTell` and `ChatWhisper` over the tree returns the
three sites below, the helper, tests and the harness only.

## The three messages

### 1. Request note: rider to driver

- Source: `Bookings.RequestPortal`, `Services/Bookings.lua:824`, inside the
  delivery callback of the `R` packet at lines 885-894. It fires only once
  the outbox accepts the request, so a queued, deferred or hard-failed
  request sends no note (pinned in `tests/delivery_test.lua`).
- Target: the listing's `whisperAddress` or `listing.name` (line 868).
- Template, lines 893-894:

  > Hi! I'd like a portal to `<portal.name>`. Happy to pay `<amount>`g.

  where `<amount>` is `UtilMod.FormatGold(RequestTotal(price, muberEats,
  listing.food, listing.water))`. `RequestTotal` (`Services/Bookings.lua:797-804`)
  adds the requested Muber Eats food and water prices to the portal price.
  The portal price is the listing's advertised `prices[portalCode]`, clamped
  (line 847). The rider hears the total including eats, not just the portal
  price.
- Rendered example (1g portal, no eats, Stormwind):

  > Hi! I'd like a portal to Stormwind. Happy to pay 1g.

- Test coverage: substring only. `tests/network_booking_test.lua:56-57`
  pins `Stormwind` and `1g`; `tests/network_features_test.lua:134` pins the
  eats-inclusive total `4g` (1g portal + 2g food + 1g water). No test pins
  the full string.

### 2. Accept reply: driver to rider

- Source: `Bookings.ReplyToRequest`, `Services/Bookings.lua:911`, inside the
  delivery callback of the `A` packet, accept branch at lines 937-956. It
  fires only on accept and only once the reply is accepted by the client,
  before the auto-invite at line 966. A decline sends no plain-chat
  whisper: only the `N` packet and a local driver print (lines 974-976).
- Target: the request's `rider`.
- Template, lines 955-956:

  > Sure! Portal to `<portal name>` for `<amount>`g.

  `<portal name>` is `ConstantsMod.PortalByCode[portalCode].name`
  when the code is known, otherwise the raw `portalCode`. `<amount>` is
  `UtilMod.FormatGold(RequestTotal(price, muberEats, foodPrice, waterPrice))`,
  where the food and water prices come from the request's
  `quotedEatsPrices` when present and fall back to the driver's current
  `PortalServicesMod.EatsPrice(kind)` (lines 948-953). The driver freezes
  the promised amount onto the record as `acceptedTotal` at line 960, after
  the whisper.
- Rendered example (1g portal, no eats, Stormwind):

  > Sure! Portal to Stormwind for 1g.

- Test coverage: substring only. `tests/network_booking_test.lua:64-65`
  pins `Stormwind` and `1g`; `tests/network_features_test.lua:138` pins
  the eats-inclusive total `4g`; `tests/quoted_eats_prices_test.lua:46,84`
  pin that the accept whisper states the quoted total, not a retuned price.
  No test pins the full string.

### 3. Payment confirmation: driver to rider

- Source: `RecordPaymentReceived`, `Services/Bookings.lua:440-448`, called
  from `Bookings.OnPlayerMoney` (lines 470-482) on a positive gold delta.
  The delta must match an incoming booking via `BestPaymentMatch`
  (lines 421-436): status `Accepted`, not yet `paidAt`, price above zero,
  and the received amount within 0.5x to 1.5x of the price, closest match
  wins. An unmatched delta (loot-shaped) is silent, and a booking already
  marked `paidAt` never re-whispers. The rider-side mirror,
  `RecordPaymentSent` (lines 454-460), marks the outgoing record only and
  sends nothing.
- Target: the request's `rider`.
- Template, lines 447-448:

  > Payment of `<amount>`g received. Thank you! Have a good ride with Muber and safe travels!

  where `<amount>` is `UtilMod.FormatGold(copper / 10000)`. `FormatGold`
  (`Core/Util.lua:324-329`) renders whole gold as an integer (`1g`) and
  fractions with two decimals (`0.50g`). This message names neither the
  portal nor either player.
- Rendered examples:

  > Payment of 1g received. Thank you! Have a good ride with Muber and safe travels!
  > Payment of 0.50g received. Thank you! Have a good ride with Muber and safe travels!

- Test coverage: substring only. `tests/network_booking_test.lua:136-139`
  pin `1g`, `Thank you`, `good ride with Muber` and `safe travels`;
  line 177 pins `0.50g`. No test pins the full string.

## Shared rendering rules

- All three amounts use `FormatGold` plus a literal `g` suffix. No message
  has a special free wording: a zero price renders as `0g` in all three.
- All three are inline string concatenations at the call site. There is no
  copy table, template constant or localization layer to edit.
- Request and accept state a total that includes requested Muber Eats;
  payment states only the gold delta that actually arrived. Changing the
  amount phrasing in one message does not change the others' sources.
- Punctuation: request and accept end with a period after `g.`; payment
  ends with `safe travels!`.

## Not real whisper messages

- `Transport.SendWhisper` (`Core/Net/Transport.lua:378-382`) is an
  addon-message send: it packs a protocol packet and enqueues it for
  `C_ChatInfo.SendAddonMessage` with distribution `WHISPER`. The `WHISPER`
  there is a route, not readable chat. This covers all `H`, `G`, `K`, `Q`,
  `R`, `A`, `N`, `S` and `T` packets.
- `Widgets.OpenWhisper` / `Widgets.OpenWhisperContextMenu`
  (`UI/Widgets.lua:53-71`) call `ChatFrameUtil.SendTell`, which only opens
  the player's own chat edit box prefilled with `/w <name> `. Nothing is
  sent until the player types and sends it. Callers: `UI/FavoritesTab.lua:131`
  and `UI/PortalsRequests.lua:94`.
- `UtilMod.Print` lines go to the local chat frame only; no recipient
  receives them as a whisper.

## Update preparation: what a wording pass must touch

- All three templates in `Services/Bookings.lua` (lines 447-448, 893-894,
  955-956). There is no single place to edit.
- Tests assert substrings, not full strings, so a wording pass should add
  exact-match assertions for all three rendered templates (including an
  eats-inclusive total and a fractional amount) before or with the edit.
- `DESCRIPTION.md:17` quotes the request and accept messages with a 1g
  Stormwind example; the payment message is not quoted there. Update the
  two quotes if their wording changes.
- `Services/Bookings.lua:25-30` still describes "the two courtesy touches
  around a booking". The payment confirmation is a third; fix that comment
  in the same pass.
- No wire, saved-variable, protocol-version or debug-surface change is
  implied by rewording alone: the packets and the `250`-byte budget are
  untouched, and the sends keep the same `ChatWhisper` guards. If a
  revision adds a new send, a new trigger, or a failure the UI does not
  surface, re-check the diagnostics trigger test before shipping it.
