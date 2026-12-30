# MUB-155: real (plain-chat) whisper messages, final wording

Status: **open, wording decided, implementation pending**.
No copy has been changed yet. This file is the implementation
verdict: current send sites, final wording, the payment matcher
fix, and the implementation shape.

## Scope

Final wording for five message groups: request note, accept
reply, payment confirmation, decline, and cancel. Decline and
cancel are new plain-chat sends. `SendUnavailable` refusals
(cross-faction, unlisted portal, offline), completion, ratings,
expiry and not-found handling, and presence stay whisper-free.
The two invite-failure whispers in `HandleInviteOutcome`
(`Services/Bookings.lua:167-169`) are existing plain-chat sends
and stay unchanged.

## Current sends

All plain-chat whispers go through one local helper,
`ChatWhisper` (`Services/Bookings.lua:31-37`). It skips silently
when the target or text is empty, when chat messaging is locked
(`UtilMod.ChatMessagingLocked()`), or when `SendChatMessage` is
missing, and it wraps the send in `pcall`. New sends fire only
inside a packet delivery callback, never on enqueue, so a queued,
deferred, or hard-failed packet sends no whisper.

| Send | Site | Fires |
| --- | --- | --- |
| Request note | `Bookings.RequestPortal` (`Services/Bookings.lua:951`), delivery callback at line 1012 | Once the `R` packet is delivered |
| Accept reply | `Bookings.ReplyToRequest` (`Services/Bookings.lua:1038`), delivery callback at line 1064 | Once the `A` packet is delivered |
| Payment confirmation | `RecordPaymentReceived` (`Services/Bookings.lua:567`), via `Bookings.OnPlayerMoney` (line 597) | On a positive gold delta that matches an accepted booking |
| Invite failure | `HandleInviteOutcome` (lines 167-169) | Party full or invite failed; unchanged |

Shared inputs:

- `RequestTotal` (`Services/Bookings.lua:924-931`) sums the portal
  price plus the food and water prices for the booked kinds in
  the `muberEats` flag (`F`, `W`, or `FW`). The rider reads the
  listing's advertised food/water; the driver reads the request's
  `quotedEatsPrices`, falling back to its current `EatsPrice`.
- `Util.FormatGold` (`Core/Util.lua:324-329`) renders digits only:
  whole gold as an integer, fractions with two decimals. Every
  bare price appends `g` itself.
- `Util.MuberEatsIsFree` (`Core/Util.lua:342`) is the one free
  rule for an eats price: empty, zero, or unparseable reads free.
- The accept delivery callback freezes `acceptedTotal` and
  `acceptedEatsPrices` on the record (lines 1087-1088), after the
  whisper.

## Final wording

Examples use Stormwind, a 1g portal, food 2g and water 1g. A
single booked eat is named alone (`food` or `water`). Free is
said exactly once in the all-free request. The heart appears
only in the payment confirmation and the all-free request.
The brand appears only in agreement and payment, always as
`Muber ride`, never as a bracketed tag or a standalone fragment.

### 1. Request note (rider to driver)

- Paid, no eats: `Hey, a Muber ride to Stormwind, please? 1g.`
- Food and water, all paid: `Hey, a Muber ride to Stormwind, plus food and water, please? 4g.`
- Free portal: `Hey, a free Muber ride to Stormwind, please?`
- Portal paid, eats free: `Hey, a Muber ride to Stormwind, plus free food and water. 1g for the portal.`
- Everything free: `Hey, a Muber ride to Stormwind, plus food and water. All free, thank you <3`

Target is the listing's `whisperAddress` or `listing.name`. The
portal name is `ConstantsMod.PortalByCode[portalCode].name`.

### 2. Accept reply (driver to rider)

- Paid, no eats: `Hey, your Muber ride to Stormwind is confirmed, 1g. Join my party, and I will get you there.`
- Food and water, all paid: `Hey, your Muber ride to Stormwind is confirmed, plus food and water, 4g. Join my party, and I will get you there.`
- Free portal: `Hey, your free Muber ride to Stormwind is confirmed. Join my party, and I will get you there.`
- Portal paid, eats free: `Hey, your Muber ride to Stormwind is confirmed, plus free food and water, 1g. Join my party, and I will get you there.`
- Everything free: `Hey, your Muber ride to Stormwind is confirmed, plus food and water, all free. Join my party, and I will get you there.`

Target is the request's `rider`. The portal name falls back to
the raw `portalCode` when the code is unknown.

### 3. Payment confirmation (driver to rider)

- `Hey, got your 1g for Stormwind. Thank you <3 Enjoy your Muber ride and safe travels!`

The amount is the actual received delta, rendered with
`FormatGold(copper / 10000)` followed by `g`. The message names
the destination only and never splits food and water.

Matcher fix, part of this issue: `BestPaymentMatch`
(`Services/Bookings.lua:548`) currently keys on the portal price
alone, so an eats-inclusive payment above 1.5x the portal price
never confirms, a free portal with paid eats never confirms, and
paying only the portal price wrongly confirms an eats booking.
Match against the agreed total instead, keeping the 0.5x to 1.5x
band, the total-above-zero gate, and closest-match wins:

- Driver side: the frozen `acceptedTotal` snapshot on the
  incoming record.
- Rider side: the portal price plus the `quotedEatsPrices` for
  the booked kinds on the outgoing record. When a quote is
  missing for a booked kind, that kind contributes zero.
- Both `RecordPaymentReceived` and `RecordPaymentSent` use the
  same total. The rider side still sends nothing.

Decided: the whispered amount stays the actual delta and eats
stay unnamed. A full eats total reads correctly as that total
for the destination, and the band still makes an eats split
unreliable.

### 4. Decline (driver to rider, new)

- Busy: `Sorry, I'm busy right now, so Stormwind isn't possible.`
- Wrong zone: `Sorry, wrong zone for Stormwind right now.`
- No runes: `Sorry, out of Runes of Portals right now.`
- Changed mind: `Sorry, I changed my mind on Stormwind.`
- Other: `Sorry, I can't take that one right now.`

Send sites: the decline branch of `ReplyToRequest`'s delivery
callback (lines 1108-1110), keyed by the `DeclineCodeOrDefault`
result on `N` packet field 4 (`Core/Constants.lua:26-32`); and
the rune-hold auto-decline in `ExpireStaleRequests` (lines
865-872), mapped explicitly to the No runes text. That path's
wire field is the literal `No Runes of Portals`, not a
`DeclineReasons` code. The whisper fires in a delivery callback
passed to `TransportMod.SendWhisper`; the record flip stays on
`sent` as it does today.

### 5. Cancel (new, both directions)

- Rider cancels a pending request: `Sorry, I need to cancel my Stormwind request.`
- Driver cancels an accepted ride: `Sorry, I need to cancel the Stormwind portal. Apologies, and thanks for understanding.`

Send sites: the delivery callbacks of `CancelOutgoingRequest`
(`Services/Bookings.lua:741`, callback at line 745; `Pending` or
`Queued`, target is the driver) and `CancelIncomingRide`
(line 763, callback at line 779; `Accepted` only, target is the
rider). The portal name falls back to the raw `portalCode`.

## Implementation shape

- One shared agreement builder for the request and accept notes,
  taking the portal name, portal price, `muberEats`, and the
  food and water prices, rendering the templates above. Each
  call site keeps its own inputs and target as listed.
- One decline helper keyed by reason code, one cancel helper for
  the two `C` delivery callbacks.
- No wire, saved-variable, protocol-version, or debug-surface
  change. Decline and cancel add plain-chat sends only, with no
  new state, timer, or traffic kind, so no debug line is needed.
- Update the two quotes in `DESCRIPTION.md:17` to the new request
  and accept wording.
- Rewrite the header comment at `Services/Bookings.lua:25-30` to
  describe the full plain-chat set accurately, including the
  invite-failure whispers and the new sends.
- Add exact-match tests for every decided variant, plus
  food-only and water-only requests, a fractional amount, the
  payment matcher (total confirms, portal price alone does not,
  free portal with paid eats confirms on the eats total, rider
  side marks on the total, a partial delta within the band
  whispers the actual amount), all five decline reasons, both
  cancel directions, delivery-only firing, and the chat-lock
  skip.

## Other combinations

The free marker always binds to the component that is free, so
the bare total never has to be guessed. A single booked eat is
named alone, paid or free, in the same shape as the templates
above. A free portal with paid eats is never called a free ride:
`free` attaches to the portal only, and the total is the eats
price. With one eat free and the other paid, the paid eat comes
first, then `and free` plus the other eat.

- Free portal, food and water paid: request `Hey, a Muber ride to Stormwind, free portal, plus food and water, please? 3g.`; accept `Hey, your Muber ride to Stormwind is confirmed, free portal, plus food and water, 3g. Join my party, and I will get you there.`
- Free portal, food free, water paid: request `Hey, a Muber ride to Stormwind, free portal, plus water, and free food. 1g.`; accept `Hey, your Muber ride to Stormwind is confirmed, free portal, plus water, and free food, 1g. Join my party, and I will get you there.`
- Portal paid, food free, water paid: request `Hey, a Muber ride to Stormwind, plus water, and free food. 2g.`; accept `Hey, your Muber ride to Stormwind is confirmed, plus water, and free food, 2g. Join my party, and I will get you there.`
- Portal paid, food paid, water free: request `Hey, a Muber ride to Stormwind, plus food, and free water. 3g.`; accept `Hey, your Muber ride to Stormwind is confirmed, plus food, and free water, 3g. Join my party, and I will get you there.`
