# Changelog

## 0.13.0-beta.6
- Internal release: no runtime, gameplay, or UI changes. The packaged addon behaves exactly like 0.13.0-beta.5; the only code difference is the removal of the orphaned `MinimapButtonIcon` constant and its re-export (its last consumer went with the LibDBIcon path in 0.13.0-beta.4, MUB-16); the render facts it carried stay in the development knowledge.
- Development workflow only: added the muber-playtest agent skill (the in-game verification loop) and pruned the obsolete checklist rows the beta.4/beta.5 fix rounds superseded.

## 0.13.0-beta.5
- MUB-13: the minimap button's tracking ring now copies ForeverDungeonJournal's geometry verbatim (a 54x54 ring at TOPLEFT(-1, 1) on a 31x31 button), fixing the ring that sat off-centre over the portal icon in beta.4 with a black strip beside it. The hover glow and the saved per-character angle are unchanged.
- MUB-17: the main window shows exactly one close button again. The window template's duplicate X at the top right is hidden; the addon's own combat-gated close button stays.
- MUB-18: the window content now spans the full width. The Scan button moved onto the city filter row (right-aligned), the mage list, My Portals rows and separator, the request rows and the Network text all run to the right edge, and nothing overlaps in any of the three tabs.
- MUB-19: the minimap button's default position is bottom-left (default angle 225), matching the other addons' default. Characters with a saved angle keep it until `/muber minimap reset`, which then applies the new default.
- MUB-20: My Portals polish. Unlearned portal rows no longer render an offer check at all, "Start offering" is greyed out and refuses to start while no learned portal is selected, and the "Free portals (all prices 0)" label is vertically centered on its checkbox.
- MUB-21: the Find tab's connection indicator is now Blizzard's own presence circle (the friends-frame `friends-status-online` / `friends-status-offline` art, untinted) instead of a bright colored square.
- The status text colors are calmer: the "Not connected" red becomes a dusty rose and the FREE / OFFERING / Accepted greens become a soft green, everywhere they appear. The amber no-portals hint is unchanged.
- No wire, protocol or schema changes. This is a UI and layout change only.

## 0.13.0-beta.4
- MUB-16: Muber no longer relies on LibStub or LibDBIcon-1.0. The optional grouping path that handed the minimap button to another addon's LibDBIcon library is removed; Muber now always draws and drags its own button, with the centered tracking ring, the hover glow, the per-character saved angle, and a named frame that button-manager addons can list. This drops a fragile cross-addon dependency (it never engaged on the maintainer's client despite WhatsTraining bundling the library) and keeps the addon dependency-free. The minimap button looks and behaves exactly like the own-button path did before; the saved angle in `MuberDB.minimap` is unchanged.
- No wire, protocol or schema changes. This is a UI and dependency change only.

## 0.13.0-beta.3
- MUB-15: fixed a crash that stopped the main window from opening. In beta.2 the clickable "last: Xg" label on the My Portals tab was a font string carrying a click handler, and the Forever client rejects click handlers on font strings ("script type not supported by this object"). That error aborted the window build midway, so clicking the minimap button or typing /muber threw an error and the window never appeared (the Network tab was never built either). The label's visible text stays a font string and a transparent button layered over it now carries the click and the hover, so the window opens and every tab, Network included, is built.
- MUB-13: the minimap tracking border ring is now aligned. The ring art is a 64x64 canvas whose visible ring sits up-left of the centre, so beta.2's CENTER anchor pushed the ring about 9px off the icon. It is now anchored to the button's top-left corner, the placement LibDBIcon-1.0 uses, and the ring lands centred on the button.
- MUB-13: the minimap button now shows the hover glow on mouseover, the same zoom-button highlight LibDBIcon-1.0 applies, matching the other minimap-button addons.
- No wire, protocol or schema changes. Both changes are UI only: the portal-row click target and the minimap button ring and glow.

## 0.13.0-beta.2
- The main window is back to its pre-tabbed 860x600 size: the tabbed build had shrunk it to 560x440, which crowded every column. The relayout stays coherent with the taller window: the Find tab list shows more rows (viewport 176 to 280px) with the request panel shifted down, the Scan button sits at the right edge, the My Portals requests section and the Network status lines breathe wider.
- The Find tab filter row no longer overlaps: the first city icon button used to anchor at x=28, under the 40px-wide "All" button; cities now start at x=58 and clear it.
- My Portals unlearned rows are redesigned per playtest feedback: icon, city name, a separate "(unlearned)" marker (unlearned rows only), and an offer check that is active only when the portal is learned. Unlearned checks are dimmed and mouse-disabled (Forever CheckButtons have no enable/disable method, so the mouse is disabled and the check dimmed; the click guard still refuses any click and prints the guidance line), and hovering the grey name explains the missing spell, because a mouse-disabled check can never show a tooltip on Forever.
- MUB-13: the own minimap button (the path used when LibDBIcon-1.0 is not installed) now carries the classic 53x53 tracking border ring (`Interface\Minimap\MiniMap-TrackingBorder`, FileDataID 136430, the ring Blizzard's own UI uses for the queue status frame, world map and spec rings), CENTER-anchored on the button, so it matches the look LibDBIcon-1.0 gives its buttons instead of rendering bare art. The LibDBIcon path is untouched.
- MUB-12: the last whole-gold price set for a portal is now remembered (`MuberDB.lastPrices`, per character). After a reset, the grey default state offers a clickable cyan "last: Xg" next to the "default" label; clicking it re-applies the remembered price through the normal price path (validation, print, broadcast, refresh). The grey box keeps showing the default price, the default-price path records no per-portal memory, and the memory survives resets and `/reload`. Corrupt saved entries (non-number, out of range, unknown portal code) are dropped on load and fractional values floor to whole gold.
- No wire or protocol changes; one additive SavedVariables field (`MuberDB.lastPrices`, no schemaVersion bump: the version is informational and the migration is idempotent). The rest is UI: layout, the portal row interaction, and the minimap button.

## 0.13.0-beta.1
- MUB-7: the main window is now tabbed: Find a Portal, My Portals (Mages only) and Network. Each tab has an icon (map, faction portal atlas, gear), a gold selected bar, and combat-locked switching like the close button. The window always opens on Find a Portal; the My Portals tab carries a red badge counting pending portal requests. The old header (status, network, location lines, service note) and footer paragraph move into the Network tab as wrapped help text.
- MUB-8: the Find a Portal tab replaces the old mage list and destination cycler. Rows show the mage's name, zone, and one icon plus price per offered portal (FREE in green), sorted nearby-mages-first, then cheapest price, then name. A colored status dot reports the MuberNet connection and the live listing count. City filter buttons ("All" plus the own-faction portal icons) narrow the list to one destination. Selecting a row reveals destination icon buttons with prices (gold border on the choice) instead of the old cycle button; the request panel shows the latest outgoing request colored by status. An empty state points at Scan when no Mage is offering.
- MUB-9: the My Portals tab replaces the portal services grid and price section. One row per own-faction portal with an offer check (`UICheckButtonTemplate`, toggled explicitly since Forever's template is pure art), a per-portal price box (grey "default" number with a Reset button, or a white own price), and a grey "(not learned)" row without a price box for unlearned portals. A "Free portals (all prices 0)" checkbox hides the price boxes behind a green FREE label. A default price box commits on Enter or focus loss; the old Free/Paid button pair and "Set default" button are gone. The requests section is titled "Requests (N)" with the pending count. "Start offering"/"Stop offering" replaces the Go Online/Go Offline label.
- MUB-11: the LibDBIcon minimap icon is repointed from `inv_12_mage_portal` (which an in-game probe on 2026-12-19 proved the Forever client does not resolve, leaving a question mark for LibDBIcon users) to `spell_arcane_portalstormwind`, the same verified portal art the portal buttons have used since beta.4.
- No wire, protocol or schema changes. All changes are UI, the minimap icon constant, and two new service functions (`Services.ResetPrice`, `Services.ListingsForFinder`).

## 0.12.0-beta.1
- MUB-4: beacon traffic no longer rides logged-out riders. A rider who logs out is forgotten on its goodbye and skipped while in offline cooldown, so a gone rider costs at most one beacon whisper instead of one per heartbeat for up to 330 s after its last heard query. Riders still heard on the channel keep their beacon.
- MUB-5: goodbyes go only to contacts Muber has heard recently. Toggling presence off now whispers the G goodbye only to verified contacts heard within the last 30 minutes (new `GoodbyeFresh`), not every contact up to 14 days old, which provoked not-found lines from peers who had long since logged out. The channel G broadcast is unchanged.
- MUB-10: Scan no longer runs a Blizzard /who search; Muber finds Mages through MuberNet and known contacts only. WHO returned every online Mage, almost all without Muber, and Muber could only tell them apart by whispering each one, burning the shared whisper budget (the beta.9 probe storm). The WHO discovery module, its event and its state are removed; saved WHO candidates expire on their own.
- No wire, protocol or schema changes. All three changes alter only whom Muber whispers to and how it finds Mages.

## 0.11.0-beta.14
- MUB-1: fix the root cause of leaking not-found lines. Whisper attempts were stamped with the boot clock (GetTime(), seconds since client start) while the not-found correlation compared them against the epoch clock (time(), Unix seconds, ~1.8e9 larger), so the correlation window never matched: no Muber-provoked not-found line was ever hidden and the reactive back-off never ran. This was present since the first release; the beta.12/beta.13 "server latency" reading was an artifact of the mismatch, not a measurement. Whisper attempts are now stamped with the epoch clock every reader uses, and the correlation window reverts to 60s (the beta.13 widening to 180s rested on the misread latency). The test harness now models both clock origins, so a cross-clock regression fails loudly instead of passing in tests and leaking in game. No wire, protocol or state changes.

## 0.11.0-beta.13
- MUB-1: the not-found correlation window widens from 60s to 180s. Beta.12 playtest data pinned the one remaining leaked line: the not-found response arrived 60-120s after the whisper (server-side latency; the suspect-streak counter bounded it at 120s), so the 60s window had already expired the entry and the line stayed visible. 180s covers the observed tail with margin; the stale diagnostic keeps counting anything that arrives later. The beta.10 stale-boundary test moves to 190s and a new 90s regression test pins the widened window. No wire, protocol or state changes.

## 0.11.0-beta.12
- MUB-2: identity fix grounded by in-game probes. Forever's UnitName/UnitFullName/UnitNameUnmodified each return (firstname, surname) as two values, and its realm APIs return empty strings. Util.RealmName() no longer falls back to UnitFullName's second return value, which on Forever is the surname: /muber debug no longer prints "Realm identity: <surname>", and the H/G packet realm field is empty on Forever instead of carrying the surname (wire format unchanged; no receiver ever validated that field). /muber debug now also prints the real geographic identity from GetCurrentRegionName (e.g. "EU"), display-only. Util.PlayerKey() reads both UnitName return values and rejoins them, so the player key covers the full "First Last" name instead of the first name alone. No gameplay, UI, or protocol-structure changes.

## 0.11.0-beta.11
- MUB-3: Wuber-style defense-in-depth around the probe-whisper network, in three layers. Freshness gate: discovery candidates whose suggestion went stale (over 30 minutes old for WHO and legacy entries, over 2 hours for helper, seed and gossip suggestions) are no longer re-whispered, which removes the beta.9 probe-storm class where logged-out names lingered in the candidate table. Trusted contacts and directly heard peers are unaffected.
- Escalating not-found back-off: a name that keeps answering "player not found" now cools down for 5 minutes, then 30 minutes, then 60 minutes on consecutive bounces, instead of a flat 5 minutes. Any inbound traffic from the name resets the escalation, and a name quiet for a full day starts over at the short cooldown.
- Runtime calibration of the not-found correlation: if not-found lines keep arriving that match no recent Muber whisper - meaning the hiding and back-off mechanism broke silently again - Muber now notices. Three such lines in a row while probes are flowing trip a suspect flag: automatic portal scans pause for 5 minutes, a warning prints, and `/muber debug` reports the pause and the streak. Manual `/muber scan` still answers during the pause, and lines caused by your own manual whispers (no Muber probe behind them) never trip it.
- No gameplay, UI, or wire changes.

## 0.11.0-beta.10
- MUB-1: the not-found correlation fix. Beta.9 field data proved the recurring "No player named 'X' is currently playing." lines arrive as plain, readable text with the exact expected wording, yet no line ever correlated with a recent Muber whisper, so the reactive back-off and chat suppression never ran. The name extractor now tolerates UTF-8 curly quotes (in addition to ASCII quotes and no quotes at all), the correlation window widens from 20s to 60s, and the recent-whisper table cap rises from 40 to 60 entries via a named constant. The mismatch diagnostics now split the "no matching recent whisper" counter into three causes: name unreadable (unknown wording or quote characters), no whisper entry for the name, or whisper entry older than the window, so one playtest pins the remaining cause. Not-found lines caused by your own manual whispers (no Muber probe behind them) stay visible by design. No gameplay, UI, or wire changes.

## 0.11.0-beta.9
- MUB-1 investigation diagnostics: `/muber debug` and `/muber nettest` now report every `CHAT_MSG_SYSTEM` line the addon receives, not only the ones detected as secret values. New counters (system lines delivered; not-found-shaped lines with no matching recent whisper) and a 12-line ring buffer (per line: seconds ago, secret/plain verdict, short excerpt when readable) pin down why the reactive not-found back-off never fires in game: the beta.8 playtest read 0 on both secret counters while the visible lines kept arriving, which the old report could not explain. Secret values are never stored, only the verdict. The suspected-not-found counter is now also reset on login like the others, so a `/reload` cannot leave a stale value beside fresh ones. No gameplay, UI, or wire changes.

## 0.11.0-beta.8
- Internal release: no runtime, gameplay, or UI changes. The packaged addon is functionally identical to beta.7; the only code differences are comments.
- Development workflow only: added the MUB issue-ticket workflow (live issue tracker and per-issue analysis specs), retired the legacy "item N" numbering in favor of ticket ids, and tidied the steering docs and dev tooling.
- The in-game version print now reads `Loaded v0.11.0-beta.8`.

## 0.11.0-beta.7
- Muber's own minimap button is now named (`MuberMinimapButton`), so minimap-button managers that collect named frames (such as MinimapButtonButton) list it. Previously the frame was unnamed and invisible to name-based managers.
- The addon list now shows a Mage-portal icon for Muber: the TOC switches from `IconTexture` (a texture path that does not resolve on Forever, leaving the default question mark) to `IconAtlas: portalblue`, which is verified present in the client's atlas data.
- Unlearned portal buttons no longer overflow: the label is a compact grey `Name (unlearned)` instead of the long `[NOT LEARNED]` prefix. The buttons stay enabled (Forever has no `SetMotionScriptsWhileAllowed`, so a disabled button could never show a tooltip) and their tooltip now tracks the learned state; clicking an unlearned portal prints why it cannot be offered.
- Offering portal services and the requests section are now Mage-only: non-mages no longer see the "Your Portal Services" column (portal buttons, price section, requests list) and get a note explaining they can still join the network and request portals from a Mage. The Go Online tooltip is class-aware; the existing non-mage guard in `Services.SetOnline` is unchanged.
- The whisper not-found storm is now bounded addon-side: a trusted peer that never answers a probe gets at most one probe per silent episode (new `SilentProbeLimit`), then is marked offline with reason `SILENT` and a five-minute cooldown instead of being re-whispered every discovery round. Inbound MUBER traffic or rediscovery restores the peer with a fresh probe budget. On Forever the not-found line itself can arrive as an unreadable secret value the chat filter cannot suppress (the "never visible" goal stays parked), so the first line of an episode may still be visible.
- `/muber debug` now prints both secret-line counters (unreadable system chat lines seen, and lines suspected as not-found right after a Muber whisper). They previously appeared only in the network self-test report, which the beta.6 note did not make clear.

## 0.11.0-beta.6
- The minimap icon is now always 100% visible: the "not offering" alpha dimming is removed. The online state is still communicated by the button tooltip and the frame's status line.
- The main window now uses HIGH frame strata, so other addons' frames no longer cover it.
- The own minimap button now uses the LibDBIcon strata recipe (MEDIUM + level 8), escaping the LOW-strata minimap cluster that covered it half behind the compass ring. When LibDBIcon-1.0 is installed, the library's own recipe governs.
- The portal services grid now creates only the player's own-faction portals, compacted with no empty row or hole for the other faction. The price section and the requests list move up 32px so the right column stays contiguous.
- Diagnostics for the recurring "player not found" whisper lines: `/muber debug` now counts secret (unreadable) system chat lines that arrive right after a Muber whisper. Blizzard's chat-filter wrapper skips callbacks on secret arguments by design, so such lines can never be suppressed addon-side; this counter confirms whether the visible lines are engine-secret. No probing behavior changes yet - the item is parked pending the debug output.

## 0.11.0-beta.5
- The "Available Mages" list is now scrollable: rows live in a `UIPanelScrollFrameTemplate` scroll area and are created on demand, so any listing count (1, 13, 50, 100+) is reachable. The old seven-row `MaxVisibleMages` cap is removed; the scroll offset clamps automatically when the list shrinks.
- Incoming requests moved into a dedicated, titled "Requests" section with a separator line, visually distinct from the outbound services column. Accept/Decline handlers are wired per item at refresh time, so a stale row index can never fire a reply.
- The minimap button is now draggable: drag it anywhere around the minimap edge and the position is saved per character; `/muber minimap reset` restores the default spot. When the optional LibDBIcon-1.0 library is installed the button joins the other addons' minimap buttons automatically; without it Muber draws and drags its own button.
- The AddOns menu now shows a proper Mage-portal icon for Muber instead of the default question mark, and lists it under a new "Mage Services" category.
- During betas the in-game version print carries the prerelease suffix (e.g. `Loaded v0.11.0-beta.5`), so the running build can be told apart from the final release.

## 0.11.0
- Fixed the release package: the zip now contains `Muber.toc` at the root of the `Muber/` folder. The packaging script only shipped the files the TOC lists, and the TOC never lists itself, so installed copies had no TOC and the client did not list the addon at all.
- Redesigned the main window: cleaner two-column layout, a close button, and a single Go Online/Go Offline toggle replacing the separate connect controls.
- Added a mandatory minimap button using the faction Mage-portal atlas art; it opens and closes the main window, dims while offline, and is anchored to the minimap without dragging or saved coordinates.
- Portal destination buttons now show their city portal icon next to the label.
- Closing the window (via the close button or the minimap toggle) is skipped silently during combat lockdown; opening mirrors the `/muber` path.
- New module `UI/MinimapButton.lua`; `/reload` is sufficient to install this update.
- Added a static version-sync check so `Muber.toc` and `Core/Constants.lua` can no longer drift apart.

## 0.10.1
- Hide only `CHAT_MSG_SYSTEM` not-found lines that match a recent Muber addon whisper; unrelated player-generated not-found messages remain visible.
- Keep the not-found cooldown handler active regardless of chat-frame filter ordering, using a short exact-message suppression receipt.
- Keep the chat filter read-only because the client may invoke it once per chat frame.
- Added two regression tests covering filter-before-handler and handler-before-filter ordering, plus preservation of unrelated system messages.
- No new addon files were added; `/reload` is sufficient to install this update.

## 0.10.0
- Refactored peer discovery into separate verified contacts, directly heard clients, unverified candidates and actual portal providers.
- Gossip now contains only clients directly heard through valid MUBER addon-message events; WHO, gossip, helper and static seed suggestions are never treated as peers or providers.
- Added persistent whisper retry state, not-found cooldowns and silence-based offline back-off for candidates, direct clients and verified contacts.
- Added separate Muber-owned helper and seed registry formats; both are faction/ruleset/time validated, bounded to 40 entries and remain unverified candidates until they reply. No personal names or privileged seed identities are bundled.
- Added explicit display-name, canonical-key and whisper-address fields throughout discovery records.
- Every Muber client now answers channel discovery pings with H presence; only learned/enabled Mage portals produce D provider beacons.
- Fixed protocol-version bindings that previously resolved as an undefined global.
- Removed visible-chat booking fallbacks and logout-time state reads; all addon protocol messages use the shared paced outbox.
- Added Lua 5.1 compatibility checks, a forbidden-API scan and a multi-client fake-WoW regression harness.
- Fixed forced probes recreating candidates while a not-found cooldown is active.
- Removed offline or silent peers from active contact, direct-client and provider directories while retaining a bounded cooldown record.
- Graceful G departures now clear direct presence and provider listings but retain verified contacts for later rediscovery.
- Added regression coverage for the `/muber peers` slash route, event-sender identity, helper/seed trust boundaries, provider lifecycle, SavedVariables persistence and the 250-byte protocol limit.
- Fixed listen-only recovery so three consecutive hard send failures trigger cooldown even after earlier successful sends; a successful recovery probe clears it.
- New modules were added: a full game restart is required when installing this release.

## 0.9.2
- Normalised local character identity, ignored own channel and whisper echoes, and implemented `/muber peers`.
