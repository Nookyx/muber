# MUB-7: tabbed main window

Status: open. Layout decided 2026-12-18 (user): Draft A, top tabs with icon
and label. Filed 2026-12-18 from a UI review. This ticket builds the window shell and
the tabs. The tab contents are MUB-8 (Find a Portal) and MUB-9 (My Portals).
Implement MUB-7, MUB-8 and MUB-9 in that order; they can ship in one release.

## Requirement

- The main window groups its content into tabs instead of one 860x600 page.
- Tabs: "Find a Portal" (every class), "My Portals" (Mages only), "Network"
  (every class).
- Every tab shows an icon that exists on the WoW Forever client.
- The window stays playable under combat lockdown (AGENTS.md product rules).

## Current behavior (review findings)

All references are `UI/MainFrame.lua` unless stated otherwise.

- One fixed 860x600 frame (`UI:Show`, `frame:SetSize(860, 600)`) with two
  columns: "Available Mages" plus the request controls on the left, "Your
  Portal Services" plus "Requests" on the right.
- Non-mages see the right column replaced by a one-line note
  (`self.serviceNote`): half the window is empty for them.
- The header mixes end-user and debug content:
  - `self.status` shows "Portal service: NOT OFFERING" to every class,
    including non-mages who can never offer.
  - `self.network` concatenates `PresenceMod.StatusText()`,
    `TransportMod.StatusText()` and `DiscoveryMod.StatusText()` into one
    824px line ("MuberNet: joined (#5), sending enabled; outbox 0 | ... 3 WHO,
    0 gossip ..."). This is diagnostics jargon and can overflow.
  - "Network Test" (`DiagnosticsMod.Run`) and "Help" sit next to "Scan for
    Mages" as equal top-level buttons.
- `self.onlineButton` ("Go Online") is shown to non-mages. For them
  `Services.SetOnline` (`Services/PortalServices.lua`) only re-enables
  presence, which is already on by default, and prints that advertising is
  Mage-only. The button has no useful effect for a non-mage.
- A long grey footer paragraph explains network concepts at the bottom of
  every view.

## Design

### Layout (decided: Draft A)

Drafts are in `docs/specs/drafts/`: `MUB-7-draft-A-find.svg` (Find a Portal
tab) and `MUB-7-draft-A-my-portals.svg` (My Portals tab). Tabs run across the
top below the title bar; each tab shows an icon and a label. The drafts use
placeholder squares ("map", "prt", "gear", "ORG", "UC", "TB") where the real
icons go. Positions and sizes in the drafts are a guide, not pixel specs.

### Shell

- Window size 560x440, HIGH strata, movable, close button: keep the existing
  behavior and the `frame`, `closeButton` fields.
- Tab buttons are plain `CreateFrame("Button")` buttons built by one helper
  (20x20 icon texture, label FontString, a highlight texture, a "selected"
  border texture), about 150x30 each, left to right in the order Find a
  Portal, My Portals, Network. No Blizzard tab template, so there is no
  template risk on Forever.
- Each tab has one content frame (child of the main frame, same size below
  the tab strip). `UI:SelectTab(id)` shows the selected content frame and
  hides the others, updates the selected border, and calls `UI:Refresh()`.
- Combat lockdown: `UI:SelectTab` returns without changes when
  `UtilMod.CanMutateUI()` is false, exactly like the close button handler in
  `UI:Show`. Switching tabs in combat is ignored silently.
- Tab ids: `"find"`, `"portals"`, `"network"`. `self.tabs[id]` holds
  `{ button, content }`. `self.activeTab` holds the id.
- The "My Portals" tab and its content are built only for Mages (class
  cannot change during a session; keep the existing build-time branch on
  `UtilMod.IsMage()`).
- The "My Portals" tab shows a red count badge when
  `#ServicesMod.PendingIncoming() > 0`, updated in `UI:Refresh()`.
- The window always opens on "Find a Portal" (user decision 2026-12-18): the
  last tab is not remembered, and pending requests do not switch a Mage to
  "My Portals". The badge is the only hint. No saved-variable change.
- `UI:Refresh()` refreshes the minimap button first (keep the existing
  pcall), then only the active tab's content. MUB-8 and MUB-9 define the
  per-tab refresh functions. Every Services mutator already calls
  `UI:Refresh()`, so no new wiring is needed.

### Network tab

- One line each: `PresenceMod.StatusText()`, `TransportMod.StatusText()`,
  `DiscoveryMod.StatusText()` (moved out of the header).
- Buttons: "Network Test" (`DiagnosticsMod.Run()`), "Help"
  (`NS.Mod("Core.Commands").Help()`).
- The current footer paragraph moves here as wrapped grey help text, without
  the WHO sentence (MUB-10 removes WHO; if MUB-10 lands first the sentence is
  already gone).
- Removed from the header: `self.status`, `self.network`, `self.location`,
  the header "Scan for Mages", "Network Test" and "Help" buttons, and the
  footer. "Scan" moves to the Find tab (MUB-8). `self.onlineButton` moves to
  the My Portals tab (MUB-9) and no longer exists for non-mages.

### Tab icons

Verified on Forever (shipped and seen in playtests):

- Atlas `mageportalalliance` / `mageportalhorde` (minimap button,
  `Constants.MinimapIcons`) and atlas `portalblue` (TOC `IconAtlas`).
- City portal file icons `Interface\Icons\spell_arcane_portal<city>`
  (`Constants.Portals[].icon`, shown on the portal buttons since beta.4).

Proposed tab icons:

| Tab | Icon | Verified |
| --- | --- | --- |
| Find a Portal | `Interface\Icons\INV_Misc_Map_01` | no |
| My Portals | atlas `mageportalalliance` or `mageportalhorde` by `UtilMod.Faction()` | yes |
| Network | `Interface\Icons\INV_Misc_Gear_01` | no |

Fallback for an icon that fails the check: atlas `portalblue`. The check is
an in-game step for the maintainer before release, with the chat commands in
`VERIFICATION.md` section "Icon checks". Record the results in
`KNOWLEDGE.md`. Icon paths and atlas names go into `Core/Constants.lua` as a
named table (for example `NS.TabIcons`), not as literals in
`UI/MainFrame.lua`.

## Test plan

Keep tests short (`tests/ui_test.lua`, harness helpers only):

- A Mage gets three tabs, a non-mage gets two (no "portals" tab).
- Clicking a tab button shows its content and hides the others.
- During combat lockdown (`SetInCombatLockdownForTests(true)`) a tab click
  changes nothing.
- The My Portals badge shows the pending request count.
- Update the existing tests that read removed header fields
  (`status`, `network`, `location`, `serviceNote`); the "online toggle" and
  "non-mages get no offering column" tests move to MUB-9.

## Gates

- `lua5.1 tools/check.lua` and `lua5.1 tests/run.lua` (Lua 5.1 is not
  installed on the maintainer machine; run them in a disposable Docker
  container).
- `CHANGELOG.md` entry under the next version heading.
- `VERIFICATION.md`: add a tab check (open each tab, switch in and out of
  combat, icons render, no question-mark icons).

## Open questions

- `KNOWLEDGE.md` says the TOC `IconTexture` path `inv_12_mage_portal` did not
  resolve, while the comment on `Constants.MinimapButtonIcon` says the same
  file is present (it is the icon LibDBIcon users see). The maintainer
  believes the file does not exist; the `VERIFICATION.md` icon checks
  settle it. If it is missing, file a follow-up for the LibDBIcon icon. It
  does not block this ticket because the tab icons avoid that file.
