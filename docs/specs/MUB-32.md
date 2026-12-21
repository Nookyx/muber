# MUB-32: payment confirmation whisper

Filed 2026-12-21. Status: **in implementation**.

## Requirement

When the driver's gold goes up after accepting a booking (the rider paid),
Muber should whisper the rider a confirmation: the amount received, thanks,
and a wish for a good ride and safe travels.

## Design (approved by the user on the filing turn)

- `PLAYER_MONEY` is a synchronous CurrencySystem event with no documented
  payload; Blizzard's own UI handlers read `GetMoney()` and diff against a
  cached previous value. Muber does the same: cache
  `GetMoney()` at init and after every observation, and on the event compute
  the delta.
- Positive delta: match against the most recent incoming request that is
  `Accepted` and not yet `paidAt`; mark it `paidAt` and whisper the rider
  via the existing `ChatWhisper` path (MUB-25/26): amount, thanks, good-ride
  and safe-travels wish.
- Unmatched positive delta (no pending accepted booking): local print only,
  no whisper.
- Negative delta: feed the rider's own spend stat (MUB-33) when it matches
  the most recent unpaid `Accepted` outgoing request; no wire traffic.
- The whisper is plain chat (human-readable, works with non-Muber peers),
  guarded by `InChatMessagingLockdown` skip-not-defer like MUB-25/26.
- `Muber.lua` registers `PLAYER_MONEY` (currently absent).
- Money is read through `Util.Plain` (secret-value guard, rule 7 pattern).
- No wire change.