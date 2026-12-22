-- Main window and minimap button tests: tab shell, the Find a Portal and
-- My Portals tabs, control behavior, combat gating, icons, and the
-- two-client request flow through the UI.
local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 } -- Portal: SW, IF, DN

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

-- Own-faction portals in Constants order (Alliance: SW, IF, DN).
local function ownPortals(client)
    local result = {}
    for _, portal in ipairs(client.env.Muber.Portals) do
        if portal.faction == client.env.Muber.Util.Faction() then result[#result + 1] = portal end
    end
    return result
end

-- Inject listings directly (the beacon path is covered by the network
-- tests), replacing any previous injections so each scenario starts clean;
-- each needs a fresh `seen` so TTL pruning keeps them.
local function injectListings(client, listings)
    local NS = client.env.Muber
    local Util = NS.Util
    NS.State.listings = {}
    for _, listing in ipairs(listings) do
        local entry = {}
        for key, value in pairs(listing) do entry[key] = value end
        entry.name = listing.name
        entry.zone = listing.zone or "Stormwind City"
        entry.seen = Util.Now()
        NS.State.listings[Util.NameKey(listing.name)] = entry
    end
end

local function injectRequest(db, customer, portalCode, price)
    db.incoming[#db.incoming + 1] = {
        customer = customer, portalCode = portalCode, price = price or 0,
        status = "New", created = 0,
    }
end

-- ---------------------------------------------------------------------------
-- Tab shell (MUB-7)
-- ---------------------------------------------------------------------------

T.test("mages get five tabs and non-mages get four, with no offering side", function()
    -- The My Portals tab is built only for Mages: class cannot change during
    -- a session, so this stays a build-time branch. The Stats tab (MUB-33)
    -- and the Favorites tab (MUB-45) exist for everyone: riders track
    -- requests, spend and favorite drivers too.
    local world = T.newWorld()
    local mage = world:addClient("M", { spells = ALLIANCE_MAGE_SPELLS })
    local grunt = world:addClient("G", { class = "Warrior" })
    T.settle(world)

    local mageUI = openWindow(mage)
    T.eq(#mageUI.tabOrder, 5, "mage tab strip has five tabs")
    T.ok(mageUI.tabs.find and mageUI.tabs.favorites and mageUI.tabs.portals
        and mageUI.tabs.network and mageUI.tabs.stats,
        "find, favorites, portals, network and stats tabs all exist")
    T.ok(mageUI.onlineButton, "the offering toggle lives on the My Portals tab")

    local gruntUI = openWindow(grunt)
    T.eq(#gruntUI.tabOrder, 4, "non-mage tab strip has four tabs")
    T.ok(gruntUI.tabs.stats, "the Stats tab exists for non-mages too")
    T.ok(gruntUI.tabs.favorites, "the Favorites tab exists for non-mages too")
    T.eq(gruntUI.tabs.portals, nil, "no My Portals tab for a non-mage")
    T.eq(gruntUI.onlineButton, nil, "no offering toggle for a non-mage")
    T.eq(#gruntUI.portalRows, 0, "no portal rows for a non-mage")
    T.eq(#gruntUI.requestRows, 0, "no request rows for a non-mage")
    T.eq(gruntUI.requestsTitle, nil, "no Requests title for a non-mage")
    T.eq(gruntUI.requestSeparator, nil, "no request separator for a non-mage")
    T.ok(gruntUI.mageScroll, "the mage list survives for everyone")
    T.ok(gruntUI.requestButton, "the Request Portal button survives for everyone")
    T.eq(#gruntUI.destButtons, 3, "destination buttons survive for everyone")

    -- Selecting the missing tab is a silent no-op.
    gruntUI:SelectTab("portals")
    T.eq(gruntUI.activeTab, "find", "SelectTab on a missing tab changes nothing")

    -- The non-mage SetOnline guard still prints its message.
    grunt.env.Muber.Services.SetOnline(true)
    T.eq(grunt.env.MuberDB.online, false, "a non-mage cannot turn advertising on")
    local guardMessage = false
    for _, text in ipairs(world:visibleTexts("G")) do
        if text:find("Portal advertising is Mage-only", 1, true) then guardMessage = true end
    end
    T.ok(guardMessage, "the SetOnline non-mage message prints")
    T.clean(world)
end)

T.test("MUB-38: the strip orders Statistics before Network and the tab is renamed", function()
    local world = T.newWorld()
    local mage = world:addClient("M", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(mage)

    -- The swap (user request 2026-12-21): Statistics takes the slot
    -- Network used to hold and Network moves to the end. MUB-45 inserted
    -- Favorites between Find and My Portals, shifting both one slot right;
    -- Statistics still sits immediately before Network.
    T.eq(ui.tabOrder[1], "find", "Find stays first")
    T.eq(ui.tabOrder[2], "favorites", "Favorites sits second (MUB-45)")
    T.eq(ui.tabOrder[3], "portals", "My Portals sits third")
    T.eq(ui.tabOrder[4], "stats", "Statistics sits before Network")
    T.eq(ui.tabOrder[5], "network", "Network sits last")
    T.eq(ui.tabs.stats.button.label, "Statistics", "the tab reads Statistics, not Stats")

    -- The tab id stays "stats": selection and refresh dispatch are id-based,
    -- so the swap needs no dispatch change.
    ui:SelectTab("stats")
    T.eq(ui.activeTab, "stats", "the Statistics tab still selects by its id")
    T.ok(ui.tabs.stats.content.shown, "the Statistics content shows")
    T.clean(world)
end)

T.test("MUB-46: the tab strip fills the content width with even tabs", function()
    -- CONTENT_WIDTH is 1252 and TAB_GAP 6, so the even share is
    -- floor((1252 - (count-1)*6)/count): 245 for the mage's five tabs, 308
    -- for the non-mage's four. Every tab (and its highlight and selection
    -- bar) takes that width, left-aligned from CONTENT_LEFT 14, so the strip
    -- spans the content whether the My Portals tab exists or not.
    local world = T.newWorld()
    local mage = world:addClient("M", { spells = ALLIANCE_MAGE_SPELLS })
    local grunt = world:addClient("G", { class = "Warrior" })
    T.settle(world)

    local function checkStrip(ui, count, expectedWidth)
        T.eq(#ui.tabOrder, count, "the strip carries the expected tab count")
        for index, id in ipairs(ui.tabOrder) do
            local entry = ui.tabs[id]
            T.eq(entry.button.width, expectedWidth, id .. " tab takes the even share")
            T.eq(entry.button.highlight.width, expectedWidth, id .. " highlight matches")
            T.eq(entry.selectedBar.width, expectedWidth, id .. " selection bar matches")
            -- The layout pass clears the provisional anchor, so exactly one
            -- point remains: TOPLEFT at the even slot x = 14 + (i-1)*(w+gap).
            T.eq(#entry.button.points, 1, id .. " has a single anchor after layout")
            local x = entry.button.points[1][4]
            T.eq(x, 14 + (index - 1) * (expectedWidth + 6), id .. " sits at its even slot")
        end
    end

    checkStrip(openWindow(mage), 5, 245)
    checkStrip(openWindow(grunt), 4, 308)
    T.clean(world)
end)

T.test("clicking a tab shows its content and hides the others", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)

    -- The window always opens on Find (user decision 2026-12-18).
    T.eq(ui.activeTab, "find", "the window opens on the Find tab")
    T.ok(ui.tabs.find.content.shown, "Find content visible")
    T.ok(not ui.tabs.portals.content.shown, "My Portals content hidden")
    T.ok(not ui.tabs.network.content.shown, "Network content hidden")
    T.ok(ui.tabs.find.selectedBar.shown, "Find tab shows its selected bar")

    ui.tabs.network.button:RunScript("OnClick")
    T.eq(ui.activeTab, "network", "click selects the Network tab")
    T.ok(ui.tabs.network.content.shown, "Network content visible")
    T.ok(not ui.tabs.find.content.shown, "Find content hidden")
    T.ok(not ui.tabs.find.selectedBar.shown, "Find selected bar hidden")
    T.ok(ui.tabs.network.selectedBar.shown, "Network selected bar shown")

    ui.tabs.portals.button:RunScript("OnClick")
    T.eq(ui.activeTab, "portals", "click selects the My Portals tab")
    T.ok(ui.tabs.portals.content.shown, "My Portals content visible")

    -- Reopening the window returns to Find.
    ui.frame:Hide()
    openWindow(client)
    T.eq(ui.activeTab, "find", "reopen returns to the Find tab")
    T.clean(world)
end)

T.test("combat lockdown blocks tab switches silently", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)

    client.env.SetInCombatLockdownForTests(true)
    ui.tabs.network.button:RunScript("OnClick")
    T.eq(ui.activeTab, "find", "tab switch blocked during lockdown")
    T.ok(ui.tabs.find.content.shown, "Find content stays visible")
    T.ok(not ui.tabs.network.content.shown, "Network content stays hidden")

    client.env.SetInCombatLockdownForTests(false)
    ui.tabs.network.button:RunScript("OnClick")
    T.eq(ui.activeTab, "network", "tab switch resumes out of combat")
    T.clean(world)
end)

T.test("MUB-29: Network tab toggle leaves and rejoins MuberNet", function()
    -- Beta.8 playtest: leaving and re-joining the network was slash-command
    -- only. The Network tab gets one toggle button mirroring /muber disconnect
    -- and /muber connect: leave goes silent and stops offering, rejoin
    -- restores presence but not offering (the My Portals toggle owns that).
    -- Before the fix ui.networkButton does not exist.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local NS = client.env.Muber
    NS.Services.SetOnline(true)
    T.eq(client.env.MuberDB.online, true, "the mage starts offering")

    local ui = openWindow(client)
    ui.tabs.network.button:RunScript("OnClick")
    local button = ui.networkButton
    T.ok(button, "the Network tab has a network toggle button")
    T.eq(button.text, "Leave MuberNet", "on the network the button offers to leave")
    button:RunScript("OnEnter")
    local tip = client.env.GameTooltip.text or ""
    T.ok(tip:find("Leave MuberNet", 1, true), "the connected tooltip explains leaving")
    T.ok(tip:find("offering", 1, true), "the tooltip explains the offering split")

    button:RunScript("OnClick")
    T.ok(not NS.Transport.OnNetwork(), "the button leaves MuberNet")
    T.eq(client.env.MuberDB.online, false, "leaving stops portal offering")
    T.eq(button.text, "Rejoin MuberNet", "off the network the button offers to rejoin")
    button:RunScript("OnEnter")
    tip = client.env.GameTooltip.text or ""
    T.ok(tip:find("Rejoin MuberNet", 1, true), "the disconnected tooltip explains rejoining")

    -- The 5s maintenance ticker must not silently re-join while disconnected.
    T.settle(world)
    T.ok(not NS.Transport.OnNetwork(), "the ticker does not re-join after the button leave")

    button:RunScript("OnClick")
    T.ok(NS.Transport.OnNetwork(), "the button rejoins MuberNet")
    T.eq(button.text, "Leave MuberNet", "the label flips back after rejoining")
    T.eq(client.env.MuberDB.online, false, "rejoining does not restart offering; that stays on My Portals")
    T.clean(world)
end)

T.test("MUB-52: the window is 1280x720 and content fits inside", function()
    -- The 860x600 window crowded every column once the favorites list and the
    -- request box arrived; the resize batch (MUB-52) moves to an exact
    -- 1280x720 and redistributes the columns inside it.
    local world = T.newWorld()
    local mage = world:addClient("M", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(mage)

    T.eq(ui.frame.width, 1280, "window width")
    T.eq(ui.frame.height, 720, "window height")
    T.eq(ui.tabs.find.content.width, 1252, "content width")
    T.eq(ui.tabs.find.content.height, 644, "content height")
end)

T.test("the window content spans the full width", function()
    -- MUB-18, beta.4 playtest: the old window underused its width. Every
    -- Find list element ended short of the Scan column, and the My Portals
    -- separator, the request rows and the Network text ended at that same
    -- short boundary. The content now reaches x=1240 (a 12px right margin
    -- inside the 1252px content frame) and Scan shares the city filter row,
    -- right-aligned (user suggestion 2026-12-21).
    local world = T.newWorld()
    local mage = world:addClient("M", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(mage)

    -- Scan: same row as the city filters, right-aligned to the right margin.
    local all = ui.filterButtons[1]
    local scan = ui.scanButton
    T.ok(scan, "the Scan button handle is kept for the refresh path")
    T.eq(scan.points[1][1], "TOPLEFT", "Scan anchors to the content")
    T.eq(scan.points[1][2], ui.tabs.find.content, "Scan anchors to the Find content")
    T.eq(scan.points[1][5], -36, "Scan sits on the filter row")
    T.eq(scan.points[1][5], all.button.points[1][5], "Scan shares the All button's row")
    T.eq(scan.width, 76, "Scan width")
    T.eq(scan.points[1][4] + scan.width, 1240, "Scan's right edge reaches the right margin")

    -- Status row (MUB batch task 5): the dot is drawn at the atlas's native
    -- 19x19 and the text uses GameFontNormal at the My Portals label's y,
    -- spanning from after the dot to the x=1240 right margin (37 + 1203).
    T.eq(ui.statusDot.width, 19, "the status dot is the native 19px circle")
    T.eq(ui.statusDot.height, 19, "the status dot is square")
    T.eq(ui.statusText.width, 1203, "the status text spans to the right margin")
    T.eq(ui.statusText.points[1][4] + ui.statusText.width, 1240, "the status text reaches the right margin")
    T.eq(ui.statusText.points[1][5], -6, "the status text shares the My Portals label's row")
    T.eq(ui.statusText.fontObject, "GameFontNormal", "the status text uses the larger font")

    -- Find list: the scroll area, the rows and the columns reach the margin.
    T.eq(ui.mageScroll.width, 1228, "the mage list spans the content width")
    injectListings(mage, { { name = "Thankfulday", prices = { SW = 0, IF = 20, DN = 50 } } })
    ui:Refresh()
    local row = ui.mageRows[1]
    T.eq(row.width, 1228, "the mage row spans the content width")
    T.eq(row.nameText.width, 290, "the name column widened with the resize")
    T.eq(row.zoneText.points[1][4], 306, "the zone column starts after the wider name")
    T.eq(row.zoneText.width, 180, "the zone column widened with the resize")
    T.eq(row.cells[3].icon.points[1][4], 796, "the third portal cell reaches toward the right edge")

    -- My Portals: the request separator spans the content width.
    T.eq(ui.requestSeparator.width, 1228, "the request separator spans the content width")

    -- Request rows: the label widens and Accept/Decline shift right, inside
    -- the row.
    injectRequest(mage.env.MuberDB, "Test B", "SW", 5)
    ui:Refresh()
    local requestRow = ui.requestRows[1]
    T.eq(requestRow.label.width, 1052, "the request label widens with the row")
    T.eq(requestRow.accept.points[1][4], 1060, "Accept shifted right")
    T.eq(requestRow.decline.points[1][4], 1138, "Decline shifted right")
    T.eq(requestRow.decline.points[1][4] + requestRow.decline.width, 1222,
        "Decline stays inside the row")

    -- Network: the status lines span the content width.
    T.eq(ui.networkLines[1].width, 1228, "the network status lines span the content width")

    T.clean(world)
end)

T.test("filter buttons never overlap: All sits at x=12 and the first city at x=58", function()
    -- Each city anchors to the content at 58 + (slot - 1) * 30, clearing
    -- All's right edge at x=52.
    local world = T.newWorld()
    local mage = world:addClient("M", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(mage)
    local NS = mage.env.Muber
    local factionCount = 0
    for _, portal in ipairs(NS.Portals) do
        if portal.faction == NS.Util.Faction() then factionCount = factionCount + 1 end
    end

    local all = ui.filterButtons[1]
    T.eq(all.button.points[1][1], "TOPLEFT", "All anchors to the content top-left")
    T.eq(all.button.points[1][2], ui.tabs.find.content, "All anchors to the Find content")
    T.eq(all.button.points[1][4], 12, "All x offset")
    T.eq(all.button.width, 40, "All is 40px wide")
    T.eq(#ui.filterButtons, 1 + factionCount, "All plus the faction portals")
    for index = 2, #ui.filterButtons do
        local f = ui.filterButtons[index]
        T.eq(f.button.points[1][1], "TOPLEFT", "city filters anchor to the content")
        T.eq(f.button.points[1][2], ui.tabs.find.content, "anchored to the Find content")
        T.eq(f.button.points[1][4], 58 + (index - 2) * 30, "city " .. (index - 1) .. " x offset")
    end
    T.ok(ui.filterButtons[2].button.points[1][4] >= all.button.points[1][4] + all.button.width,
        "the first city clears the All button")
end)

T.test("the My Portals tab carries a red badge with the pending request count", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    local badge = ui.tabs.portals.badge
    T.ok(badge, "the badge exists")
    T.ok(not badge.shown, "no badge with zero pending requests")

    injectRequest(client.env.MuberDB, "Test B", "SW", 5)
    ui:Refresh()
    T.ok(badge.shown, "badge appears with a pending request")
    T.eq(tostring(badge.text), "1", "badge counts one pending request")

    injectRequest(client.env.MuberDB, "Test C", "IF", 0)
    ui:Refresh()
    T.eq(tostring(badge.text), "2", "badge counts two pending requests")

    -- Answering one drops the count back. (The accept flow itself is
    -- covered end-to-end by the two-client round-trip test; here we only
    -- need the DB state to change.)
    local pending = client.env.Muber.Services.PendingIncoming()
    pending[1].status = "Accepted"
    ui:Refresh()
    T.eq(tostring(badge.text), "1", "badge drops after one request is answered")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- Main window basics
-- ---------------------------------------------------------------------------

T.test("close button hides the window but not during combat lockdown", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    T.ok(ui.frame:IsShown(), "window open")

    client.env.SetInCombatLockdownForTests(true)
    ui.closeButton:RunScript("OnClick")
    T.ok(ui.frame:IsShown(), "close is blocked during lockdown")
    client.env.SetInCombatLockdownForTests(false)
    ui.closeButton:RunScript("OnClick")
    T.ok(not ui.frame:IsShown(), "close works out of combat")
    T.clean(world)
end)

T.test("the window shows the template's close button, not a duplicate", function()
    -- MUB-17 (beta.7): the addon wires the template's own CloseButton
    -- (UIPanelCloseButtonDefaultAnchors, sized and anchored by its own
    -- OnLoad mixin) with a combat-gated OnClick, and leaves the
    -- template-provided anchors and art alone.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    T.ok(ui.frame.CloseButton, "the template ships a CloseButton")
    T.ok(ui.frame.CloseButton:IsShown(), "the template's close button is shown, not hidden")
    T.eq(ui.closeButton, ui.frame.CloseButton,
        "the addon wires the template's button instead of drawing its own")
    T.clean(world)
end)

T.test("main frame sits above other addon frames (DIALOG strata)", function()
    -- Beta.5 playtest: other addons covered the Muber frame because
    -- it inherited the default MEDIUM strata. The resize batch (MUB-53)
    -- raises it one more step: DIALOG puts it above addon frames that also
    -- climbed to HIGH, below only Blizzard's FULLSCREEN and TOOLTIP layers.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    T.eq(ui.frame.strata, "DIALOG", "main frame uses DIALOG strata")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- Find a Portal tab (MUB-8)
-- ---------------------------------------------------------------------------

-- MUB-31: the addon speaks one role vocabulary: drivers offer portals,
-- riders request and use them. "Mage" stays for class facts and branding.
T.test("the Find tab shows an empty state until a driver is offering", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    T.ok(ui.emptyState.shown, "empty state visible with no listings")
    T.ok(ui.emptyState.text:find("No Drivers are offering portals right now", 1, true),
        "empty state explains the Scan fallback")
    T.ok(ui.selectedInfo.text:find("Select a Driver above to request a portal.", 1, true),
        "the no-selection hint uses the driver wording (MUB-31): " .. ui.selectedInfo.text)

    injectListings(client, { { name = "Test A", prices = { SW = 5 } } })
    ui:Refresh()
    T.ok(not ui.emptyState.shown, "empty state hides once a driver is listed")
    T.ok(ui.mageRows[1].shown, "the listing gets a row")
    T.clean(world)
end)

T.test("listing rows show name, zone, portal icons and prices", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    injectListings(client, {
        { name = "Test A", zone = "Thunder Bluff", prices = { SW = 5, IF = 0 } },
    })
    ui:Refresh()
    local row = ui.mageRows[1]
    T.ok(row.nameText.text:find("Test A", 1, true), "row names the mage")
    T.eq(row.zoneText.text, "Thunder Bluff", "row shows the mage's zone")

    -- SW = 5g, IF = FREE, DN not offered.
    T.ok(row.cells[1].icon.shown, "first portal cell visible")
    T.eq(row.cells[1].icon.texture, client.env.Muber.PortalByCode.SW.icon, "SW icon shown")
    T.ok(row.cells[1].price.text:find("5g", 1, true), "SW price shown")
    T.ok(row.cells[2].price.text:find("FREE", 1, true), "a 0 price renders as FREE")
    T.ok(row.cells[2].price.text:find("78c778", 1, true), "the FREE price uses the soft green")
    T.ok(not row.cells[3].icon.shown, "unoffered portals leave no cell")
    T.clean(world)
end)

T.test("selecting a row shows the gold border and the destination buttons", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    injectListings(client, {
        { name = "Test A", prices = { SW = 5, IF = 3 } },
    })
    ui:Refresh()
    local row = ui.mageRows[1]
    row:RunScript("OnClick")
    T.eq(ui.selectedMage, "Test A", "click selects the mage")
    T.ok(row.border.parts[1].shown, "selected row shows its gold border")
    T.ok(ui.destButtons[1].button.shown, "first destination button visible")
    T.eq(ui.destButtons[1].portalCode, "SW", "first destination is SW")
    T.ok(ui.destButtons[1].border.parts[1].shown, "selected destination shows its gold border")
    T.eq(ui.selectedPortal, "SW", "the filter-less selection lands on the first portal")
    T.ok(ui.selectedInfo.text:find("Test A", 1, true), "selection label names the mage")

    -- Clicking the second destination button switches the selection.
    ui.destButtons[2].button:RunScript("OnClick")
    T.eq(ui.selectedPortal, "IF", "destination button selects its portal")
    T.ok(not ui.destButtons[1].border.parts[1].shown, "first border hides")
    T.ok(ui.destButtons[2].border.parts[1].shown, "second border shows")

    -- The request button sends with the destination; MUB-23 removed the tip
    -- rider, so the request carries the listing's IF price (3).
    ui.requestButton:RunScript("OnClick")
    T.eq(#client.env.MuberDB.outgoing, 1, "an outgoing request was recorded")
    T.eq(client.env.MuberDB.outgoing[1].portalCode, "IF", "the request carries the chosen destination")
    T.eq(client.env.MuberDB.outgoing[1].price, 3, "the request carries the listed price")
    T.ok(ui.outgoingInfo.text:find("Latest request", 1, true), "the latest-request line updates")
    T.ok(ui.outgoingInfo.text:find("Ironforge", 1, true), "the line names the destination")
    T.ok(ui.outgoingInfo.text:find("Pending", 1, true), "the line shows the pending status")

    -- beta.5 color round: the outgoing request status follows the calm
    -- palette (soft green accepted, dusty rose declined).
    client.env.MuberDB.outgoing[1].status = "Accepted"
    ui:Refresh()
    T.ok(ui.outgoingInfo.text:find("78c778", 1, true), "Accepted shows the soft green status")
    client.env.MuberDB.outgoing[1].status = "Declined"
    ui:Refresh()
    T.ok(ui.outgoingInfo.text:find("cc7777", 1, true), "Declined shows the dusty rose status")
    T.clean(world)
end)

-- MUB-27: the request button must not be actionable without an offering mage
-- selected. Beta.8 playtest feedback. MUB-30 (beta.10 playtest): the disabled
-- state relies on the native disabled grey-out, the extra SetAlpha dimming is
-- gone. SetEnabled is lockdown-sensitive so it applies only outside combat,
-- and the OnClick guard stays as defense.
T.test("MUB-27: the Request Portal button disables without a selection", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    -- No listing and no selection: the button is not actionable.
    T.eq(ui.requestButton.enabled, false, "Request Portal starts disabled with no selection")
    T.ok(ui.requestButton.alpha == nil or ui.requestButton.alpha == 1,
        "the disabled button keeps the native grey-out, no alpha dimming (MUB-30)")
    ui.requestButton:RunScript("OnClick")
    T.eq(#client.env.MuberDB.outgoing, 0, "the disabled button refuses the click as defense")

    -- A selection brings it back to life.
    injectListings(client, { { name = "Test A", prices = { SW = 5 } } })
    ui:Refresh()
    ui.mageRows[1]:RunScript("OnClick")
    T.eq(ui.requestButton.enabled, true, "Request Portal enables once a mage and portal are selected")
    ui.requestButton:RunScript("OnClick")
    T.eq(#client.env.MuberDB.outgoing, 1, "the enabled button sends the request")
    T.clean(world)
end)

T.test("an expired or filtered-out selection clears itself", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    local NS = client.env.Muber

    injectListings(client, { { name = "Test A", prices = { SW = 5, IF = 3 } } })
    ui:Refresh()
    ui.mageRows[1]:RunScript("OnClick")
    T.eq(ui.selectedMage, "Test A", "selection made")

    -- The listing expires: the selection must clear on the next refresh.
    local key = NS.Util.NameKey("Test A")
    NS.State.listings[key].seen = NS.Util.Now() - (NS.Constants.ListingTTL + 1)
    ui:Refresh()
    T.eq(ui.selectedMage, nil, "expired selection clears")
    T.eq(ui.selectedPortal, nil, "expired destination clears")
    -- MUB-27: the button follows the selection back down.
    T.eq(ui.requestButton.enabled, false, "the request button disables again with the selection")

    -- Fresh listing, select again, then hide it behind the filter.
    NS.State.listings[key].seen = NS.Util.Now()
    ui:Refresh()
    ui.mageRows[1]:RunScript("OnClick")
    T.eq(ui.selectedMage, "Test A", "selection restored")
    ui.filterButtons[2].button:RunScript("OnClick") -- SW filter; listing offers SW, stays
    T.eq(ui.selectedPortal, "SW", "SW filter keeps the SW selection")
    ui.filterButtons[3].button:RunScript("OnClick") -- IF filter... listing offers IF too
    T.eq(ui.selectedPortal, "IF", "IF filter keeps the IF selection")

    -- A listing that does not offer the filter city loses its selection.
    NS.State.listings[key].prices = { SW = 5 }
    ui.filterButtons[3].button:RunScript("OnClick") -- IF filter, no longer offered
    T.eq(ui.selectedMage, nil, "selection clears when the filter hides the portal")
    T.eq(ui.findFilter, "IF", "the filter itself stays selected")
    T.clean(world)
end)

T.test("the destination filter narrows the list and preselects the city", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    injectListings(client, {
        { name = "SW Mage", prices = { SW = 5 } },
        { name = "IF Mage", prices = { IF = 3 } },
    })
    ui:Refresh()
    T.ok(ui.mageRows[1].shown and ui.mageRows[2].shown, "both mages listed with no filter")
    T.ok(ui.filterButtons[1].border.parts[1].shown, "\"All\" starts selected")

    -- The SW city filter keeps only the SW mage and marks its button.
    ui.filterButtons[2].button:RunScript("OnClick") -- SW
    T.eq(ui.findFilter, "SW", "the SW filter is active")
    T.ok(ui.mageRows[1].shown, "the SW mage is listed")
    T.ok(not ui.mageRows[2].shown, "the IF mage is filtered out")
    T.ok(ui.filterButtons[2].border.parts[1].shown, "the SW filter button shows its border")
    T.ok(not ui.filterButtons[1].border.parts[1].shown, "\"All\" border hides")

    -- Back to All: both rows return and the selection border moves back.
    ui.filterButtons[1].button:RunScript("OnClick")
    T.eq(ui.findFilter, nil, "the filter clears")
    T.ok(ui.mageRows[2].shown, "both mages listed again")
    T.ok(ui.filterButtons[1].border.parts[1].shown, "\"All\" is selected again")
    T.clean(world)
end)

T.test("the status line reports the network state and listing count", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    local connected = client.env.Muber.Transport.OnNetwork()
    if connected then
        T.ok(ui.statusText.text:find("Connected to MuberNet", 1, true),
            "connected status shown: " .. tostring(ui.statusText.text))
        T.ok(ui.statusText.text:find("0 Drivers offering", 1, true), "listing count starts at zero")
        -- The online text carries the same green the My Portals offering
        -- state uses, so both tabs colour a live service identically.
        T.ok(ui.statusText.text:find("78c778", 1, true),
            "the online text uses the offering green: " .. tostring(ui.statusText.text))
        injectListings(client, { { name = "Test A", prices = { SW = 5 } } })
        ui:Refresh()
        T.ok(ui.statusText.text:find("1 Drivers offering", 1, true), "listing count follows the list")
    else
        T.ok(ui.statusText.text:find("Not connected", 1, true), "disconnected status shown")
    end
    -- MUB-21, beta.4 playtest: the indicator was a neon SetColorTexture
    -- square; it is now Blizzard's own presence circle from the friends
    -- frame, used untinted (the soft colors are baked into the art), same
    -- as Blizzard_SocialUIShared/SocialUIUtil.lua's presence map.
    local expectedAtlas = connected and "friends-status-online" or "friends-status-offline"
    T.eq(ui.statusDot.atlas, expectedAtlas, "the indicator is the Blizzard presence circle")
    T.ok(not ui.statusDot.colorTexture, "the indicator is not tinted with a raw color")

    -- beta.5 color round: force the offline state (the harness client is
    -- always joined to MuberNet) and pin the calmer text palette: dusty
    -- rose, not the neon ffff5555.
    for index, entry in ipairs(client.channelList) do
        if entry[2] == client.env.Muber.NetworkChannel then client.channelList[index] = nil end
    end
    ui:Refresh()
    T.ok(ui.statusText.text:find("cc7777", 1, true),
        "the offline text uses the dusty rose: " .. tostring(ui.statusText.text))
    T.ok(not ui.statusText.text:find("ff5555", 1, true), "the offline text is not neon")
    T.eq(ui.statusDot.atlas, "friends-status-offline", "the offline indicator is the presence circle")
    T.clean(world)
end)

T.test("the status dot is vertically centred on the status text", function()
    -- The 19px circle anchored TOPLEFT at a hand-computed offset read low
    -- against GameFontNormal in game: the offset assumed a taller line than
    -- the font has. Anchoring the dot's RIGHT edge to the text's LEFT edge
    -- midpoint (the label's vertical centre) keeps the circle centred on the
    -- text at any font height, and keeps the old horizontal span: the dot's
    -- right edge sits 6px left of the text.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    local point = ui.statusDot.points[1]
    T.eq(point[1], "RIGHT", "the dot anchors by its right edge")
    T.eq(point[2], ui.statusText, "the dot anchors to the status text itself")
    T.eq(point[3], "LEFT", "the text's LEFT edge midpoint is the label's vertical centre")
    T.eq(point[4], -6, "the dot keeps its 6px gap to the text")
    T.eq(point[5], 0, "the dot shares the text's vertical centre")
    T.eq(ui.statusDot:GetNumPoints(), 1, "the dot carries exactly one anchor")
    T.clean(world)
end)

T.test("a failing minimap refresh cannot take down the panel refresh", function()
    -- UI:Refresh() pcall-wraps the minimap refresh, so one
    -- widget's failure can never abort the tab refreshes again (the beta.4
    -- single-point-of-failure pattern).
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    injectListings(client, { { name = "Test A", prices = { SW = 5 } } })
    ui:Refresh()

    local minimap = client.env.Muber.MinimapButton
    local original = minimap.Refresh
    minimap.Refresh = function() error("simulated widget failure") end
    local ok = pcall(function() ui:Refresh() end)
    minimap.Refresh = original
    T.ok(ok, "UI:Refresh survives a broken minimap widget")
    -- RefreshFind ran to completion after the pcall: the listing row is
    -- populated and the empty state resolved.
    T.ok(ui.mageRows[1].shown, "the listing row still updates")
    T.ok(not ui.emptyState.shown, "the empty state still resolves")
    T.clean(world)
end)

T.test("mage rows list peers and a request round-trips through the window", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)
    mage.env.Muber.Services.SetOnline(true)
    T.settle(world)

    -- The customer opens the window and sees the mage listed.
    local ui = openWindow(customer)
    local row = ui.mageRows[1]
    T.ok(row.shown, "mage row visible")
    T.ok(row.nameText.text:find("Test A", 1, true), "row names the mage")

    -- Select the mage and request Stormwind. MUB-23: no offer box anymore;
    -- the request carries the mage's advertised SW price (the default, 1g).
    row:RunScript("OnClick")
    T.eq(ui.selectedMage, "Test A")
    T.eq(ui.selectedPortal, "SW")
    ui.requestButton:RunScript("OnClick")
    T.settle(world)
    T.eq(#mage.env.MuberDB.incoming, 1, "mage received the request")

    -- The mage opens the window: the request waits on the My Portals tab.
    local mageUI = openWindow(mage)
    T.ok(mageUI.tabs.portals.badge.shown, "the badge hints at the pending request")
    mageUI:SelectTab("portals")
    local requestRow = mageUI.requestRows[1]
    T.ok(requestRow.shown, "request row visible")
    T.ok(requestRow.label.text:find("Test B", 1, true), "request row names the customer")
    T.ok(requestRow.label.text:find("Stormwind", 1, true), "request row names the destination")
    T.ok(requestRow.label.text:find("1g", 1, true), "request row shows the advertised price")
    requestRow.accept:RunScript("OnClick")
    T.settle(world)
    T.eq(customer.env.MuberDB.outgoing[1].status, "Accepted")
    T.clean(world)
end)

T.test("mage list scales past the old seven-row cap through the scroll area", function()
    -- Any listing count must be reachable. With
    -- the old fixed pool of MaxVisibleMages rows the 8th listing had no row
    -- at all, so this test fails before the scroll-area fix.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    -- ROW_PITCH and VIEWPORT mirror the Find tab geometry in UI/MainFrame
    -- (LIST_VIEWPORT grew 176 -> 280 with the 860x600 window, then 280 -> 262
    -- with the MUB-36 note line, then 262 -> 340 with the MUB-52 resize).
    local ROW_PITCH, VIEWPORT = 30, 340
    local function manyNames(count)
        local list = {}
        for index = 1, count do list[#list + 1] = { name = "Mage" .. index, prices = { SW = 5 } } end
        return list
    end
    local function rangeFor(count)
        local range = count * ROW_PITCH - VIEWPORT
        return range > 0 and range or 0
    end

    -- The fails-before case: the 8th listing.
    injectListings(client, manyNames(8))
    ui:Refresh()
    local eighth = ui.mageRows[8]
    T.ok(eighth, "the 8th listing gets a row (the old seven-row cap hid it)")
    T.ok(eighth.shown, "the 8th row is visible")
    T.ok(eighth.nameText.text:find("Mage8", 1, true), "the 8th row names its mage")
    T.ok(ui.mageScroll, "the mage list lives in a scroll frame")
    T.ok(ui.mageScroll.mouseWheelEnabled, "wheel dispatch is enabled once at creation")
    T.eq(ui.mageScrollChild.height, 8 * ROW_PITCH, "scroll child spans every row")
    T.eq(ui.mageScroll:GetVerticalScrollRange(), rangeFor(8), "range is child minus viewport")

    -- One wheel notch scrolls by half the bar height, clamped to the range.
    ui.mageScroll:RunScript("OnMouseWheel", -1)
    T.eq(ui.mageScroll:GetVerticalScroll(), rangeFor(8), "one notch reaches the bottom of an 8-row list")

    -- 50 listings: every row exists and is shown; the offset spans the range.
    injectListings(client, manyNames(50))
    ui:Refresh()
    T.ok(ui.mageRows[50] and ui.mageRows[50].shown, "row 50 exists and is shown")
    T.eq(ui.mageScrollChild.height, 50 * ROW_PITCH, "child spans 50 rows")
    T.eq(ui.mageScroll:GetVerticalScrollRange(), rangeFor(50), "range covers 50 rows")
    local guard = 0
    while ui.mageScroll:GetVerticalScroll() < ui.mageScroll:GetVerticalScrollRange() and guard < 200 do
        ui.mageScroll:RunScript("OnMouseWheel", -1)
        guard = guard + 1
    end
    T.eq(ui.mageScroll:GetVerticalScroll(), ui.mageScroll:GetVerticalScrollRange(), "wheel reaches the last row")
    ui.mageScroll:RunScript("OnMouseWheel", 1)
    T.ok(ui.mageScroll:GetVerticalScroll() < ui.mageScroll:GetVerticalScrollRange(), "wheel up scrolls back")

    -- Shrink: the offset clamps to the new range and spare rows hide.
    injectListings(client, manyNames(3))
    ui:Refresh()
    T.eq(ui.mageScroll:GetVerticalScroll(), 0, "offset clamps to zero when the list shrinks")
    T.eq(ui.mageScroll:GetVerticalScrollRange(), 0, "three rows fit without scrolling")
    T.ok(ui.mageRows[4] and not ui.mageRows[4].shown, "spare row 4 stays pooled but hidden")

    -- 1 and 120 listings (the spec's 1 and 100+ cases).
    injectListings(client, manyNames(1))
    ui:Refresh()
    T.ok(ui.mageRows[1].shown and ui.mageRows[1].nameText.text:find("Mage1", 1, true), "single listing renders")
    injectListings(client, manyNames(120))
    ui:Refresh()
    T.ok(ui.mageRows[120] and ui.mageRows[120].shown, "row 120 exists and is shown")
    T.eq(ui.mageScroll:GetVerticalScrollRange(), rangeFor(120), "range covers 120 rows")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- My Portals tab (MUB-9)
-- ---------------------------------------------------------------------------

T.test("the offering toggle flips the service state and its label", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    T.eq(ui.onlineButton.text, "Start offering")
    T.ok(ui.onlineButton.enabled, "Start offering is live while portals are learned and selected")
    T.ok(ui.portalStateLabel.text:find("NOT OFFERING", 1, true), "state label starts NOT OFFERING")
    T.ok(ui.portalStateLabel.text:find("cc7777", 1, true),
        "NOT OFFERING uses the dusty rose: " .. ui.portalStateLabel.text)
    ui.onlineButton:RunScript("OnClick")
    T.eq(client.env.MuberDB.online, true)
    T.eq(ui.onlineButton.text, "Stop offering")
    T.ok(ui.portalStateLabel.text:find("OFFERING", 1, true) and not ui.portalStateLabel.text:find("NOT", 1, true),
        "state label switches to OFFERING: " .. ui.portalStateLabel.text)
    T.ok(ui.portalStateLabel.text:find("78c778", 1, true), "OFFERING uses the soft green")
    ui.onlineButton:RunScript("OnClick")
    T.eq(client.env.MuberDB.online, false)
    T.eq(ui.onlineButton.text, "Start offering")
    T.clean(world)
end)

T.test("the state label hints at learned portals when none are known", function()
    local world = T.newWorld()
    local client = world:addClient("Solo") -- no portal spells at all
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    T.ok(ui.portalStateLabel.text:find("check a learned portal below", 1, true),
        "the no-learned-portals hint shows: " .. ui.portalStateLabel.text)
    -- MUB-20: with nothing learned and nothing selected there is nothing to
    -- offer, so the button disables; MUB-30: the native disabled grey-out is
    -- the only disabled cue. The OnClick guard stays as defense on top.
    T.eq(ui.onlineButton.enabled, false, "Start offering is disabled with nothing to offer")
    T.ok(ui.onlineButton.alpha == nil or ui.onlineButton.alpha == 1,
        "the disabled button keeps the native grey-out, no alpha dimming (MUB-30)")
    ui.onlineButton:RunScript("OnClick")
    T.eq(client.env.MuberDB.online, false, "the disabled button refuses the click as defense")
    T.eq(ui.onlineButton.text, "Start offering", "the refused click leaves the label alone")
    T.clean(world)
end)

T.test("portal rows carry icons, offer checks and explain unlearned portals", function()
    -- Forever's UICheckButtonTemplate is pure art: no OnClick script and no
    -- auto-toggle. Production computes the next state from MuberDB and the
    -- refresh re-syncs the widget. Unlearned rows show a grey name plus a
    -- separate "(unlearned)" marker and hide the price box; the check stays
    -- visible but disabled (native grey-out, per Button:SetEnabled which
    -- CheckButton inherits); SetDestination still refuses a stray click as
    -- defense. The name label carries the hover explanation.
    local world = T.newWorld()
    local learner = world:addClient("Learner", { spells = { 10059 } }) -- only Stormwind
    T.settle(world)
    local ui = openWindow(learner)
    ui:SelectTab("portals")

    local own = ownPortals(learner)
    T.eq(#ui.portalRows, #own, "one row per own-faction destination")
    for index, portal in ipairs(own) do
        local row = ui.portalRows[index]
        T.eq(row.portal.code, portal.code, "row " .. index .. " is " .. portal.code)
        T.eq(row.icon.texture, portal.icon, portal.code .. " row shows its icon")
        T.ok(row.nameLabel.text:find(portal.name, 1, true), portal.code .. " row names the portal")
        T.ok(row.unlearnedLabel, portal.code .. " row has an unlearned marker")
    end

    -- Stormwind is learned and enabled by default; Ironforge is not.
    local sw, ironforge = ui.portalRows[1], ui.portalRows[2]
    T.ok(sw.check:GetChecked(), "learned portal check starts checked")
    T.ok(sw.priceEdit.shown, "learned portal shows its price box")
    T.ok(sw.check.shown, "learned check is visible")
    T.ok(sw.check:IsEnabled(), "learned check is enabled")
    T.ok(not sw.unlearnedLabel.shown, "learned row hides the unlearned marker")

    T.ok(ironforge.unlearnedLabel.shown, "unlearned row shows the marker")
    T.ok(ironforge.unlearnedLabel.text:find("(unlearned)", 1, true), "the marker reads (unlearned)")
    T.ok(not ironforge.priceEdit.shown, "unlearned portal hides its price box")
    T.ok(ironforge.check.shown, "unlearned check stays visible")
    T.ok(not ironforge.check:IsEnabled(), "unlearned check is disabled, not hidden")

    ironforge.nameLabel:RunScript("OnEnter")
    local tip = learner.env.GameTooltip.text or ""
    T.ok(tip:find("haven't learned", 1, true), "unlearned name tooltip explains the missing spell")

    -- The click guard stays as defense even though the disabled check
    -- cannot be clicked in-game; a stray script call is still refused.
    ironforge.check:RunScript("OnClick")
    local guidance = false
    for _, text in ipairs(world:visibleTexts("Learner")) do
        if text:find("You haven't learned Portal: Ironforge", 1, true) then guidance = true end
    end
    T.ok(guidance, "click prints the SetDestination guidance")
    T.ok(not ironforge.check:GetChecked(), "the refused click leaves the check unchecked")

    -- Learn Ironforge mid-session and refresh: marker, check enabled state
    -- and tooltip switch.
    learner.env.LearnSpellForTests(11416)
    ui:Refresh()
    T.ok(not ironforge.unlearnedLabel.shown, "learned row drops the marker")
    T.ok(ironforge.check.shown, "check is visible")
    T.ok(ironforge.check:IsEnabled(), "learned check is enabled again")
    ironforge.nameLabel:RunScript("OnEnter")
    tip = learner.env.GameTooltip.text or ""
    T.ok(tip:find("Toggle", 1, true), "learned tooltip explains the toggle")
    T.ok(not tip:find("haven't learned", 1, true), "learned tooltip no longer claims the spell is missing")

    -- Toggling the offer check writes the DB and stays in sync on refresh.
    sw.check:RunScript("OnClick")
    T.eq(learner.env.MuberDB.destinations.SW, false, "unchecking clears the destination")
    T.ok(not sw.check:GetChecked(), "the check reflects the DB")
    sw.check:RunScript("OnClick")
    T.eq(learner.env.MuberDB.destinations.SW, true, "rechecking enables the destination")
    T.ok(sw.check:GetChecked(), "the check reflects the DB again")
    T.clean(world)
end)

T.test("horde portal rows are compact: three own-faction rows, no holes", function()
    local world = T.newWorld()
    local horde = world:addClient("H", { faction = "Horde" })
    T.settle(world)
    local ui = openWindow(horde)
    ui:SelectTab("portals")

    T.eq(#ui.portalRows, 3, "only own-faction portals get rows")
    local names = {}
    for index, row in ipairs(ui.portalRows) do
        names[#names + 1] = row.portal.code
    end
    local text = table.concat(names, "|")
    T.ok(text:find("ORG", 1, true), "Orgrimmar row present")
    T.ok(text:find("UC", 1, true), "Undercity row present")
    T.ok(text:find("TB", 1, true), "Thunder Bluff row present")
    T.ok(not text:find("SW", 1, true), "no Alliance portal row")
    T.clean(world)
end)

T.test("price boxes show the default state, own prices and the reset path", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")
    local sw = ui.portalRows[1]

    -- The row carries no Reset button and no last-price affordance (MUB-40):
    -- the box prefills the effective price, typing saves it, and emptying
    -- the box is the one reset path.
    T.eq(sw.resetButton, nil, "the row carries no Reset button")
    T.eq(sw.lastLabel, nil, "the row carries no last-price label")
    T.eq(sw.lastLabelButton, nil, "the row carries no last-price click target")

    -- Default state: grey number, grey "default" label.
    T.eq(client.env.MuberDB.prices.SW, nil, "no own price starts")
    T.eq(sw.priceEdit:GetText(), "1", "the box prefills the effective price")
    T.eq(sw.priceEdit.textColor[1], 0.55, "default price renders grey")
    T.ok(sw.defaultLabel.shown, "the default label shows")

    -- The tooltip explains the empty-box path (the Reset button is gone).
    sw.priceEdit:RunScript("OnEnter")
    local tip = client.env.GameTooltip.text or ""
    T.ok(tip:find("Leave empty to use the default price", 1, true),
        "the tooltip explains the empty-box reset path")

    -- Commit a new price on focus loss (Enter releases focus, which fires
    -- OnEditFocusLost, so one commit path covers both).
    sw.priceEdit:SetText("7")
    sw.priceEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberDB.prices.SW, 7, "the edit commits on focus loss")
    T.eq(sw.priceEdit.textColor[1], 1, "own price renders white")
    T.ok(not sw.defaultLabel.shown, "the default label hides")

    -- An empty box means "back to default": the only reset path now.
    sw.priceEdit:SetText("9")
    sw.priceEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberDB.prices.SW, 9, "second price commits")
    sw.priceEdit:SetText("")
    sw.priceEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberDB.prices.SW, nil, "the empty box resets to the default")
    T.eq(sw.priceEdit:GetText(), "1", "the box resyncs to the default price")
    T.ok(sw.defaultLabel.shown, "the default label returns")
    T.clean(world)
end)

T.test("MUB-24: the price box filters input to a decimal gold amount", function()
    -- SetNumeric(true) blocks "." and "," on Forever, so the box is a plain
    -- edit box with an OnTextChanged filter (Util.SanitizeGoldText) instead.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")
    local sw = ui.portalRows[1]

    sw.priceEdit:SetText("0..5,,x")
    sw.priceEdit:RunScript("OnTextChanged", true)
    T.eq(sw.priceEdit:GetText(), "0.5", "the filter keeps digits and one dot")

    sw.priceEdit:SetText("0.50")
    sw.priceEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberDB.prices.SW, 0.5, "the decimal price commits")

    -- The default price box carries the same filter.
    ui.defaultPriceEdit:SetText("2,25")
    ui.defaultPriceEdit:RunScript("OnTextChanged", true)
    T.eq(ui.defaultPriceEdit:GetText(), "2.25", "a comma decimal normalizes")
    ui.defaultPriceEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberDB.defaultPrice, 2.25, "the decimal default commits")

    -- Display sites render the decimal: a listing at 0.5g shows "0.50g" on
    -- its mage cell and destination button (FormatGold).
    ui:SelectTab("find")
    injectListings(client, { { name = "Test A", prices = { SW = 0.5 } } })
    ui:Refresh()
    ui.mageRows[1]:RunScript("OnClick")
    T.eq(ui.mageRows[1].cells[1].price.text, "0.50g", "the mage cell renders two decimals")
    T.eq(ui.destButtons[1].price.text, "0.50g", "the destination price renders with two decimals")
    T.clean(world)
end)

T.test("the default price box commits the new default on focus loss", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    T.eq(client.env.MuberDB.defaultPrice, 1, "default price starts at 1")
    ui.defaultPriceEdit:SetText("25")
    ui.defaultPriceEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberDB.defaultPrice, 25, "the default price box commits")

    -- A portal with its own price ignores the new default.
    client.env.Muber.Services.SetPrice("SW", 7)
    ui.defaultPriceEdit:SetText("40")
    ui.defaultPriceEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.Muber.Services.PortalPrice("SW"), 7, "the own price wins over the default")
    T.eq(client.env.Muber.Services.PortalPrice("IF"), 40, "other portals follow the new default")
    T.clean(world)
end)

-- MUB-43: the "Set default" button is gone, reversing MUB-28 on the user's
-- explicit call. Every price box already commits on Enter or focus loss, so
-- the button added no capability. The row keeps the coin, the label, the box
-- and the "g" (MUB-20 pins that geometry), and the single focus-loss commit
-- path stays exactly as it was.
T.test("MUB-43: the Set default button is gone and focus loss still commits", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    T.eq(ui.defaultPriceButton, nil, "the Set default button is gone")
    T.eq(client.env.MuberDB.defaultPrice, 1, "default price starts at 1")

    -- The box still commits on focus loss (Enter clears focus, which fires
    -- the same handler).
    ui.defaultPriceEdit:SetText("30")
    ui.defaultPriceEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberDB.defaultPrice, 30, "focus loss still commits")
    T.eq(ui.defaultPriceEdit.lastText, "30", "lastText follows the committed text")

    -- An invalid amount is refused and lastText stays put.
    ui.defaultPriceEdit:SetText("9999999")
    ui.defaultPriceEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberDB.defaultPrice, 30, "an invalid amount is refused")
    T.eq(ui.defaultPriceEdit.lastText, "30", "lastText survives a refused commit")
    T.clean(world)
end)

T.test("MUB-40: the default price and the free-portals check share one left-column line", function()
    -- Beta.5 playtest feedback: both controls live in the LEFT column (the
    -- right column holds only Muber Eats), the default price FIRST, the
    -- free-portals check after it. ONE line at the -166 band: coin + label
    -- + box + "g", then the 24px check with its label anchored to the
    -- check's right edge. MUB-41 shrank the box from 52px to 40px, so the
    -- "g" follows the narrower box. MUB-48 pushed the band down with the
    -- header row.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    local coin = ui.defaultPriceCoin
    local label = ui.defaultPriceLabel
    local box = ui.defaultPriceEdit
    local g = ui.defaultPriceGLabel
    local check = ui.freeCheck
    T.ok(coin, "the coin is stored for pinning")
    T.ok(label, "the label is stored for pinning")
    T.ok(g, "the g label is stored for pinning")

    T.eq(coin.points[1][4], 14, "the coin fronts the block at the left margin")
    T.eq(coin.points[1][5], -169, "the coin sits on the free/default line")
    T.eq(label.points[1][4], 34, "the label follows the coin")
    T.eq(label.points[1][5], -171, "the label sits on the free/default line")
    T.eq(box.points[1][4], 128, "the box follows the label")
    T.eq(box.points[1][5], -168, "the box sits on the free/default line")
    T.eq(box.width, 40, "the box is the MUB-41 40px width")
    T.eq(g.points[1][4], 172, "the g sits right of the 40px box")
    T.eq(g.points[1][5], -171, "the g sits level with the label on the line")

    -- The check follows the price block and stays left of the divider.
    T.eq(check.points[1][4], 200, "the free check follows the price block")
    T.eq(check.points[1][5], -166, "the check sits on the free/default line")
    T.ok(g.points[1][4] + g.width < check.points[1][4],
        "the price block stays left of the check")
    T.clean(world)
end)

T.test("the free checkbox hides the price boxes behind a green FREE label", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")
    local sw = ui.portalRows[1]

    T.ok(not ui.freeCheck:GetChecked(), "free mode starts off")
    T.ok(sw.priceEdit.shown, "price box visible while paid")
    T.ok(not sw.freeLabel.shown, "no FREE label while paid")

    ui.freeCheck:RunScript("OnClick")
    T.eq(client.env.MuberDB.free, true, "the click turns free mode on")
    T.ok(ui.freeCheck:GetChecked(), "the check reflects the DB")
    T.ok(not sw.priceEdit.shown, "price boxes hide in free mode")
    T.ok(sw.freeLabel.shown, "the FREE label shows")
    T.ok(sw.freeLabel.text:find("FREE", 1, true), "the FREE label reads FREE")
    T.eq(client.env.Muber.Services.PortalPrice("SW"), 0, "every price reads 0 in free mode")

    ui.freeCheck:RunScript("OnClick")
    T.eq(client.env.MuberDB.free, false, "the click turns free mode off")
    T.ok(not ui.freeCheck:GetChecked(), "the check unchecks")
    T.ok(sw.priceEdit.shown, "price boxes return")
    T.ok(not sw.freeLabel.shown, "the FREE label hides")
    T.clean(world)
end)

T.test("the free portals label centers vertically on its checkbox", function()
    -- MUB-20: the label anchors LEFT to the checkbox's RIGHT edge with no
    -- vertical offset, so its center lines up with the 24px checkbox instead
    -- of drifting above it (beta.4 feedback).
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    T.ok(ui.freePortalsLabel, "the label is stored for anchoring")
    local pt = ui.freePortalsLabel.points and ui.freePortalsLabel.points[1]
    T.ok(pt, "the label is anchored")
    T.eq(pt[1], "LEFT", "the label anchors on its left edge")
    T.eq(pt[2], ui.freeCheck, "relative to the free checkbox")
    T.eq(pt[3], "RIGHT", "to the checkbox's right edge")
    T.eq(pt[4], 4, "with a 4px gap")
    T.eq(pt[5], 0, "and no vertical offset")
    T.clean(world)
end)

T.test("incoming requests live in their own titled section", function()
    -- The Accept/Decline pair answers inbound
    -- requests under a "Requests (N)" title, N counting the pending ones,
    -- separated from the services column by a hairline.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    T.ok(ui.requestsTitle, "the requests section has a stored title")
    T.eq(ui.requestsTitle.text, "Requests (0)", "the title counts pending requests")
    T.ok(ui.requestSeparator and ui.requestSeparator.colorTexture, "a drawn separator marks the section")

    -- With no pending requests every pooled row is hidden.
    for index, row in ipairs(ui.requestRows) do
        T.ok(not row.shown, "request row " .. index .. " hidden with no pending request")
    end

    -- One pending request: the title counts it and the row appears with a
    -- live Accept handler (wired per refresh, never by a stale index).
    injectRequest(client.env.MuberDB, "Test B", "SW", 5)
    ui:Refresh()
    T.eq(ui.requestsTitle.text, "Requests (1)", "the title counts one pending request")
    T.ok(ui.requestRows[1].shown, "the request row appears")
    T.ok(ui.requestRows[1].label.text:find("Test B", 1, true), "the row names the customer")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- Muber Eats (MUB-34): the mage offers conjured food/water with the
-- service, the rider requests them alongside the portal.
-- ---------------------------------------------------------------------------

T.test("MUB-34: My Portals Muber Eats rows offer food and water with a price", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(mage)
    ui:SelectTab("portals")

    -- Both rows exist, unchecked, with empty price boxes (0 = free once the
    -- offer stands). The offer checks carry the offer* prefix: the Find tab
    -- owns the bare foodCheck/waterCheck names for the request row, and the
    -- mage client builds both tabs, so the two rows cannot share widget
    -- names. Each row also carries a green FREE marker that replaces the "g"
    -- suffix while the offer stands and its price reads free.
    T.ok(ui.offerFoodCheck and ui.foodEdit, "the food row widgets exist")
    T.ok(ui.offerWaterCheck and ui.waterEdit, "the water row widgets exist")
    T.ok(ui.foodFreeLabel and ui.waterFreeLabel, "the free markers exist")
    T.eq(ui.offerFoodCheck:GetChecked(), false, "food starts unchecked")
    T.eq(ui.offerWaterCheck:GetChecked(), false, "water starts unchecked")
    T.eq(ui.foodEdit:GetText(), "", "the food price box starts empty")
    T.eq(ui.waterEdit:GetText(), "", "the water price box starts empty")
    T.eq(ui.foodFreeLabel.shown, false, "no FREE marker while food is unoffered")
    T.eq(ui.foodGLabel.shown, true, "the food g suffix shows while unoffered")
    T.eq(ui.waterFreeLabel.shown, false, "no FREE marker while water is unoffered")
    T.eq(ui.waterGLabel.shown, true, "the water g suffix shows while unoffered")

    -- Checking food offers it; an empty box commits as 0, and the green
    -- FREE marker takes the "g" suffix's place so the free state is
    -- unmistakable (beta.5 feedback: the old "empty means free" wording
    -- hid the state behind an unexplained zero).
    ui.offerFoodCheck:RunScript("OnClick")
    T.eq(mage.env.MuberDB.offerFood, true, "checking offers food")
    T.eq(mage.env.MuberDB.foodPrice, "0", "an empty box rides as free")
    T.eq(ui.offerFoodCheck:GetChecked(), true, "the refresh re-syncs the check")
    T.eq(ui.foodFreeLabel.shown, true, "the FREE marker shows for a free offer")
    T.eq(ui.foodGLabel.shown, false, "the g suffix yields to the FREE marker")

    -- Typing a price commits on focus loss; the raw sanitized text stores
    -- (not the FormatGold rendering), so "2.5" never becomes "2.50". The
    -- priced offer returns the "g" suffix.
    ui.foodEdit:SetText("5")
    ui.foodEdit:RunScript("OnEditFocusLost")
    T.eq(mage.env.MuberDB.foodPrice, "5", "the typed price commits")
    T.eq(ui.foodEdit.lastText, "5", "lastText stays in sync")
    T.eq(ui.foodFreeLabel.shown, false, "the FREE marker hides for a priced offer")
    T.eq(ui.foodGLabel.shown, true, "the g suffix returns for a priced offer")

    -- Unchecking withdraws the offer but keeps the price string; rechecking
    -- restores it unchanged. The FREE marker only ever rides a standing
    -- offer, so it stays hidden while withdrawn.
    ui.offerFoodCheck:RunScript("OnClick")
    T.eq(mage.env.MuberDB.offerFood, false, "unchecking withdraws the offer")
    T.eq(mage.env.MuberDB.foodPrice, "5", "the price string survives")
    T.eq(ui.foodFreeLabel.shown, false, "the FREE marker hides with the withdrawn offer")
    ui.offerFoodCheck:RunScript("OnClick")
    T.eq(mage.env.MuberDB.offerFood, true, "rechecking restores the offer")
    T.eq(mage.env.MuberDB.foodPrice, "5", "the restored offer keeps its price")
    T.eq(ui.foodFreeLabel.shown, false, "the restored priced offer shows no FREE marker")

    -- The water mirrors with its own switch and box.
    ui.offerWaterCheck:RunScript("OnClick")
    T.eq(mage.env.MuberDB.offerWater, true, "checking offers water")
    T.eq(mage.env.MuberDB.waterPrice, "0", "an empty water box rides as free")
    T.eq(ui.waterFreeLabel.shown, true, "the water FREE marker shows for a free offer")
    T.eq(ui.waterGLabel.shown, false, "the water g suffix yields to the FREE marker")
    ui.waterEdit:SetText("2.5")
    ui.waterEdit:RunScript("OnEditFocusLost")
    T.eq(mage.env.MuberDB.waterPrice, "2.5", "the raw price text stores")
    T.eq(ui.waterFreeLabel.shown, false, "the water FREE marker hides for a priced offer")
    T.clean(world)
end)

T.test("MUB-37: the Find request row and the My Portals offer row own separate widgets", function()
    local world = T.newWorld()
    local mage = world:addClient("M", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(mage)

    -- Structural: the Find request row owns find-prefixed icon/label handles.
    -- Before the fix both tabs wrote the same four handles (foodIcon,
    -- foodLabel, waterIcon, waterLabel); the My Portals build, running last,
    -- left those pointing at its own widgets and orphaned the Find ones.
    T.ok(ui.findFoodIcon and ui.findFoodLabel and ui.findWaterIcon and ui.findWaterLabel,
        "the Find request row owns findFoodIcon/findFoodLabel/findWaterIcon/findWaterLabel")
    T.ok(ui.findFoodIcon ~= ui.foodIcon and ui.findWaterIcon ~= ui.waterIcon,
        "the Find icons are distinct from the My Portals offer icons")

    -- Behavioral: the harness starts controls hidden, so Show the offer icons
    -- first to model their in-game default (visible). A Find refresh with no
    -- listing selected must not hide them: pre-fix, RefreshFind's hide branch
    -- hid the My Portals widgets through the collided handles, which is the
    -- missing-icons bug the user reported.
    ui.foodIcon:Show()
    ui.waterIcon:Show()
    ui:Refresh()
    T.ok(ui.foodIcon.shown, "the My Portals food offer icon survives a Find refresh with no selection")
    T.ok(ui.waterIcon.shown, "the My Portals water offer icon survives a Find refresh with no selection")
    T.eq(ui.findFoodIcon.shown, false, "the Find food icon stays hidden with no selection")
    T.eq(ui.findWaterIcon.shown, false, "the Find water icon stays hidden with no selection")

    -- The show branch drives the Find widgets: a selected listing that offers
    -- both muberEats shows the Find icons and price labels and leaves the
    -- offer row visible.
    injectListings(mage, { { name = "Mage One", prices = { SW = 5 }, food = "0", water = "2" } })
    ui:Refresh()
    ui.mageRows[1]:RunScript("OnClick")
    T.ok(ui.findFoodIcon.shown, "the Find food icon shows when the listing offers food")
    T.ok(ui.findWaterIcon.shown, "the Find water icon shows when the listing offers water")
    T.ok(ui.findFoodLabel and ui.findFoodLabel.text:find("free", 1, true), "the Find food price reads on the Find label")
    T.ok(ui.findWaterLabel and ui.findWaterLabel.text:find("2g", 1, true), "the Find water price reads on the Find label")
    T.ok(ui.foodIcon.shown, "the offer food icon stays visible while the Find row shows")
    T.ok(ui.waterIcon.shown, "the offer water icon stays visible while the Find row shows")
    T.clean(world)
end)

T.test("MUB-37: the offer rows sit in the right column beside the portal rows", function()
    local world = T.newWorld()
    local mage = world:addClient("M", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(mage)
    ui:SelectTab("portals")

    -- MUB-40 moved the Muber Eats rows to the right column beside
    -- the portal rows, with tightened gaps; MUB-52 shifted the column
    -- +100px with the resize (the w44 label ends x=702, the
    -- check follows at x=706, the box at x=736 and the "g" at x=780). The
    -- food row aligns with the first portal row (top -66); the water row
    -- sits one 34px pitch below it. MUB-48 moved the label into the
    -- header band (level with Portal / Offer / Price at -52).
    T.eq(ui.muberEatsLabel.points[1][4], 634, "the Muber Eats label heads the right column")
    T.eq(ui.muberEatsLabel.points[1][5], -52, "the label sits in the header band")
    T.eq(ui.foodIcon.points[1][4], 634, "the food offer icon starts the right column")
    T.eq(ui.foodIcon.points[1][5], -69, "the food icon aligns with the first portal row")
    T.eq(ui.foodIcon.width, 18, "the food offer icon keeps its 18px size")
    T.eq(ui.foodLabel.points[1][4], 658, "the food name follows its icon")
    T.eq(ui.foodLabel.points[1][5], -72, "the food name sits on the food row")
    T.eq(ui.offerFoodCheck.points[1][4], 706, "the food check follows the tightened label")
    T.eq(ui.offerFoodCheck.points[1][5], -66, "the food check aligns with the portal row top")
    T.eq(ui.foodEdit.points[1][4], 736, "the food price box follows the check")
    T.eq(ui.foodEdit.points[1][5], -68, "the food box sits on the food row")
    T.eq(ui.foodEdit.width, 40, "the food box is the MUB-41 40px width")
    T.eq(ui.foodGLabel.points[1][4], 780, "the food g label follows the box")
    T.eq(ui.foodGLabel.points[1][5], -70, "the food g label sits on the food row")
    T.eq(ui.waterIcon.points[1][4], 634, "the water offer icon starts the right column")
    T.eq(ui.waterIcon.points[1][5], -103, "the water icon sits one pitch below the food icon")
    T.eq(ui.waterIcon.width, 18, "the water offer icon keeps its 18px size")
    T.eq(ui.waterLabel.points[1][4], 658, "the water name follows its icon")
    T.eq(ui.waterLabel.points[1][5], -106, "the water name sits on the water row")
    T.eq(ui.offerWaterCheck.points[1][4], 706, "the water check follows the tightened label")
    T.eq(ui.offerWaterCheck.points[1][5], -100, "the water check sits one pitch below the food check")
    T.eq(ui.waterEdit.points[1][4], 736, "the water price box follows the check")
    T.eq(ui.waterEdit.points[1][5], -102, "the water box sits on the water row")
    T.eq(ui.waterEdit.width, 40, "the water box is the MUB-41 40px width")
    T.eq(ui.waterGLabel.points[1][4], 780, "the water g label follows the box")
    T.eq(ui.waterGLabel.points[1][5], -104, "the water g label sits on the water row")

    -- The green FREE markers sit in the "g" suffix's place (the refresh
    -- swaps them while a free offer stands), one per row on the row's line.
    T.eq(ui.foodFreeLabel.points[1][4], 780, "the food FREE marker takes the g suffix's place")
    T.eq(ui.foodFreeLabel.points[1][5], -70, "the food FREE marker sits on the food row")
    T.eq(ui.waterFreeLabel.points[1][4], 780, "the water FREE marker takes the g suffix's place")
    T.eq(ui.waterFreeLabel.points[1][5], -104, "the water FREE marker sits on the water row")

    -- The offer icons carry the Muber Eats textures (symbolic: the picks
    -- live in Constants so the UI cannot drift from them).
    T.eq(ui.foodIcon.texture, mage.env.Muber.Constants.MuberEatsIcons.Food, "the food icon uses the food texture")
    T.eq(ui.waterIcon.texture, mage.env.Muber.Constants.MuberEatsIcons.Water, "the water icon uses the water texture")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- MUB-40/41/42: the two-column upper zone, the full-width note row and the
-- full-width Requests band (beta.4 playtest feedback).
-- ---------------------------------------------------------------------------

T.test("MUB-40: the divider spans the portal rows and stops above the free line", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    -- The vertical hairline separates the portal rows from the Muber Eats
    -- column and ends above the free/default line (-166), so that line and
    -- the note line below run undivided. MUB-52 moved the column boundary
    -- right with the resize.
    T.ok(ui.columnDivider, "the upper zone carries a vertical divider")
    T.eq(ui.columnDivider.points[1][4], 620, "the divider sits between the two columns")
    T.eq(ui.columnDivider.points[1][5], -66, "the divider starts at the first portal row")
    T.eq(ui.columnDivider.height, 96, "the divider ends at -162, above the free/default line")
    T.eq(ui.columnDivider.colorTexture[4], 0.25, "the divider uses the separator hairline treatment")
    T.clean(world)
end)

T.test("MUB-41: every gold price box is 40px wide and the portal row reflows", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")
    local sw = ui.portalRows[1]

    -- All four call sites shrink from 52px to 40px.
    T.eq(sw.priceEdit.width, 40, "the portal row box is 40px")
    T.eq(ui.defaultPriceEdit.width, 40, "the default price box is 40px")
    T.eq(ui.foodEdit.width, 40, "the food box is 40px")
    T.eq(ui.waterEdit.width, 40, "the water box is 40px")

    -- The portal row reflows around the narrower box: the "g" follows it at
    -- x=310 and the "default" label at x=324; with the Reset button and the
    -- last-price label gone the row ends at the "default" label.
    T.eq(sw.priceEdit.points[1][4], 266, "the portal price box keeps its column")
    T.eq(sw.gLabel.points[1][4], 310, "the g follows the 40px box")
    T.eq(sw.defaultLabel.points[1][4], 324, "the default label follows the g")
    T.clean(world)
end)

T.test("MUB-42: the driver note row spans the full width with its icon", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    -- The icon (user pick: inv_misc_note_04) fronts the row on the content's
    -- left margin; the label anchors RIGHT to the box's LEFT edge (the
    -- free-portals label pattern) so it centers on the 24px box; the box
    -- stretches to x=1220, just inside the 1240 right margin (the MUB-52
    -- resize widened the band).
    T.ok(ui.noteIcon, "the note row carries an icon")
    T.eq(ui.noteIcon.points[1][4], 12, "the note icon sits on the content's left margin")
    T.eq(ui.noteIcon.points[1][5], -197, "the note icon sits on the note row")
    T.eq(ui.noteIcon.width, 18, "the note icon keeps the 18px offer-icon size")
    T.eq(ui.noteIcon.texture, client.env.Muber.Constants.NoteIcon, "the icon uses the NoteIcon texture")

    local labelPoint = ui.noteLabel.points[1]
    T.eq(labelPoint[1], "RIGHT", "the label anchors on its right edge")
    T.eq(labelPoint[2], ui.noteEdit, "relative to the note editor")
    T.eq(labelPoint[3], "LEFT", "to the editor's left edge")
    T.eq(labelPoint[4], -4, "with a 4px gap")
    T.eq(labelPoint[5], 0, "and no vertical offset")

    T.eq(ui.noteEdit.points[1][4], 118, "the editor starts right of the icon and label")
    T.eq(ui.noteEdit.points[1][5], -194, "the editor sits on the note row")
    T.eq(ui.noteEdit.width, 1102, "the editor stretches to x=1220, the resized full-width band")
    T.clean(world)
end)

T.test("MUB-40: Requests fills the band below a full-width separator", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    -- The separator moved below the note row and spans the content; the
    -- title sits under it; the ten-row pool starts at -248 with the 28px
    -- pitch and the last row ends well inside the resized content bottom.
    T.eq(ui.requestSeparator.points[1][4], 12, "the separator spans the content from the left margin")
    T.eq(ui.requestSeparator.points[1][5], -220, "the separator sits below the note row")
    T.eq(ui.requestSeparator.width, 1228, "the separator is full width")
    T.eq(ui.requestsTitle.points[1][4], 12, "the title sits on the left margin")
    T.eq(ui.requestsTitle.points[1][5], -226, "the title sits below the separator")
    T.eq(#ui.requestRows, 10, "the pool carries ten rows")
    T.eq(ui.requestRows[1].points[1][5], -248, "the first row starts below the title")
    T.eq(ui.requestRows[2].points[1][5], -248 - 28, "the rows keep the 28px pitch")
    T.eq(ui.requestRows[10].points[1][5], -248 - 9 * 28, "the last row stays inside the content bottom")
    T.clean(world)
end)

T.test("MUB-48: both portal tables carry yellow headers over a hairline divider", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)

    -- Find tab: the header row renames "Driver" to "Mage" and turns gold;
    -- the divider sits between the headers and the first listing row.
    T.eq(#ui.findHeaders, 3, "the find table carries three headers")
    T.eq(ui.findHeaders[1].text, "Mage", "the driver column header renames to Mage")
    T.eq(ui.findHeaders[2].text, "Zone", "the zone header stays")
    T.eq(ui.findHeaders[3].text, "Portals", "the portals header stays")
    for index = 1, 3 do
        local header = ui.findHeaders[index]
        T.eq(header.points[1][5], -66, "find header " .. index .. " sits on the header row")
        T.eq(header.textColor[1], 1, "find header " .. index .. " is gold")
        T.eq(header.textColor[2], 0.82, "find header " .. index .. " keeps the selection gold")
        T.eq(header.textColor[3], 0, "find header " .. index .. " has no blue")
    end
    T.eq(ui.findHeaderDivider.width, 1228, "the find divider spans the list width")
    T.eq(ui.findHeaderDivider.points[1][5], -80, "the find divider sits below the headers")
    T.eq(ui.findHeaderDivider.colorTexture[4], 0.25, "the find divider uses the hairline treatment")

    -- My Portals: Portal / Offer / Price headers over the first row, the
    -- divider between them, and the rows start at -66 with the 32px pitch.
    ui:SelectTab("portals")
    T.eq(#ui.portalHeaders, 3, "the portal table carries three headers")
    T.eq(ui.portalHeaders[1].text, "Portal", "the first column header is Portal")
    T.eq(ui.portalHeaders[2].text, "Offer", "the offer column header is Offer")
    T.eq(ui.portalHeaders[3].text, "Price", "the price column header is Price")
    for index = 1, 3 do
        local header = ui.portalHeaders[index]
        T.eq(header.points[1][5], -52, "portal header " .. index .. " sits on the header band")
        T.eq(header.textColor[1], 1, "portal header " .. index .. " is gold")
        T.eq(header.textColor[2], 0.82, "portal header " .. index .. " keeps the selection gold")
        T.eq(header.textColor[3], 0, "portal header " .. index .. " has no blue")
    end
    T.eq(ui.portalHeaderDivider.width, 1228, "the portal divider spans the content width")
    T.eq(ui.portalHeaderDivider.points[1][5], -64, "the portal divider sits below the headers")
    T.eq(ui.portalHeaderDivider.colorTexture[4], 0.25, "the portal divider uses the hairline treatment")

    T.eq(ui.portalRows[1].holder.points[1][5], -66, "the first portal row starts below the divider")
    T.eq(ui.portalRows[2].holder.points[1][5], -66 - 32, "the rows keep the 32px pitch")
    T.eq(ui.portalRows[3].holder.points[1][5], -66 - 64, "the last row ends above the free/default line")
    T.clean(world)
end)

T.test("MUB-40: overflow requests collapse into a +N more line", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    -- Ten pending fit the pool exactly: every row shows, no overflow line.
    for index = 1, 10 do
        injectRequest(client.env.MuberDB, "Customer " .. index, "SW", 5)
    end
    ui:Refresh()
    T.eq(ui.requestsTitle.text, "Requests (10)", "the title counts all ten")
    for index = 1, 10 do
        T.ok(ui.requestRows[index].shown, "row " .. index .. " shows at ten pending")
    end
    T.ok(not ui.requestRows[10].label.text:find("more", 1, true), "no overflow line at ten pending")

    -- Two more: rows 1..9 stay real, slot 10 becomes the "+3 more" line
    -- (N = pending - 9), its answer buttons hidden, title keeps the truth.
    injectRequest(client.env.MuberDB, "Customer 11", "SW", 5)
    injectRequest(client.env.MuberDB, "Customer 12", "SW", 5)
    ui:Refresh()
    T.eq(ui.requestsTitle.text, "Requests (12)", "the title keeps the true count")
    for index = 1, 9 do
        T.ok(ui.requestRows[index].shown, "row " .. index .. " stays a real row")
        T.ok(ui.requestRows[index].accept.shown, "row " .. index .. " keeps its answer buttons")
    end
    T.ok(ui.requestRows[10].shown, "the overflow line shows")
    T.ok(ui.requestRows[10].label.text:find("+3 more", 1, true),
        "the overflow line counts the hidden requests: " .. tostring(ui.requestRows[10].label.text))
    T.ok(not ui.requestRows[10].accept.shown, "the overflow line hides Accept")
    T.ok(not ui.requestRows[10].decline.shown, "the overflow line hides Decline")

    -- Back to ten pending: the overflow line becomes a real row again, with
    -- its answer buttons restored.
    client.env.MuberDB.incoming[11].status = "Declined"
    client.env.MuberDB.incoming[12].status = "Declined"
    ui:Refresh()
    T.eq(ui.requestsTitle.text, "Requests (10)", "the title recounts the pending ten")
    T.ok(not ui.requestRows[10].label.text:find("more", 1, true), "the overflow line is gone")
    T.ok(ui.requestRows[10].accept.shown, "the restored row shows Accept again")
    T.clean(world)
end)

T.test("MUB-34: the Find request row gates muberEats on the selected listing", function()
    local world = T.newWorld()
    local customer = world:addClient("B")
    T.settle(world)
    injectListings(customer, {
        { name = "Mage One", prices = { SW = 5 } },
    })
    local ui = openWindow(customer)

    -- Nothing selected: both request checkboxes stay hidden.
    T.eq(ui.foodCheck.shown, false, "food request hidden with no selection")
    T.eq(ui.waterCheck.shown, false, "water request hidden with no selection")

    -- A selected listing that offers nothing: still hidden.
    ui.mageRows[1]:RunScript("OnClick")
    T.eq(ui.selectedMage, "Mage One", "the mage is selected")
    T.eq(ui.foodCheck.shown, false, "food hidden when the listing offers none")
    T.eq(ui.waterCheck.shown, false, "water hidden when the listing offers none")

    -- The same listing offers both: shown, unchecked, prices on the labels.
    injectListings(customer, {
        { name = "Mage One", prices = { SW = 5 }, food = "0", water = "2" },
    })
    ui:Refresh()
    T.eq(ui.foodCheck.shown, true, "food shown when offered")
    T.eq(ui.waterCheck.shown, true, "water shown when offered")
    T.eq(ui.foodCheck:GetChecked(), false, "food starts unchecked")
    T.ok(ui.findFoodLabel.text:find("free", 1, true), "the free food price reads on the label")
    T.ok(ui.findWaterLabel.text:find("2g", 1, true), "the water price reads on the label")

    -- Ticking food records the rider-side request state and survives the
    -- refresh while the offer stands.
    ui.foodCheck:RunScript("OnClick")
    T.eq(ui.findFood, true, "the food tick is recorded")
    T.eq(ui.foodCheck:GetChecked(), true, "the check stays ticked")
    ui:Refresh()
    T.eq(ui.findFood, true, "the tick survives a refresh while offered")

    -- The listing withdraws food: the check hides and the tick clears, so a
    -- stale tick can never ride a later request. Water is unaffected.
    injectListings(customer, {
        { name = "Mage One", prices = { SW = 5 }, water = "2" },
    })
    ui:Refresh()
    T.eq(ui.foodCheck.shown, false, "food hides when the offer withdraws")
    T.eq(ui.findFood, nil, "the stale food tick clears")
    T.eq(ui.waterCheck.shown, true, "the water request is unaffected")
    T.clean(world)
end)

T.test("MUB-34: a ticked Muber Eats rides the request and counts on both sides", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)
    T.ok(mage.env.Muber.Services.SetOnline(true))
    -- Offer food free and a priced water before the beacon goes out. The
    -- setters broadcast (the same pattern as SetPrice/SetFree): checking
    -- normalizes the empty price to free, then the price edit replaces it.
    -- Settle delivers the beacons to the rider.
    mage.env.Muber.Services.SetMuberEats("food", true)
    mage.env.Muber.Services.SetMuberEats("water", true)
    mage.env.Muber.Services.SetMuberEatsPrice("water", "2")
    T.settle(world)

    local ui = openWindow(customer)
    ui.mageRows[1]:RunScript("OnClick")
    T.ok(ui.foodCheck.shown, "the food request appears")
    T.ok(ui.waterCheck.shown, "the water request appears")
    ui.foodCheck:RunScript("OnClick")
    ui.waterCheck:RunScript("OnClick")
    ui.requestButton:RunScript("OnClick")
    T.settle(world)

    T.eq(customer.env.MuberDB.outgoing[1].muberEats, "FW", "the request carries both muberEats")
    T.eq(customer.env.MuberDB.stats.rider.muberEatsRequested, 1, "the rider counter bumps on send")
    T.eq(mage.env.MuberDB.stats.provider.muberEats, 0, "the driver counter waits for acceptance")

    -- The driver sees the muberEats on the request row and accepting
    -- counts them alongside the portal.
    local mageUI = openWindow(mage)
    mageUI:SelectTab("portals")
    T.ok(mageUI.requestRows[1].shown, "the request lands on My Portals")
    T.ok(mageUI.requestRows[1].label.text:find("food", 1, true), "the row names the food request")
    T.ok(mageUI.requestRows[1].label.text:find("water", 1, true), "the row names the water request")
    mageUI.requestRows[1].accept:RunScript("OnClick")
    T.settle(world)
    T.eq(mage.env.MuberDB.stats.provider.muberEats, 1, "accepting counts the Muber Eats")
    T.eq(mage.env.MuberDB.stats.provider.portals, 1, "the portal counter still counts it")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- Service level: finder sort and price reset (MUB-8/9 test plans)
-- ---------------------------------------------------------------------------

T.test("ListingsForFinder puts the customer's zone first", function()
    local world = T.newWorld()
    local client = world:addClient("Solo") -- zone defaults to Stormwind City
    T.settle(world)
    local Services = client.env.Muber.Services

    injectListings(client, {
        { name = "Far Mage", zone = "Thunder Bluff", prices = { SW = 1 } },
        { name = "Near Mage", zone = "Stormwind City", prices = { SW = 9 } },
        { name = "Other Mage", zone = "Orgrimmar", prices = { SW = 2 } },
    })
    local result = Services.ListingsForFinder()
    T.eq(#result, 3, "all fresh listings are returned")
    T.eq(result[1].name, "Near Mage", "the same-zone mage sorts first despite the higher price")
    T.ok(result[2].zone ~= "Stormwind City" and result[3].zone ~= "Stormwind City",
        "remote mages follow")
    T.clean(world)
end)

T.test("ListingsForFinder sorts by price, then name, and honors the filter", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local Services = client.env.Muber.Services

    injectListings(client, {
        { name = "Zed", zone = "Thunder Bluff", prices = { SW = 5, IF = 2 } },
        { name = "Ab", zone = "Orgrimmar", prices = { SW = 5 } },
        { name = "Mid", zone = "Undercity", prices = { SW = 3 } },
    })

    -- No filter: cheapest offered price wins (Zed's IF = 2 beats the SW 5s).
    local result = Services.ListingsForFinder()
    T.eq(result[1].name, "Zed", "the lowest offered price sorts first")
    T.eq(result[2].name, "Mid", "then the next cheapest")
    T.eq(result[3].name, "Ab", "and the dearest last")

    -- Filter SW: only the filtered city's price counts.
    result = Services.ListingsForFinder("SW")
    T.eq(#result, 3, "all three offer SW")
    T.eq(result[1].name, "Mid", "the filtered price sorts (3g)")
    T.eq(result[2].name, "Ab", "equal filtered prices fall back to the name key (Ab < Zed)")
    T.eq(result[3].name, "Zed", "Zed's SW price is 5, not its 2g IF price")

    -- A filter nobody offers returns an empty list.
    T.eq(#Services.ListingsForFinder("DN"), 0, "an unoffered filter empties the list")
    T.clean(world)
end)

T.test("ListingsForFinder keeps expired listings out and free listings cheap", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local Services = client.env.Muber.Services
    local NS = client.env.Muber

    injectListings(client, {
        { name = "Stale", prices = { SW = 1 } },
        { name = "Fresh", prices = { SW = 5 } },
        { name = "Giver", prices = { SW = 0 } }, -- FREE is the cheapest price
    })
    NS.State.listings[NS.Util.NameKey("Stale")].seen = NS.Util.Now() - (NS.Constants.ListingTTL + 1)

    local result = Services.ListingsForFinder()
    T.eq(#result, 2, "the expired listing is pruned")
    T.eq(result[1].name, "Giver", "a free listing sorts ahead of paid ones")
    T.eq(result[2].name, "Fresh", "the fresh paid listing follows")
    T.clean(world)
end)

T.test("ResetPrice clears one portal's own price and rejects unknown codes", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local Services = client.env.Muber.Services

    Services.SetPrice("SW", 7)
    T.eq(client.env.MuberDB.prices.SW, 7, "the own price is set")
    T.ok(Services.ResetPrice("SW"), "reset reports success")
    T.eq(client.env.MuberDB.prices.SW, nil, "the own price is gone")
    T.eq(Services.PortalPrice("SW"), client.env.MuberDB.defaultPrice, "the price falls back to the default")

    local printed = false
    for _, text in ipairs(client.chatTexts) do
        if text:find("Stormwind price reset to the default", 1, true) then printed = true end
    end
    T.ok(printed, "the reset prints the effective default")

    T.eq(Services.ResetPrice("XX"), false, "an unknown code is refused")
    T.eq(Services.ResetPrice(nil), false, "a missing code is refused")
    T.clean(world)
end)

-- MUB-15 regression: opening the window must complete the whole build. The
-- original trigger (a FontString carrying an OnClick, rejected by the real
-- client with "script type not supported by this object", aborting UI:Show
-- midway so the Network tab was never created) disappeared with the
-- last-price label it protected; the build-completion pins stay so any
-- future widget that aborts the build mid-way fails here.
T.test("MUB-15: opening the window builds every tab including Network", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = { 10059 } })
    T.settle(world)
    local ui = openWindow(client)
    T.ok(ui.frame and ui.frame.shown, "the window is shown")
    T.ok(ui.tabs and ui.tabs.find, "the Find tab is built")
    T.ok(ui.tabs and ui.tabs.portals, "the My Portals tab is built")
    T.ok(ui.tabs and ui.tabs.network, "the Network tab is built (build not aborted midway)")
    T.ok(#ui.portalRows > 0, "the portal rows are built")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- Minimap button
-- ---------------------------------------------------------------------------

-- Angle-based placement asserts: offsets are cos/sin of the saved
-- angle times (minimap half-size + radius), y up, LibDBIcon convention.
local function near(a, b)
    return type(a) == "number" and math.abs(a - (b or 0)) < 0.001
end

local function expectedOffset(client, angle)
    local layout = client.env.Muber.MinimapLayout
    local w = client.env.Minimap:GetWidth() / 2 + layout.Radius
    local h = client.env.Minimap:GetHeight() / 2 + layout.Radius
    local rad = math.rad(angle)
    return math.cos(rad) * w, math.sin(rad) * h
end

T.test("minimap button uses the faction portal atlas anchored to the Minimap at the default angle", function()
    local world = T.newWorld()
    local alliance = world:addClient("A")
    local horde = world:addClient("H", { faction = "Horde" })
    T.settle(world)

    local aButton = alliance.env.Muber.MinimapButton.button
    T.ok(aButton, "alliance client has a minimap button")
    -- MUB-13 beta.7 rework: the atlas art moved from the full-button
    -- SetNormalAtlas to the FDJ-style 20x20 icon child drawn with SetAtlas.
    local aIcon = alliance.env.Muber.MinimapButton.icon
    T.ok(aIcon, "the icon child exists")
    T.eq(aIcon.atlas, "mageportalalliance")
    T.eq(aButton.normalAtlas, nil, "the button itself no longer draws the atlas")
    T.eq(alliance.env.Muber.MinimapLayout.DefaultAngle, 225,
        "MUB-19: the default angle is bottom-left, not the old top-right 45")
    T.eq(aButton.points[1][1], "CENTER")
    T.eq(aButton.points[1][2], alliance.env.Minimap, "anchored to the Minimap frame")
    T.eq(aButton.points[1][3], "CENTER")
    local defaultAngle = alliance.env.Muber.MinimapLayout.DefaultAngle
    local ex, ey = expectedOffset(alliance, defaultAngle)
    T.ok(near(aButton.points[1][4], ex) and near(aButton.points[1][5], ey),
        "first-run button sits at the default angle (" .. defaultAngle .. ")")

    local hIcon = horde.env.Muber.MinimapButton.icon
    T.eq(hIcon.atlas, "mageportalhorde")
    T.clean(world)
end)

-- MUB-13 beta.7 rework: the ForeverDungeonJournal composition (a background
-- disc and an icon centered inside the 54x54 ring), with the ring re-anchored
-- at TOPLEFT(-2,1) to center its off-center art and the icon enlarged to 22px.
-- The beta.10 playtest confirmed the ring and the enlarged glyph, but the icon
-- mass read 1px low, so the icon anchors CENTER(0, 1). The measured geometry
-- and the FDJ recipe live in UI/MinimapButton.lua.
T.test("MUB-13: the minimap button uses the FDJ background/icon/ring composition", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    local NS = client.env.Muber
    local button = NS.MinimapButton.button
    T.eq(button.width, 31, "the button stays 31px, the FDJ recipe size")
    T.eq(button.height, 31, "the button stays 31px, the FDJ recipe size")

    local bg = NS.MinimapButton.background
    T.ok(bg, "a background disc exists")
    T.eq(bg.texture, 136467, "the background is the UI-Minimap-Background art (FileDataID 136467)")
    T.eq(bg.width, 20, "the background is 20px wide, the FDJ recipe size")
    T.eq(bg.height, 20, "the background is 20px tall, the FDJ recipe size")
    T.eq(bg.points[1][1], "CENTER", "the background centers on the button")
    T.eq(bg.points[1][2], button, "the background anchors to the button")
    T.eq(bg.points[1][3], "CENTER", "the background aligns center-to-center")

    local icon = NS.MinimapButton.icon
    T.ok(icon, "an icon texture exists")
    T.eq(icon.width, 22, "the icon is 22px wide, enlarged from the FDJ 20px recipe (MUB-13)")
    T.eq(icon.height, 22, "the icon is 22px tall, enlarged from the FDJ 20px recipe (MUB-13)")
    T.eq(icon.points[1][1], "CENTER", "the icon centers on the button")
    T.eq(icon.points[1][2], button, "the icon anchors to the button")
    T.eq(icon.points[1][3], "CENTER", "the icon aligns center-to-center")
    T.eq(icon.points[1][4], 0, "the icon x offset stays 0")
    T.eq(icon.points[1][5], 1, "the icon sits 1px up (beta.10 playtest: the glyph mass read 1px low)")
    T.eq(icon.atlas, "mageportalalliance", "the icon draws the faction portal atlas")
    T.clean(world)
end)

-- MUB-13: the press shrink, LibDBIcon-1.0's held-button behavior. Muber's
-- icon is drawn with SetAtlas (whole atlas cell), which leaves no room for
-- LibDBIcon's zoom-out coord recipe, so the shrink comes from the texture
-- size: IconSize idle, PressedIconSize held. Texture:SetSize is a region
-- operation, not a protected frame operation, so it runs ungated like
-- LibDBIcon's own handlers.
T.test("MUB-13: the minimap icon shrinks while the mouse button is held", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    local NS = client.env.Muber
    local button = NS.MinimapButton.button
    local icon = NS.MinimapButton.icon
    local idle = NS.MinimapLayout.IconSize
    local pressed = NS.MinimapLayout.PressedIconSize
    T.ok(pressed < idle, "the pressed size is smaller than the idle size")
    T.eq(icon.width, idle, "the icon starts at the idle size")

    button:RunScript("OnMouseDown")
    T.eq(icon.width, pressed, "the icon shrinks while held")
    T.eq(icon.height, pressed, "the icon shrinks while held")

    button:RunScript("OnMouseUp")
    T.eq(icon.width, idle, "the icon restores on release")
    T.eq(icon.height, idle, "the icon restores on release")

    -- A drag that ends off-button must not leave the icon stuck small:
    -- OnDragStop resets the pressed state (LibDBIcon does the same via
    -- onDragStop).
    button:RunScript("OnMouseDown")
    button:RunScript("OnDragStart")
    button:RunScript("OnDragStop")
    T.eq(icon.width, idle, "a drag end restores the icon even without OnMouseUp")
    T.clean(world)
end)

-- MUB-13: FDJ's guarded-SetAtlas pattern (Journal.lua
-- SetStepRowDungeonIcon): pcall the atlas draw, and when the API is missing
-- or errors, fall back to the button's own full-button atlas art - the
-- beta.6 path, degraded but visible - instead of shipping an empty ring.
T.test("MUB-13: the icon falls back to button atlas art when SetAtlas is missing", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { noTextureSetAtlas = true })
    T.settle(world)

    local NS = client.env.Muber
    local button = NS.MinimapButton.button
    T.ok(button, "the button is still created")
    T.eq(button.normalAtlas, "mageportalalliance", "the button draws the fallback atlas art")
    local icon = NS.MinimapButton.icon
    T.ok(icon, "the icon child still exists")
    T.eq(icon.atlas, nil, "no atlas draw happened")
    T.eq(icon.width, 22, "the icon keeps its layout size")
    T.ok(NS.MinimapButton.background, "the background disc still exists")
    T.ok(client.controls["MuberMinimapBorder"], "the ring still exists")
    T.clean(world)
end)

-- MUB-13 regression: the own minimap button (no LibDBIcon) carries the classic
-- tracking border ring: a 31x31 button and a 54x54 ring anchored TOPLEFT(-2, 1),
-- the FDJ geometry with the x offset shifted to center the ring's off-center
-- art (measured in UI/MinimapButton.lua). Named texture, so the harness
-- control registry can see it; placement and look still need the in-game check.
T.test("the own minimap button carries the classic tracking border ring", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    local button = client.env.Muber.MinimapButton.button
    T.ok(button, "the own-button path created a button")
    T.eq(button.width, 31, "the button is 31px wide, the FDJ recipe size")
    T.eq(button.height, 31, "the button is 31px tall, the FDJ recipe size")
    local border = client.controls["MuberMinimapBorder"]
    T.ok(border, "a named border texture exists")
    T.eq(border.texture, 136430, "the border is the MiniMap-TrackingBorder art (FileDataID 136430)")
    T.eq(border.width, 54, "the border is 54px wide, the FDJ recipe size")
    T.eq(border.height, 54, "the border is 54px tall, the FDJ recipe size")
    T.eq(border.points[1][1], "TOPLEFT", "the border anchors TOPLEFT")
    T.eq(border.points[1][2], button, "the border anchors to the button itself")
    T.eq(border.points[1][3], "TOPLEFT", "the border aligns with the button corner")
    T.eq(border.points[1][4], -2, "the border sits 2px left: FDJ's -1 lands the hole 1.2px right of center; -2 centers it (MUB-13)")
    T.eq(border.points[1][5], 1, "the border sits 1px up, the FDJ offset")

    -- MUB-15: the hover glow, the exact LibDBIcon r57 SetHighlightTexture
    -- call with the 32x32 zoom-button highlight art (FileDataID 136477).
    T.eq(button.highlightTexture, 136477, "the button carries the zoom-button highlight glow")
    T.clean(world)
end)

T.test("a saved minimap angle survives Database.Initialize and re-anchors the button", function()
    -- Per-character round-trip: the saved angle is what a previous session
    -- wrote, and Initialize must preserve it (CopyDefaults deep-merge).
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { minimap = { minimapPos = 270 } } })
    T.settle(world)

    T.eq(client.env.MuberDB.minimap.minimapPos, 270, "saved angle preserved through Initialize")
    local button = client.env.Muber.MinimapButton.button
    local ex, ey = expectedOffset(client, 270)
    T.ok(near(button.points[1][4], ex) and near(button.points[1][5], ey),
        "button anchored at the saved angle")
    T.clean(world)
end)

T.test("a schema 11 database without a minimap table migrates cleanly", function()
    -- v11 saves have no minimap field; Initialize must not error and must
    -- fill in the default.
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { schemaVersion = 11, online = true } })
    T.settle(world)

    T.eq(client.env.MuberDB.schemaVersion, 17, "schema stamped to 17")
    T.eq(client.env.MuberDB.minimap.minimapPos,
        client.env.Muber.MinimapLayout.DefaultAngle, "default angle filled in")
    T.ok(client.env.Muber.MinimapButton.button, "button still created after migration")
    -- MUB-34: v11 saves predate the Muber Eats keys too; the sanitize pass
    -- must fill in the defaults instead of leaving nils.
    T.eq(client.env.MuberDB.offerFood, false, "food offer defaults to off")
    T.eq(client.env.MuberDB.foodPrice, "", "food price defaults to empty (free)")
    T.eq(client.env.MuberDB.waterPrice, "", "water price defaults to empty (free)")
    T.clean(world)
end)

T.test("a schema 13 database without stats migrates to zeroed stats (MUB-33)", function()
    -- v13 saves predate the stats root; Initialize must fill in the default
    -- shape instead of erroring on the missing table.
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { schemaVersion = 13, online = true } })
    T.settle(world)

    local stats = client.env.MuberDB.stats
    T.ok(stats, "the stats root exists after migration")
    T.eq(stats.provider.portals, 0, "provider counters start at zero")
    T.eq(stats.provider.gold, 0)
    T.eq(stats.rider.requests, 0, "rider counters start at zero")
    T.eq(stats.rider.gold, 0)
    T.ok(type(stats.provider.perCity) == "table", "per-city tables exist")
    T.clean(world)
end)

T.test("corrupt stats counters and unknown per-city codes are cleaned (MUB-33)", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = {
        stats = {
            provider = { portals = "banana", gold = -5, perCity = { SW = { portals = "x", gold = 2 }, ZZ = { portals = 9 } } },
            rider = { requests = 3 },
        },
    } })
    T.settle(world)

    local stats = client.env.MuberDB.stats
    T.eq(stats.provider.portals, 0, "a non-numeric counter falls back to zero")
    T.eq(stats.provider.gold, 0, "a negative counter falls back to zero")
    T.eq(stats.provider.perCity.SW.portals, 0, "a corrupt per-city counter falls back to zero")
    T.eq(stats.provider.perCity.SW.gold, 2, "a valid per-city counter survives")
    T.eq(stats.provider.perCity.ZZ, nil, "an unknown city code is dropped")
    T.eq(stats.rider.requests, 3, "a valid rider counter survives")
    T.clean(world)
end)

T.test("the stats tab renders provider and rider rows from the counters (MUB-33)", function()
    local world = T.newWorld()
    local client = world:addClient("M", { spells = ALLIANCE_MAGE_SPELLS, db = {
        stats = {
            provider = {
                portals = 3, gold = 2.5, reviewsReceived = 2, reviewPoints = 7, muberEats = 1,
                perCity = { SW = { portals = 2, gold = 2 }, IF = { portals = 1, gold = 0.5 } },
            },
            rider = {
                requests = 5, accepted = 3, gold = 4, muberEatsRequested = 2,
                perCity = { SW = { requests = 4, accepted = 2, gold = 3 } },
            },
        },
    } })
    T.settle(world)

    local ui = openWindow(client)
    ui:SelectTab("stats")

    -- Collect the rendered rows from each column pool.
    local function statsText(column)
        local parts = {}
        for _, label in ipairs(ui.statsLines[column]) do
            if label.text and label.text ~= "" then parts[#parts + 1] = label.text end
        end
        return table.concat(parts, "\n")
    end

    local providerText = statsText("provider")
    T.ok(providerText:find("As a Driver", 1, true), providerText)
    T.ok(providerText:find("Accepted portals: 3", 1, true), providerText)
    T.ok(providerText:find("Gold earned: 2.50g", 1, true), providerText)
    T.ok(providerText:find("Reviews received: 2 (avg 3.5/5)", 1, true), providerText)
    T.ok(providerText:find("Muber Eats provided: 1", 1, true), providerText)
    T.ok(providerText:find("Per city:", 1, true), providerText)
    T.ok(providerText:find("Stormwind: 2 portals, 2g", 1, true), providerText)
    T.ok(providerText:find("Ironforge: 1 portal, 0.50g", 1, true), providerText)
    T.ok(not providerText:find("Darnassus", 1, true), "a city without a row stays hidden")

    local riderText = statsText("rider")
    T.ok(riderText:find("As a Rider", 1, true), riderText)
    T.ok(riderText:find("Requests sent: 5", 1, true), riderText)
    T.ok(riderText:find("Accepted: 3", 1, true), riderText)
    T.ok(riderText:find("Gold spent: 4g", 1, true), riderText)
    T.ok(riderText:find("Muber Eats requested: 2", 1, true), riderText)
    T.ok(riderText:find("Per city:", 1, true), riderText)
    T.ok(riderText:find("Stormwind: 4 requests, 2 accepted, 3g", 1, true), riderText)
    T.clean(world)
end)

T.test("a corrupt or out-of-range saved angle falls back to the default", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { minimap = { minimapPos = "banana" } } })
    T.settle(world)
    T.eq(client.env.MuberDB.minimap.minimapPos,
        client.env.Muber.MinimapLayout.DefaultAngle, "non-numeric angle replaced")

    local world2 = T.newWorld()
    local client2 = world2:addClient("Solo", { db = { minimap = { minimapPos = 400 } } })
    T.settle(world2)
    T.eq(client2.env.MuberDB.minimap.minimapPos,
        client2.env.Muber.MinimapLayout.DefaultAngle, "out-of-range angle replaced")
    T.clean(world)
    T.clean(world2)
end)

T.test("/muber minimap reset restores the default angle and re-anchors the button", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { minimap = { minimapPos = 270 } } })
    T.settle(world)
    local NS = client.env.Muber
    local button = NS.MinimapButton.button

    client.env.SlashCmdList.MUBER("minimap reset")
    T.eq(NS.MinimapButton:SavedAngle(), NS.MinimapLayout.DefaultAngle, "angle reset in the DB")
    local ex, ey = expectedOffset(client, NS.MinimapLayout.DefaultAngle)
    T.ok(near(button.points[1][4], ex) and near(button.points[1][5], ey),
        "button re-anchored at the default angle")

    -- Bare "minimap" is usage help, not a reset: if it reset, the erroring
    -- stub below would surface as a "Command failed" chat line.
    NS.MinimapButton.ResetPosition = function() error("must not reset on bare usage") end
    client.env.SlashCmdList.MUBER("minimap")
    local failed = false
    for _, text in ipairs(client.chatTexts) do
        if text:find("Command failed", 1, true) then failed = true end
    end
    T.ok(not failed, "bare /muber minimap does not reset")
    T.clean(world)
end)

T.test("dragging the minimap button saves the cursor angle and re-anchors", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.Muber
    local button = NS.MinimapButton.button

    -- Cursor directly north of the minimap center: atan2(100, 0) = 90 degrees.
    client:SetCursor(0, 100)
    button:RunScript("OnDragStart")
    button:RunScript("OnUpdate")
    button:RunScript("OnDragStop")
    T.ok(near(NS.MinimapButton:SavedAngle(), 90), "drag saved 90 degrees, got " .. tostring(NS.MinimapButton:SavedAngle()))
    local ex, ey = expectedOffset(client, 90)
    T.ok(near(button.points[1][4], ex) and near(button.points[1][5], ey),
        "button re-anchored under the cursor")

    -- A second drag to the west: OnDragStop alone must also save.
    client:SetCursor(-100, 0)
    button:RunScript("OnDragStop")
    T.ok(near(NS.MinimapButton:SavedAngle(), 180), "second drag saved 180 degrees")
    T.clean(world)
end)

T.test("minimap drag saves the angle but never re-anchors during lockdown", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.Muber
    local button = NS.MinimapButton.button
    local pointCount = #button.points

    client.env.SetInCombatLockdownForTests(true)
    client:SetCursor(100, 0)
    button:RunScript("OnDragStop")
    T.ok(near(NS.MinimapButton:SavedAngle(), 0), "angle saved even while locked")
    T.eq(#button.points, pointCount, "no new anchor while locked")
    T.ok(near(button.points[1][4], expectedOffset(client, NS.MinimapLayout.DefaultAngle)),
        "anchor untouched while locked")

    -- Unlocked: the same drag re-anchors again.
    client.env.SetInCombatLockdownForTests(false)
    button:RunScript("OnDragStop")
    local ex, ey = expectedOffset(client, 0)
    T.ok(near(button.points[1][4], ex) and near(button.points[1][5], ey),
        "re-anchor resumes out of combat")
    T.clean(world)
end)

-- MUB-16 regression: Muber must not rely on LibStub/LibDBIcon-1.0 being loaded
-- by another addon. The old code probed LibStub inside Ensure() and, when it
-- found LibDBIcon-1.0, handed the button to that library instead of drawing its
-- own. That cross-addon dependency is gone: Muber always draws its own button
-- and never calls LibStub at all. A recording fake LibStub that would hand back
-- a usable library pins the removal.
T.test("MUB-16: Muber never probes for LibStub/LibDBIcon", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    -- Installed between addClient (file load) and settle (PLAYER_LOGIN runs
    -- Ensure), mirroring a user who has LibDBIcon-1.0 loaded from elsewhere.
    local calls = 0
    local fakeLib = {
        Register = function() calls = calls + 1000 end,
        SetButtonToPosition = function() calls = calls + 1000 end,
    }
    client.env.LibStub = function()
        calls = calls + 1
        return fakeLib
    end
    T.settle(world)
    local NS = client.env.Muber

    T.ok(NS.MinimapButton.button, "the own button is always drawn")
    T.eq(calls, 0, "LibStub is never called")
    T.eq(NS.MinimapButton.library, nil, "no library state is kept")
    T.clean(world)
end)

T.test("own minimap button is named so button managers can list it", function()
    -- Beta.7 playtest: MinimapButtonButton only lists minimap
    -- buttons whose frame has a non-nil name; Muber's own button was created
    -- unnamed and never appeared in the manager. Naming the frame makes it
    -- listable. Fails before the fix (the frame is unnamed).
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local button = client.env.Muber.MinimapButton.button
    T.eq(button:GetName(), "MuberMinimapButton", "own button carries a manager-visible name")
    T.clean(world)
end)

T.test("minimap button toggles the window and respects combat lockdown", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = client.env.Muber.UI
    local button = client.env.Muber.MinimapButton.button

    button:RunScript("OnClick")
    T.ok(ui.frame:IsShown(), "click opens the window")
    client.env.SetInCombatLockdownForTests(true)
    button:RunScript("OnClick")
    T.ok(ui.frame:IsShown(), "close is blocked during lockdown")
    client.env.SetInCombatLockdownForTests(false)
    button:RunScript("OnClick")
    T.ok(not ui.frame:IsShown(), "click closes the window out of combat")
    T.clean(world)
end)

T.test("minimap icon stays fully visible in both online states", function()
    -- Beta.5 playtest: the "not offering" alpha dimming is removed;
    -- the icon must be 100% visible at all times. Before the fix the offline
    -- state set alpha 0.4, so this test fails until the dimming is gone.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local button = client.env.Muber.MinimapButton.button

    T.eq(client.env.MuberDB.online, false)
    client.env.Muber.Services.SetOnline(true)
    T.eq(client.env.MuberDB.online, true)
    T.ok(button.alpha == nil or button.alpha == 1, "fully visible while offering")
    client.env.Muber.Services.SetOnline(false)
    T.eq(client.env.MuberDB.online, false)
    T.ok(button.alpha == nil or button.alpha == 1, "fully visible while not offering")
    T.clean(world)
end)

T.test("minimap Refresh runs without error and no longer dims the icon", function()
    -- Regression test for the v0.11.0-beta.4 playtest error: the button used
    -- SetVertexColor, which does not exist on Button in Forever (SimpleRegionAPI
    -- only). The harness no longer provides it on Button, so a direct, unwrapped
    -- Refresh() call errors before the fix and passes after. The
    -- refresh no longer dims the icon either; Refresh stays a no-op hook so
    -- the SetMinimapButton/UI:Refresh contract and the pcall hardening
    -- remain intact.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.Muber
    local button = NS.MinimapButton.button
    T.ok(button, "minimap button exists")

    -- Direct call, not through any pcall-wrapped path: an error propagates.
    NS.MinimapButton:Refresh()
    T.ok(button.alpha == nil or button.alpha == 1, "no dimming after direct refresh")
    client.env.MuberDB.online = true
    NS.MinimapButton:Refresh()
    T.ok(button.alpha == nil or button.alpha == 1, "no dimming while offering")
    T.clean(world)
end)

T.test("own minimap button escapes the LOW minimap cluster (LibDBIcon recipe)", function()
    -- Beta.5 playtest: the minimap cluster is LOW strata and its
    -- backdrop art draws above the Minimap frame, so a default button parented
    -- to Minimap renders half-covered by the compass ring. The LibDBIcon
    -- recipe lifts the own button out of the cluster; MUB-53 raised it from
    -- MEDIUM to HIGH so addon frames that climbed with the main frame cannot
    -- cover it. Level 8 stays as LibDBIcon sets it. When LibDBIcon is
    -- installed it governs its own buttons instead.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local button = client.env.Muber.MinimapButton.button
    T.ok(button, "own button exists without LibStub")
    T.eq(button.strata, "HIGH", "own button escapes the LOW cluster strata")
    T.eq(button.level, 8, "own button uses the LibDBIcon level")
    T.clean(world)
end)
-- ---------------------------------------------------------------------------
-- Reviews (MUB-35): after an accepted ride the rider rates the driver from
-- the Find tab; the rating folds into the MUB-33 provider stats.
-- ---------------------------------------------------------------------------

T.test("MUB-35: the rider rates an accepted ride from the Find tab", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)
    mage.env.Muber.Services.SetOnline(true)
    T.settle(world)

    -- Book the ride through the window (the round-trip flow above).
    local ui = openWindow(customer)
    ui.mageRows[1]:RunScript("OnClick")
    ui.requestButton:RunScript("OnClick")
    T.settle(world)
    local mageUI = openWindow(mage)
    mageUI:SelectTab("portals")
    mageUI.requestRows[1].accept:RunScript("OnClick")
    T.settle(world)
    T.eq(customer.env.MuberDB.outgoing[1].status, "Accepted")

    -- The customer's Find tab now shows the rate row: five stars on the
    -- verified star icon, no rated label yet.
    T.ok(ui.rateLabel and ui.rateRatedLabel and #ui.rateStars == 5, "the rate row widgets exist")
    T.ok(ui.rateLabel.shown, "the rate row appears after the ride is accepted")
    for index, star in ipairs(ui.rateStars) do
        T.ok(star.shown, "star " .. index .. " visible")
        T.eq(star.starTex.texture, customer.env.Muber.Constants.StarIcon, "star " .. index .. " uses the star icon")
    end
    T.ok(not ui.rateRatedLabel.shown, "no rated label before the rating is sent")

    -- Clicking the 4th star sends the rating and marks the ride reviewed...
    ui.rateStars[4]:RunScript("OnClick")
    T.settle(world)
    T.eq(customer.env.MuberDB.outgoing[1].reviewed, true, "the ride is marked reviewed")
    T.eq(customer.env.MuberDB.outgoing[1].rating, 4, "the rating is stored")
    -- ...and the driver folds it into the provider stats.
    T.eq(mage.env.MuberDB.stats.provider.reviewsReceived, 1, "the driver counted the review")
    T.eq(mage.env.MuberDB.stats.provider.reviewPoints, 4, "the driver banked the points")

    -- The row flips to "Rated 4/5" and the stars disappear.
    T.ok(not ui.rateStars[1].shown, "the stars hide after the rating is sent")
    T.ok(ui.rateRatedLabel.shown, "the rated label shows")
    T.ok(ui.rateRatedLabel.text:find("Rated 4/5", 1, true), "the label reads Rated 4/5")

    -- A second rating is refused: the ride was the only one.
    T.eq(mage.env.Muber.Services.SendReview(5), false, "a second rating is refused")
    T.eq(mage.env.MuberDB.stats.provider.reviewsReceived, 1, "no double count")
    T.clean(world)
end)

T.test("MUB-35: the rate row follows the reviewable state of the outgoing rides", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    -- No rides at all: the whole row is hidden.
    T.ok(ui.rateLabel and ui.rateRatedLabel and #ui.rateStars == 5, "the rate row widgets exist")
    T.ok(not ui.rateLabel.shown, "hidden with no rides")
    for _, star in ipairs(ui.rateStars) do T.ok(not star.shown, "star hidden with no rides") end
    T.ok(not ui.rateRatedLabel.shown, "rated label hidden with no rides")

    -- A declined ride is not rateable.
    client.env.MuberDB.outgoing[1] = { mage = "Test A", whisperAddress = "Test A", portalCode = "SW",
        price = 1, status = "Declined", created = 0 }
    ui:Refresh()
    T.ok(not ui.rateLabel.shown, "hidden for a declined ride")

    -- An accepted, unreviewed ride shows the stars.
    client.env.MuberDB.outgoing[1].status = "Accepted"
    ui:Refresh()
    T.ok(ui.rateLabel.shown, "stars appear for an accepted ride")
    T.ok(ui.rateStars[1].shown and ui.rateStars[5].shown, "all five stars visible")
    T.ok(not ui.rateRatedLabel.shown, "no rated label while a ride pends")

    -- Marking it reviewed flips the row to "Rated 3/5".
    client.env.MuberDB.outgoing[1].reviewed = true
    client.env.MuberDB.outgoing[1].rating = 3
    ui:Refresh()
    T.ok(not ui.rateStars[1].shown, "stars hide once the ride is rated")
    T.ok(ui.rateRatedLabel.shown, "the rated label shows")
    T.ok(ui.rateRatedLabel.text:find("Rated 3/5", 1, true), "the label reads Rated 3/5")

    -- An older unreviewed accepted ride re-opens the stars even though the
    -- newest ride is already rated (SendReview scans newest-first).
    client.env.MuberDB.outgoing[2] = { mage = "Test C", whisperAddress = "Test C", portalCode = "IF",
        price = 2, status = "Accepted", created = 0 }
    ui:Refresh()
    T.ok(ui.rateStars[3].shown, "an older pending ride re-opens the stars")
    T.ok(not ui.rateRatedLabel.shown, "the rated label hides while a ride pends")
    T.clean(world)
end)

T.test("MUB-47: stars are dim by default and hover colors stars 1..N", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    -- An accepted, unreviewed ride shows the stars.
    client.env.MuberDB.outgoing[1] = { mage = "Test A", whisperAddress = "Test A", portalCode = "SW",
        price = 1, status = "Accepted", created = 0 }
    ui:Refresh()
    T.ok(ui.rateStars[1].shown and ui.rateStars[5].shown, "the stars show for a pending ride")

    -- Default state: every star dim through a vertex color (alpha stays
    -- untouched; the dim is the color, per the ticket).
    local function dimOf(star)
        local vc = star.starTex.vertexColor
        return vc and vc[1] == 0.4 and vc[2] == 0.4 and vc[3] == 0.4
    end
    for index, star in ipairs(ui.rateStars) do
        T.ok(dimOf(star), "star " .. index .. " starts dim")
    end

    -- Hovering star 3 colors stars 1..3 natural and leaves 4..5 dim.
    ui.rateStars[3]:RunScript("OnEnter")
    for index, star in ipairs(ui.rateStars) do
        if index <= 3 then
            local vc = star.starTex.vertexColor
            T.ok(vc[1] == 1 and vc[2] == 1 and vc[3] == 1, "star " .. index .. " colors up to the hover")
        else
            T.ok(dimOf(star), "star " .. index .. " stays dim past the hover")
        end
    end

    -- Leaving dims everything again.
    ui.rateStars[3]:RunScript("OnLeave")
    for index, star in ipairs(ui.rateStars) do
        T.ok(dimOf(star), "star " .. index .. " dims on leave")
    end

    -- Hovering the first star colors only star 1.
    ui.rateStars[1]:RunScript("OnEnter")
    local vc1 = ui.rateStars[1].starTex.vertexColor
    T.ok(vc1[1] == 1 and vc1[2] == 1 and vc1[3] == 1, "star 1 colors on its own hover")
    T.ok(dimOf(ui.rateStars[2]), "star 2 stays dim")
    ui.rateStars[1]:RunScript("OnLeave")

    -- The click still rates and the row still flips to "Rated 2/5".
    ui.rateStars[2]:RunScript("OnClick")
    T.settle(world)
    T.eq(client.env.MuberDB.outgoing[1].rating, 2, "the click still sends the rating")
    T.ok(ui.rateRatedLabel.text:find("Rated 2/5", 1, true), "the row flips to Rated 2/5")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- Driver note (MUB-36): one global note per driver, edited on My Portals and
-- shown in the Find tab's driver area for the selected listing.
-- ---------------------------------------------------------------------------

T.test("MUB-36: the driver note editor commits on focus loss", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    T.ok(ui.noteEdit, "the note editor exists on My Portals")
    T.eq(ui.noteEdit:GetText(), "", "the editor starts with the saved note (empty)")
    T.eq(ui.noteEdit.maxLetters, client.env.Muber.Constants.NoteMaxChars,
        "the editor caps at the note limit")

    -- Commit on focus loss; lastText stays in sync so the next refresh does
    -- not treat the committed text as a stale edit.
    ui.noteEdit:SetText("Back alley teleports")
    ui.noteEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberDB.note, "Back alley teleports", "the note commits on focus loss")
    T.eq(ui.noteEdit.lastText, "Back alley teleports", "lastText stays in sync")

    -- An unchanged focus loss does not re-commit (the save print appears
    -- exactly once for the change above).
    local function saves()
        local count = 0
        for _, text in ipairs(world:visibleTexts()) do
            if text:find("Driver note saved.", 1, true) then count = count + 1 end
        end
        return count
    end
    local before = saves()
    ui.noteEdit:RunScript("OnEditFocusLost")
    T.eq(saves(), before, "an unchanged focus loss does not re-commit")

    -- An empty box clears the note.
    ui.noteEdit:SetText("")
    ui.noteEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberDB.note, "", "an empty box clears the note")

    -- A note set outside the editor resyncs the untouched box on refresh.
    client.env.Muber.Services.SetNote("Whisper first")
    ui:Refresh()
    T.eq(ui.noteEdit:GetText(), "Whisper first", "the box resyncs to a new note")
    T.clean(world)
end)

T.test("MUB-36: the Find tab shows the selected driver's note", function()
    local world = T.newWorld()
    local customer = world:addClient("B")
    T.settle(world)
    injectListings(customer, {
        { name = "Mage One", prices = { SW = 5 } },
        { name = "Mage Two", prices = { SW = 3 }, note = "Back alley teleports" },
    })
    local ui = openWindow(customer)

    T.ok(ui.noteText, "the note line exists on the Find tab")
    T.eq(ui.noteText.shown, false, "the note line starts hidden")

    -- Rows sort by lowest price, so the 3g noted driver is row 1 and the 5g
    -- un-noted driver is row 2.
    ui.mageRows[2]:RunScript("OnClick")
    T.eq(ui.selectedMage, "Mage One", "the un-noted driver is selected")
    T.eq(ui.noteText.shown, false, "no note line without a note")

    -- The noted driver: the line shows the note.
    ui.mageRows[1]:RunScript("OnClick")
    T.eq(ui.selectedMage, "Mage Two", "the noted driver is selected")
    T.ok(ui.noteText.shown, "the note line shows for a noted driver")
    T.ok(ui.noteText.text:find("Back alley teleports", 1, true),
        "the note text reads on the line: " .. tostring(ui.noteText.text))

    -- The listing withdraws the note while still selected: the line hides.
    injectListings(customer, {
        { name = "Mage One", prices = { SW = 5 } },
        { name = "Mage Two", prices = { SW = 3 } },
    })
    ui:Refresh()
    T.eq(ui.selectedMage, "Mage Two", "the selection survives the refresh")
    T.eq(ui.noteText.shown, false, "the note line hides when the note withdraws")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- Favorites (MUB-45): local-only favorite drivers with a private note each,
-- toggled from the Find tab rows and managed on the Favorites tab.
-- ---------------------------------------------------------------------------

T.test("MUB-45: the Find row toggle adds and removes favorites", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    injectListings(client, {
        { name = "Mage One", prices = { SW = 5 } },
        { name = "Mage Two", prices = { SW = 3 } },
    })
    local ui = openWindow(client)
    local Services = client.env.Muber.Services
    local Util = client.env.Muber.Util
    local key = Util.NameKey("Mage One")

    -- Rows sort by lowest price: Mage Two (3g) is row 1, Mage One (5g) row 2.
    local row = ui.mageRows[2]
    T.eq(row.mageName, "Mage One", "the second row is the dearer driver")
    T.eq(row.favIcon.texture, client.env.Muber.Constants.FavoriteIcon,
        "the toggle carries the chocolate box icon")
    T.eq(row.favIcon.vertexColor[1], 0.4, "an unfavorite driver shows the dim tint")

    -- Clicking the toggle favorites the driver without selecting it.
    row.favButton:RunScript("OnClick")
    local record = client.env.MuberDB.favorites[key]
    T.ok(record, "the favorite record exists under the NameKey")
    T.eq(record.name, "Mage One", "the record carries the display name")
    T.eq(record.note, "", "the record starts with an empty note")
    T.eq(ui.selectedMage, nil, "toggling a favorite does not select the driver")
    T.eq(row.favIcon.vertexColor[1], 1, "a favorite driver shows the natural tint")
    T.ok(Services.IsFavorite("Mage One"), "IsFavorite reads the save")

    -- A second click removes it again.
    row.favButton:RunScript("OnClick")
    T.eq(client.env.MuberDB.favorites[key], nil, "the second click removes the favorite")
    T.ok(not Services.IsFavorite("Mage One"), "IsFavorite clears with the save")

    T.clean(world)
end)

T.test("MUB-45: the Favorites tab lists, notes and removes favorites", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local Services = client.env.Muber.Services
    local Util = client.env.Muber.Util
    Services.ToggleFavorite("Zed Archer")
    Services.ToggleFavorite("Abel Stone")
    local ui = openWindow(client)

    T.eq(client.env.Muber.Constants.TabIcons.Favorites.Texture,
        client.env.Muber.Constants.FavoriteIcon, "the tab icon is the chocolate box")

    -- The empty state hides once a favorite exists.
    ui:SelectTab("favorites")
    T.eq(ui.activeTab, "favorites", "the Favorites tab selects")
    T.eq(ui.favEmpty.shown, false, "the empty label hides with favorites present")

    -- Alphabetical by display name, whatever order they were added.
    local rows = ui.favRows
    T.eq(#rows, 2, "both favorites get a row")
    T.eq(rows[1].driverName, "Abel Stone", "rows sort alphabetically")
    T.eq(rows[2].driverName, "Zed Archer", "the second row is the later name")
    T.eq(rows[1].nameText.text, "Abel Stone", "the row shows the short name")

    -- The note editor commits on focus loss and keeps lastText in sync.
    rows[1].noteEdit:SetText("Always at the tavern")
    rows[1].noteEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberDB.favorites[Util.NameKey("Abel Stone")].note,
        "Always at the tavern", "the favorite note commits")
    T.eq(rows[1].noteEdit.lastText, "Always at the tavern", "lastText stays in sync")

    -- Removing from the Favorites tab drops the record; the empty label
    -- returns only when the list empties.
    rows[2].removeButton:RunScript("OnClick")
    T.eq(client.env.MuberDB.favorites[Util.NameKey("Zed Archer")], nil,
        "the remove button drops the favorite")
    T.eq(rows[1].shown, true, "the remaining row stays visible")
    T.eq(rows[2].shown, false, "the removed row hides")

    Services.ToggleFavorite("Abel Stone")
    T.eq(ui.favEmpty.shown, true, "the empty label returns when the list empties")
    T.clean(world)
end)

T.test("MUB-45: SetFavoriteNote refuses a driver that is not a favorite", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local Services = client.env.Muber.Services
    T.eq(Services.SetFavoriteNote("Nobody", "text"), false, "no record, no note")
    Services.ToggleFavorite("Real Driver")
    T.eq(Services.SetFavoriteNote("Real Driver", "ok"), true, "a favorite takes its note")
    T.eq(client.env.MuberDB.favorites[client.env.Muber.Util.NameKey("Real Driver")].note,
        "ok", "the note lands on the record")
    T.clean(world)
end)

T.test("MUB-49: the favorites list scrolls and clamps like the Find list", function()
    -- The favorites tab was reported as overflowing once the list grew. It
    -- already was a scroll frame; this test pins the behavior so a later
    -- tab rewrite cannot silently drop it, and the MUB-52 resize widens the
    -- viewport to 620px (20 rows of the 30px pitch).
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local Services = client.env.Muber.Services
    for index = 1, 30 do Services.ToggleFavorite("Fav Driver " .. index) end
    local ui = openWindow(client)
    ui:SelectTab("favorites")

    local scroll = ui.favScroll
    T.ok(scroll, "the favorites list lives in a scroll frame")
    T.ok(scroll.mouseWheelEnabled, "wheel dispatch is enabled at creation")
    T.eq(scroll.width, 1228, "the list spans the content width")
    T.eq(scroll.height, 620, "the viewport shows 20 rows after the resize")

    T.eq(#ui.favRows, 30, "every favorite gets a row")
    T.eq(ui.favScrollChild.height, 30 * 30, "the scroll child spans every row")
    T.eq(scroll:GetVerticalScrollRange(), 30 * 30 - 620, "range is child minus viewport")

    -- The wheel reaches the bottom and clamps to the range.
    local guard = 0
    while scroll:GetVerticalScroll() < scroll:GetVerticalScrollRange() and guard < 200 do
        scroll:RunScript("OnMouseWheel", -1)
        guard = guard + 1
    end
    T.eq(scroll:GetVerticalScroll(), scroll:GetVerticalScrollRange(), "wheel reaches the last row")

    -- Shrink: the offset clamps to the new range and spare rows hide.
    for index = 30, 1, -1 do Services.ToggleFavorite("Fav Driver " .. index) end
    ui:Refresh()
    T.eq(scroll:GetVerticalScroll(), 0, "offset clamps to zero when the list empties")
    T.eq(scroll:GetVerticalScrollRange(), 0, "an empty list does not scroll")
    T.ok(ui.favRows[1] and not ui.favRows[1].shown, "spare row 1 stays pooled but hidden")
    T.clean(world)
end)

T.test("MUB-50: favorites rows carry a plain Remove button", function()
    -- The 20x20 chocolate-box icon was hard to hit and read as a toggle;
    -- the favorites tab gets a plain text button like every other action
    -- button in the addon (the user's stated acceptable form). The Find-row
    -- toggle keeps the chocolate box icon.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    client.env.Muber.Services.ToggleFavorite("Zed Archer")
    local ui = openWindow(client)
    ui:SelectTab("favorites")

    local row = ui.favRows[1]
    local remove = row.removeButton
    T.ok(remove, "the row keeps the removeButton handle")
    T.eq(remove.kind, "Button", "the remove control is a real button")
    T.eq(remove.text, "Remove", "the button reads Remove")
    T.eq(remove.width, 74, "the button is 74px wide")
    T.eq(remove.height, 22, "the button is 22px tall")
    T.eq(remove.points[1][4], 2, "the button sits at the row's left edge")
    T.eq(remove.points[1][5], -2, "the button sits two pixels down")
    T.eq(row.nameText.points[1][4], 84, "the name column starts after the button")
    T.eq(row.nameText.width, 200, "the name column widened with the resize")
    T.eq(row.noteEdit.points[1][4], 292, "the note box starts after the name")
    T.eq(row.noteEdit.width, 928, "the note box widens with the resize")

    -- The plain button still removes the favorite.
    remove:RunScript("OnClick")
    T.eq(client.env.MuberDB.favorites[client.env.Muber.Util.NameKey("Zed Archer")], nil,
        "the plain button removes the favorite")
    T.clean(world)
end)

T.test("MUB-51: the request section sits in a bordered box", function()
    -- Per the Find-tab draft (MUB-7-draft-A-find.svg): the request panel
    -- from the header through "Latest request" is boxed with a dark fill
    -- (#1f1a13) and a 1px border (#5a4a2a); the rate row stays outside.
    -- The box is always shown because the section always shows the
    -- no-selection hint. Before the fix ui.requestBox does not exist.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)

    local box = ui.requestBox
    T.ok(box, "the request section carries a box handle")
    local fill = box.fill
    T.ok(fill, "the box has a fill texture")
    T.ok(fill.shown, "the fill shows with no selection (the section is always present)")
    T.eq(fill.points[1][4], 12, "the box starts at the content's left margin")
    T.eq(fill.points[1][5], -454, "the box top sits below the note line")
    T.eq(fill.width, 1228, "the box spans the content width")
    T.eq(fill.height, 144, "the box height covers header through latest request")
    -- #1f1a13 fill.
    T.ok(math.abs(fill.colorTexture[1] - 31 / 255) < 0.01, "the fill red matches #1f1a13")
    T.ok(math.abs(fill.colorTexture[2] - 26 / 255) < 0.01, "the fill green matches #1f1a13")
    T.ok(math.abs(fill.colorTexture[3] - 19 / 255) < 0.01, "the fill blue matches #1f1a13")

    -- Four 1px border strips in #5a4a2a.
    T.eq(#box.borders, 4, "the box carries four border strips")
    for index, strip in ipairs(box.borders) do
        T.ok(strip.shown, "border strip " .. index .. " shows with no selection")
        T.ok(math.abs(strip.colorTexture[1] - 90 / 255) < 0.01,
            "strip " .. index .. " red matches #5a4a2a")
        T.ok(math.abs(strip.colorTexture[2] - 74 / 255) < 0.01,
            "strip " .. index .. " green matches #5a4a2a")
        T.ok(math.abs(strip.colorTexture[3] - 42 / 255) < 0.01,
            "strip " .. index .. " blue matches #5a4a2a")
    end

    -- The box spans selectedInfo (top, -462) through outgoingInfo (-568,
    -- inside the -598 bottom); the rate row below the box stays outside it.
    T.eq(ui.selectedInfo.points[1][5], -462, "the header sits inside the box top")
    T.eq(ui.outgoingInfo.points[1][5], -568, "the latest-request line sits inside the box")
    T.eq(ui.rateLabel.points[1][5], -608, "the rate row sits below the box")
    T.clean(world)
end)
