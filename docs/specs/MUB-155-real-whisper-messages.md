# MUB-155: inventory of real (plain-chat) whisper messages

Status: **open, proposals recorded, awaiting user approval**. No copy has
been changed. The first half of this file is the inventory of every whisper
Muber itself sends as readable plain chat. The second half proposes
revised wording and additional send points; nothing there is decided until
the user approves it.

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

## Proposed wording (not yet approved)

Design principles, grounded in the current code:

- One shared builder for the request and accept agreement, so the two
  sides can never drift: it takes the portal name, the portal price, the
  `muberEats` flag and the two eats prices the caller already resolves
  (listing prices on request, quoted prices with the live fallback on
  accept) and returns the eats clause, the price breakdown and the total.
  The current call sites already resolve exactly those inputs
  (`Services/Bookings.lua:847-862` and `948-956`); the builder only
  formats them.
- A price renders as `free` when `UtilMod.MuberEatsIsFree` says so
  (nil, empty or `<= 0`, `Core/Util.lua:342-345`), and as
  `FormatGold(amount) .. "g"` otherwise. The breakdown lists every booked
  component, so a free food price reads `free food`, never `0g` or
  `FREEg`. A zero total drops the payment clause entirely and says so in
  plain words instead.
- Eats are named only when the flag books them (`F`, `W`, `FW`). The
  whisper names `food` and `water`, matching the request row in
  `UI/PortalsRequests.lua:252-274`, which already itemizes each eat with
  its price and a `FREE` total.

### Request note (rider to driver)

| Case | Proposed text |
| --- | --- |
| Portal only, paid | `Hi! I'd like a portal to Stormwind. Happy to pay 1g.` |
| Portal only, free | `Hi! I'd like a free portal to Stormwind, please.` |
| Portal and food, all paid | `Hi! I'd like a portal to Stormwind, plus food. Happy to pay 3g total (1g portal, 2g food).` |
| Portal, food and water, all paid | `Hi! I'd like a portal to Stormwind, plus food and water. Happy to pay 4g total (1g portal, 2g food, 1g water).` |
| Portal paid, eats free | `Hi! I'd like a portal to Stormwind, plus food and water. Happy to pay 1g total (1g portal, free food, free water).` |
| Everything free | `Hi! I'd like a free portal to Stormwind, plus free food and water. No charge, thank you!` |

### Accept reply (driver to rider)

The accept mirrors the request so the rider can compare the two
whispers line for line. The `Join my party` sentence is new: the invite
already goes out with the accept, so the whisper should say what to do
next.

| Case | Proposed text |
| --- | --- |
| Portal only, paid | `Sure! Portal to Stormwind for 1g. Join my party when you're ready.` |
| Portal only, free | `Sure! Portal to Stormwind, free of charge. Join my party when you're ready.` |
| Portal and food, all paid | `Sure! Portal to Stormwind, plus food. 3g total (1g portal, 2g food). Join my party when you're ready.` |
| Portal, food and water, all paid | `Sure! Portal to Stormwind, plus food and water. 4g total (1g portal, 2g food, 1g water). Join my party when you're ready.` |
| Portal paid, eats free | `Sure! Portal to Stormwind, plus food and water. 1g total (1g portal, free food, free water). Join my party when you're ready.` |
| Everything free | `Sure! Free portal to Stormwind, plus free food and water. No charge. Join my party when you're ready.` |

### Payment confirmation (driver to rider)

| Case | Proposed text |
| --- | --- |
| Paid | `Got your 1g for the portal to Stormwind. Thank you! Have a good ride with Muber and safe travels!` |

Two deliberate limits. First, the destination is named but food and water
are not split out: `BestPaymentMatch` (`Services/Bookings.lua:421-436`)
matches a gold delta against the portal price only, within 0.5x to 1.5x,
so an eats-inclusive payment can miss the match and there is no reliable
breakdown to whisper. Second, there is no free variant: the matcher
requires a price above zero and a positive delta, so free rides (and
eats-only payments on a free portal) stay silent by construction. Fixing
that means matching against `acceptedTotal` instead of `request.price`;
that is a behaviour change, not wording, and is flagged as a follow-up
decision rather than folded into this pass.

### Alternatives considered

- Total only, eats named without per-item prices (keep the current
  shape, add a `plus food and water` clause and free branches): 7/10.
  Simpler, but the whisper alone cannot show what each part costs, which
  is what the request row already shows.
- Itemized breakdown (recommended): 9/10. Matches the UI row, handles
  every free/paid mix without awkward phrasing, and keeps the two
  agreement whispers comparable.
- Drop amounts from the agreement whispers, destination and eats only:
  3/10. Rejected. The plain-chat agreement is the point of these
  whispers; `DESCRIPTION.md:17` presents them as the readable record of
  the deal.

## More interaction points: should new whispers be added?

Recommendation: yes for declines and cancels, no for everything else in
the first pass. The test is whether the event changes what the other
party should do or expect, and whether they would otherwise only learn
about it from a local print inside Muber. Declines and cancels meet it;
the rest do not.

### Add: decline (driver to rider)

Today a decline sends only the `N` packet and a local print on each
side; the rider learns the reason from `UpdateOutgoing`
(`Services/Bookings.lua:390-400`). A whisper in the delivery callback of
the `N` send, reusing the reason codes already on field 4, makes the
refusal readable in chat history:

| Reason | Proposed text |
| --- | --- |
| Busy | `Sorry, I can't do Stormwind right now: busy. Feel free to try again.` |
| Wrong zone | `Sorry, I'm in the wrong zone for Stormwind right now. Feel free to try again.` |
| No runes | `Sorry, I'm out of Runes of Portals, so I can't do Stormwind right now. Try again when I'm restocked.` |
| Changed mind | `Sorry, I changed my mind on Stormwind. Apologies.` |
| Other | `Sorry, I can't take that Stormwind request.` |

Scope: the driver-chosen decline in `ReplyToRequest` and the rune-hold
auto-decline in `ExpireStaleRequests` (both send `N`), via one shared
decline-whisper helper. `SendUnavailable` (cross-faction, unlisted
portal, offline) stays whisper-free: it is a machine refusal, not a
driver choice, the rider already gets the local print, and that path is
currently fire-and-forget without a delivery callback. Rating 9/10.

### Add: cancel, both directions

Today both cancels send only the `C` packet; the other party learns from
a local print (`HandleCancel`, `Services/Bookings.lua:578-598`). Both
`CancelOutgoingRequest` and `CancelIncomingRide` already have delivery
callbacks where the record flips, so a whisper there needs no new
plumbing:

- Rider cancels an unanswered request: `Sorry, I need to cancel my Stormwind request.`
- Driver cancels an accepted ride: `Sorry, I need to cancel the Stormwind portal. Apologies.`

Rating 9/10. The driver-cancel case is the more disruptive one, and the
rider may be waiting in the open.

### Do not add in the first pass

- Completion (driver to rider): 5/10, deferred. The ride is already
  done, the rider gets a local print, and the rating prompt lives in
  the UI. A warm close is possible later, for example
  `Enjoy Stormwind, and thanks for riding with Muber!`, but it adds a
  send for no state the other party needs.
- Ratings (either direction): 2/10. Ratings are statistics, not
  agreements, and whispering a score plainly reads as a judgement, not a
  courtesy. The local print stays.
- Expiry and not-found settlement: 1/10. There is no one to whisper:
  the driver went offline or never answered, and whispering a silent
  driver is nagging. Local prints already exist.
- Incoming request arrival: 2/10. The driver already gets a print and a
  sound; a `Got it` whisper would ping-pong against the request note.
- Rider-side payment: 3/10. The rider just paid; the driver's payment
  confirmation already closes that loop.
- Presence, rune pause and resume: 1/10. Network state, not a booking
  interaction; there is no single recipient.

### Cross-cutting rules for any new send

- Whisper only inside the delivery callback of the packet that carries
  the state change, exactly as the request and accept notes do, so a
  queued, deferred or hard-failed send never produces a whisper for a
  change that did not happen. `ChatWhisper` then keeps its existing
  skip-on-lock and missing-global behaviour for free.
- No wire change: `N` already carries the reason code, `C` and `E`
  already carry the portal code. No saved-variable change, no protocol
  version bump.
- No new Settings toggle in the first pass: the existing three whispers
  have none, and adding two more always-on courtesies follows the same
  precedent. Revisit only if players ask.
- Debug surface: no new `/muber debug` line. The sends reuse
  `ChatWhisper`'s silent skip semantics, the packet (not the whisper) is
  the source of truth, and there is no new state, queue, threshold or
  failure the UI does not surface. Recorded decision for this pass.

## Update preparation: what a wording pass must touch

- All three templates in `Services/Bookings.lua` (lines 447-448, 893-894,
  955-956). If the proposal is approved, replace them with one shared
  agreement builder plus the decline and cancel sends in the delivery
  callbacks of `ReplyToRequest`, `ExpireStaleRequests`,
  `CancelOutgoingRequest` and `CancelIncomingRide`.
- Tests assert substrings, not full strings, so a wording pass should add
  exact-match assertions for every proposed variant (including an
  eats-inclusive total, a free component, an all-free booking and a
  fractional amount) before or with the edit.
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
