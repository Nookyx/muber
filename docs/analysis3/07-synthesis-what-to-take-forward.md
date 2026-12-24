# 07 - Synthesis: ranked, rated master work list

## Management summary

This document supersedes the batch roadmap in the previous
revision. It is a single ranked table, one row per
implementable item, with code evidence, a recommendation,
ratings, a proof requirement, and dependencies. Work it
top to bottom; every row that is not marked proof-only can
be filed as its own MUB ticket, citing the source analysis
in the ticket body and never reusing the source `B`/`F`
numbers, which collide between the two sets.

Three things changed in this iteration, on purpose:

1. **Themes are now, not later, and the draft layout is
   the target.** The maintainer decided: palette token
   layer plus a Settings dropdown with selectable
   built-in themes, no custom textures, built-in
   Blizzard textures and atlases only, all rendering
   the updated Find layout from
   `docs/analysis2/img/02-proposed-find.png`. That is
   rank 6, after the safety work and before the redesign
   that implements the draft (rank 16). See `04`.
2. **Combat lockdown was audited against the code, not
   assumed.** One confirmed protected-action defect (the
   auto-invite), one Blizzard-frame mutation on every
   refresh (`HideChannel`), and a structural-mutation gap
   in the refresh path. See `08`. The `AGENTS.md`
   description of `UI/MainFrame.lua` is stale and is
   itself a work item.
3. **Every load-bearing claim is grounded in `file:line`
   evidence re-verified this pass.** Where a claim was not
   re-verified, the row says so and rates confidence
   accordingly. Prior analysis3 errors found by grounding
   are corrected in place (the Find-tab cell pitch in
   `03`).

The ranking rule is: blockers first (protected actions,
Blizzard-frame mutation, refresh in combat), then
reliability defects by impact times confidence, then the
user-decided theme work, then features. Impact and
confidence are 1 to 5. Impact 5 blocks playability or
data integrity; impact 3 is a real defect a player can
hit but can work around; impact 1 is cosmetic. Confidence
5 is probe-verified or code-verified at an exact line;
confidence 4 is a code-verified mechanism whose in-game
behaviour is unproven; confidence 3 is likely; confidence
2 is reported but not re-verified. Effort is S, M, L or
XL. Proof is O for offline harness, 1 for single-client
in-game, 2 for two-client in-game, D for docs only.

The headline, unchanged from the first pass: take almost
everything from both sets. The bug lists barely overlap,
so the union is 12 substantive defects plus a hardening
bundle. The process diagnosis agrees; only the remedies
differed, and this list takes analysis1's
batch-by-proof-shape over analysis2's release-skipping
tier (rank 22).

## Master list

| Rank | ID | Item | Evidence (file:line) | Recommendation | I | C | Effort | Proof | Depends | Source |
| --- | --- | --- | --- | --- | --- | --- | --- | --- | --- | --- |
| 1 | W-01 | Auto-invite in combat | `Services/PortalServices.lua:178-184` calls `C_PartyInfo.InviteUnit` in `pcall` with no lockdown check; called from `ReplyToRequest` at `:771`; unconditional print at `:763`. | Gate on `InCombatLockdown()`; defer keyed by customer to a new `PLAYER_REGEN_ENABLED` after-combat queue (create the queue here, `Core/Util.lua`); word the print on the return value. | 5 | 5 | M | O, 1 | none | analysis B8 |
| 2 | W-02 | `HideChannel` mutates Blizzard chat frames on every refresh | `Core/Net/Transport.lua:96-107` loops `ChatFrameN` and calls `ChatFrame_RemoveChannel` / `ChatFrameUtil.RemoveChannel`; called from `CheckChannel` at `:202-204`; reached via `RefreshSettings` (`UI/SettingsTab.lua:245`) to `Transport.StatusText()` at `Transport.lua:636-637` to `CheckChannel(false)`. Sibling `KeepAfterGameChannels` is gated at `:151-154`. | Gate `HideChannel` on `InCombatLockdown()` exactly like the sibling, and remove the `CheckChannel` side effect from `StatusText()` so a status line is a pure read; let the maintenance ticker and channel events drive `CheckChannel`. | 5 | 4 | S | O, 1 | none | analysis3 08 (new) |
| 3 | W-03 | Refresh coalescing, combat-aware | `UI:Refresh()` at `UI/MainFrame.lua:141-172` calls every built tab; 41 `UI:Refresh()` call sites; `RefreshFind` creates rows on demand at `UI/FindTab.lua:632-638` and resizes the scroll child at `:728`; `RefreshStats` re-anchors with `ClearAllPoints`/`SetPoint` at `UI/StatsTab.lua:193-194`; reachable from `CHAT_MSG_ADDON` and the 5s ticker (`Muber.lua:22-48`). | Mark dirty, flush once per frame or 0.2s, keep every-built-tab semantics. In combat, flush text and colors only; defer row creation, scroll-child resize, pool re-anchoring and `SetEnabled` through the W-01 after-combat queue. Decide `UI:Show()` creation gating (`UI/MainFrame.lua:176-292`) from the W-14 proof, then record the decision in one place. | 5 | 5 | M | O, 1 | W-01 | analysis B5 |
| 4 | W-04 | Hard-fail counter and `TargetOffline` handling | `HardFailure` at `Core/Net/Transport.lua:375-388`: lifetime `hardFails`, trips `cantSend` at 3, reset only by a successful send; `SendRaw` fallthrough at `:468-469` sends every unhandled result code to `HardFailure` (only 5 and 7 exempt); `FlushQueue` drops the whole queue at `:544-547`; `Enqueue` resets `probeAt` at `:592`. | Sliding window: 3 failures in 60 seconds. Exempt result 12 (`TargetOffline`). On `cantSend`, drop only priority 3 background traffic, never priority 1 bookings or priority 2 presence/beacons. Set `probeAt` on send attempt only. Add harness send-result coverage for codes 0 to 12 in the same ticket. | 5 | 5 | M | O | none | analysis2 B2, B3 |
| 5 | W-05 | Enqueue success treated as delivery | `Beacons.SendBeacon` sets `lastBeaconSignature` and `lastBeaconAt` unconditionally at `Core/Net/Beacons.lua:148-150`, even when both sends return false; `SendRaw` whisper stamp at `Core/Net/Transport.lua:435-436` runs before the `pcall` at `:436`; `Presence.Announce` advances `lastHelloAt` on enqueue success at `Core/Net/Presence.lua:50-56`. | Fix `SendBeacon` freshness first (only on an accepted route). Then add delivery callbacks in `Transport` so accept, review, probe and hello state advance on actual `SendRaw` success. Move the whisper stamp to the accepted-result branch. | 4 | 4 | M | O | W-04 | analysis2 B6, analysis B4 |
| 6 | W-06 | Theme token layer and selectable-themes dropdown | No theme module exists; gold centralized at `Core/Constants.lua:232-239` but roughly 64 inline color literals across `UI/*.lua`; dropdown pattern proven at `UI/SettingsTab.lua:161-241`; settings sanitized against known lists at `Core/Database.lua:71-81`. | New `Core/Theme.lua` (TOC after `Constants`, before `Util`) with Classic tokens equal to today's literals, then Midnight, Warm Tavern and High Contrast as data. Replace inline literals. Settings dropdown cloned from the sound popup; persist `MuberDB.settings.theme`, sanitized with Classic fallback. Palette tokens only (color and alpha); all four themes render the draft layout from W-16. Card panel fills, hairlines and selected borders are theme tokens so the draft cards repaint on theme switch. No custom textures; Blizzard textures and atlases only. | 4 | 5 | M | O, 1 | none | analysis2 Option A, analysis1 T1, T3 |
| 7 | W-07 | Layout tokens and golden-geometry tests | Geometry is file-local literals, e.g. `UI/FindTab.lua:34-55` (pitch, viewport, column x and widths); `UI/FindTab.lua` and `UI/PortalsTab.lua` test files exceed the 900-line warning. | Centralize shared geometry into tokens with zero visual change, tokenizing today's geometry first; move shell invariants (window size, tab strip span, 6px header gap) into two small golden-geometry test files and convert the rest to behaviour tests. W-16 then changes geometry through these tokens to reach the draft layout, so the draft geometry lands as token values, not hand-positioned literals. | 3 | 5 | M | O | none | analysis1 U2, analysis2 R2 |
| 8 | W-08 | Auto-join bypassed by ordinary channel events | `Transport.OnChannelEvent()` at `Core/Net/Transport.lua:733-738` calls `CheckChannel(true)` unconditionally; every other automatic join site gates on `AutoJoinEnabled()` (`Transport.lua:332, 609`; `Muber.lua:40, 66`). | Gate `OnChannelEvent` on `AutoJoinEnabled()`. Keep explicit `Reconnect()` ungated. | 3 | 5 | S | O | none | analysis2 B1 |
| 9 | W-09 | Heartbeat rider cap starves alphabetically-late riders | `SendToRiders` at `Core/Net/Beacons.lua:108-132` sorts rider names and sends to the first `min(#names, 24)`, no rotation; same cap governs the `X` offline path via `SendOffline` at `:155-160`. | Rotating cursor over the sorted list, or recency sort. Do not stop rider heartbeats (analysis2's proposal); the channel `D` reaches channel members but the offline signal would be lost too. | 3 | 5 | S | O | none | analysis B2 |
| 10 | W-10 | Incoming requests unthrottled, sender price trusted | `HandleIncomingRequest` at `Services/PortalServices.lua:251-294`: no rate limit, only `FindIncoming` dedupe at `:238-244`; price from `UtilMod.ClampGold(fields[4], 0)` with no comparison to the advertised price; comment at `:280-281` calls the advertised price informational. | Per-sender cooldown mirroring the query quiet, and show both claimed and advertised prices on the request row (reject below advertised only after W-18 usual-price memory exists, so friend requests are not rejected). | 4 | 5 | M | O, 2 | none | analysis2 B5, F2 |
| 11 | W-11 | Whisper listings expire for requests at 150s, visible for 660s | `Services.RequestPortal` at `Services/PortalServices.lua:693` uses `ConstantsMod.ListingTTL` only; `PruneListings` at `:828-835` uses the via-dependent `WhisperListingTTL` for whisper-acquired listings. | One `ListingTTLFor(listing)` helper used by `RequestPortal`, `PruneListings` and the `ListingsForFinder` filter. | 3 | 5 | S | O | none | analysis2 B4 |
| 12 | W-12 | Payment heuristic credits any gold gain | `RecordPaymentReceived` at `Services/PortalServices.lua:335-347` takes the first `Accepted` incoming request without `paidAt` and credits whatever positive `GetMoney()` delta occurred; `RecordPaymentSent` at `:351-360` mirrors it. | Only consider deltas within 50% to 150% of the agreed price, preferring the best-matching booking. Do not drop the heuristic: it backs the shipped payment confirmation whisper; a maintainer decision is needed before removing it. | 3 | 4 | S | O | none | analysis2 B7 |
| 13 | W-13 | One-line lockdown consistency fixes | `UI/PortalsTab.lua:531` calls `entry.check:SetEnabled` ungated while the comment at `:524-529` claims it always applies, contradicting the gated `:450`; `UI/MinimapButton.lua:146` calls `self.button:Show()` ungated while the `Hide()` at `:142` and `Ensure()` at `:145` are gated. | Gate both, matching their neighbours. Ten-minute change; do it any time, before W-14 so the proof session tests the fixed code. | 2 | 5 | S | O | none | analysis2 L8, analysis3 08 |
| 14 | W-14 | In-game combat proof session | Join and leave are unguarded at `Core/Net/Transport.lua:229-235` and `:268-278`; `UI:Show()` creation at `UI/MainFrame.lua:176-292` is ungated; `Widgets.SetControlTooltip` calls `SetOwner` at `UI/Widgets.lua:28-32`; `InstallFilters` retries on the ticker at `Muber.lua:37`. | Single-client combat pass with `taintLog` on: join and leave MuberNet in combat, open the window in combat, hover tooltips in combat. Record each result in `docs/VERIFICATION.md` and fix the stale `AGENTS.md` description of `UI/MainFrame.lua` and `Core/Net/Transport.lua` deferrals. | 3 | 3 | S | 1 | W-01, W-02, W-03, W-13 | analysis3 08 |
| 15 | W-15 | Module splits (pure moves) | `Core/Net/Transport.lua` and `Services/PortalServices.lua` are the only production files over 700 lines and are already split by comment banners. | Extract `Core/Net/Channel.lua` (join, leave, filters, slot swaps) from Transport and `Services/Bookings.lua` (incoming, outgoing, payment, reviews) from PortalServices. Pure moves only, gates green before and after, no behaviour change. | 2 | 5 | M | O | W-04, W-05 | analysis2 R5 |
| 16 | W-16 | Implement the draft Find layout (`docs/analysis2/img/02-proposed-find.png`) on pooled rows and token geometry | `UI/FindTab.lua:34-55`: viewport 340 shows 11 rows at pitch 30; note column 430 wide at x 566; portal cells 20px at pitch 62 (not 34 at 46, which is the request-panel destination buttons at `FindTab.lua:75`); request box top at -454 (`FindTab.lua:82`), so selection sends the eye 340px down. Draft target: `docs/analysis2/03-ui-improvement.md:85-111` (ASCII sketch) and `:113-147` (changes). | Implement the draft exactly: search/sort/Scan row, City plus Price filter row, "Here now" / "Elsewhere" headers with counts, 60-pixel two-line cards, sticky bottom request bar with the rate row, keyboard navigation, pooled rows, layout tokens from W-07, palette tokens from W-06. `ListingsForFinder` (`Services/PortalServices.lua:855-885`) already sorts zone-first then price-first, so grouping is a render of existing order. Acceptance is the draft geometry against the W-07 golden tests, not a freehand approximation. Keep the current tab behind a switch for one beta if the maintainer wants a conservative rollout. | 4 | 4 | L | O, 1 | W-03, W-06, W-07 | analysis2 03 |
| 17 | W-17 | Local feature batch (no wire change) | `Services.RequestPortal` inserts into `MuberDB.outgoing` at `Services/PortalServices.lua:715-718` (history source); `ReplyToRequest` at `:730-777` is the per-request accept loop batch accept reuses; `NS.State.listings` carries per-city prices for the market benchmark. | Market price benchmark in the request box; batch accept (after W-01); ride history in Statistics; "on Muber now" directory from `NS.State.presence`; distinct sounds per event; same-zone-only filter toggle. | 3 | 4 | M | O, 1 | W-01 | analysis F1, F2, F3, F4, F5, F6 |
| 18 | W-18 | Trust batch | `Services.PortalPrice` exists at `Services/PortalServices.lua:55`; `HandleIncomingRequest` at `:251-294` trusts the sender price (see W-10). | Usual price per customer (`MuberDB.customerPrices`, capped), implemented with W-10's price-match so friend requests are not rejected; favorites-first mode and rating filter in Find; per-day Stats bucket with the W-17 history list. | 3 | 4 | M | O, 2 | W-10, W-16 | analysis2 F4, F5, F6 |
| 19 | W-19 | Ride count in the rating beacon (field 12) | `Beacons.BuildBeacon` writes rating as field 11 (`Core/Net/Beacons.lua:100-106`); `Protocol.Unpack` rejects versions above `ConstantsMod.ProtocolVersion` at `Core/Protocol.lua:42`, so an additive field on the current version is ignored by older clients. | Add beacon field 12 carrying `reviewsReceived`. Additive, no protocol-version bump. Display in the W-16 cards and Favorites. | 3 | 4 | M | O, 2 | W-16 | analysis2 F3 |
| 20 | W-20 | Away state and request-again (optional) | No packet kind exists for an away state; the instance pause at `Core/Net/Transport.lua:311-340` covers only instances. | "Back in 5 minutes" as a note preset plus sort deprioritization (no new packet kind); "Request again" reusing the last successful driver and portal. Only if playtests ask after W-16 and W-17 land. | 2 | 3 | M | O, 2 | W-16 | analysis2 F7, F8 |
| 21 | W-21 | Hardening bundle | Jitter re-rolled every tick at `Core/Net/Presence.lua:153-155` and `Core/Net/Beacons.lua:233`; dead condition `now - lastOfflineAt > 10` at `Beacons.lua:237-238` (`lastOfflineAt` initialized to 0 at `:27`, epoch clock); `Presence.Receive` treats missing field 7 as active at `Presence.lua:106`; `Protocol.Unpack` truncates over-long packets at `Core/Protocol.lua:37`; accept print at `Services/PortalServices.lua:763`. | Draw `nextDue` once in both ticks; delete the dead outer condition; validate field counts per kind; return nil when the packet exceeds 250 bytes; branch the accept print on the invite return. Latent items L2, L5, L6, L9 (faction default, surname dash-join, request-table sanitization, stale comments) were not re-verified this pass: verify, then fix or drop. | 2 | 4 | M | O | none | analysis2 B8, L3, L4, L9; analysis B6, B9 |
| 22 | W-22 | Process changes | Tracker held 13 of 14 live tickets "implemented, awaiting confirmation" at analysis2's write time; `VERIFICATION.md` was 471 lines. | Batch verification by proof shape (single-client UI, two-client, negative tests), not by ticket. Enforce tracker-only rows for copy, single-constant and comment changes. Write explicit process tiers into `AGENTS.md`: Tier 1 (layout, copy, color, geometry) gets behaviour tests or none, both gates, a changelog line, one playtest line, and batches into the next release; Tier 2 (wire, saved variables, network, behaviour) keeps the full process. No tier skips the release. | 4 | 5 | S | D | none | analysis1 R1, R3; analysis2 R4 (amended) |

## Rejected or deferred (do not file)

| Proposal | Verdict | Reason (grounded) |
| --- | --- | --- |
| Periodic channel ping, "ceiling is a few dozen users" | Reject the model | `PingChannel` has one caller, `Beacons.OnChannelJoined` at `Core/Net/Beacons.lua:222-225`, with `force=true`. Channel queries produce a join burst, not a steady stream. |
| Stop rider heartbeats entirely | Reject | `SendToRiders` is the only `D` path to players who have left the channel; the `X` offline signal rides the same cap. Rotation (W-09) fixes the fairness defect without losing the signal. |
| Three themes before the token layer proves out | Superseded by decision | The maintainer decided tokens plus dropdown now (W-06). The zero-visual-change proof is kept as step 1 inside W-06, not as a separate gate. |
| Release-skipping Tier 1 | Reject | Releases are tag-triggered and the publisher cockpit is the `muber-release` skill; a change that skips the release does not ship, it accumulates invisibly. |
| Faction-accent themes | Defer | Horde red would sit next to the `cc7777` disconnected state at `UI/FindTab.lua:605`. Revisit only if a user asks. |
| Custom textures, custom XML templates, window background texture | Reject for this pass | Maintainer decision: built-in Blizzard textures and atlases only. |
| Automated casting, automated payment enforcement, cross-faction or cross-realm discovery, shared driver database | Reject | Casting and payment stay manual (AGENTS hard rules); portals are faction-locked and Forever has no realms; network access is forbidden. |
| D beacon over 250 bytes; coalesce priority fragility; trailing tilde empty field; "+N more" red; outbox overflow under 24-rider heartbeats | Closed, do not re-chase | Retracted or measured non-defects in analysis1 and respected by both later passes. |
| Analysis1 "no wire change" as a permanent rule | Reject as a rule, keep as sequencing | Field 12 (W-19) is additive and ignored by older clients; it is sequenced after the redesign it feeds, not banned. |

## How to work a row

1. File one MUB ticket per row, or one ticket per row group
   only when the rows share a file and a proof session
   (W-04 and W-05 share `Core/Net/Transport.lua` and the
   send-result harness coverage; W-13 is a two-line change
   that can ride any ticket).
2. Cite the source analysis in the ticket body, namespaced
   (`analysis B5`, `analysis2 B3`), and cite the
   `file:line` evidence from this table. Do not cite this
   table as evidence; cite the code.
3. Write the failing test first for bug rows (W-01 to W-05,
   W-08 to W-12, W-21). The harness already supports
   arbitrary `sendResult` values (`tests/harness_client.lua:387-388`);
   no existing test sets 12, so W-04 needs a new one.
4. Keep the gates green after every row:
   `lua5.1 tools/check.lua` and `lua5.1 tests/run.lua`.
   Current baseline: 238 passed, 0 failed.
5. Close a row only after its proof column is satisfied:
   O rows close on green gates; 1 and 2 rows need the
   in-game session recorded in `docs/VERIFICATION.md`.
   Combat rows (W-01, W-02, W-03, W-13, W-14) are not
   closable on harness evidence alone, because the
   harness fakes `InCombatLockdown` rather than proving
   Forever blocks the call.
