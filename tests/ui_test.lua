-- Main window shell tests: the tab strip and its dispatch, window
-- geometry, combat gating, the pending counter and the build smoke. Each
-- tab's own tests live beside it: ui_find_test.lua, ui_portals_test.lua,
-- ui_favorites_test.lua, ui_stats_test.lua, ui_minimap_test.lua.

local T, H = ...


local function injectRequest(db, rider, portalCode, price)
    db.incoming[#db.incoming + 1] = {
        rider = rider, portalCode = portalCode, price = price or 0,
        status = "New", created = 0,
    }
end

T.test("the Offer Rides tab carries the bundled portal texture", function()
    local world = T.newWorld()
    local driver = world:addClient("M", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)

    local ui = H.openWindow(driver)
    local icon = ui.tabs.offerRides.button.icon
    T.ok(icon, "the Offer Rides tab button carries an icon")
    T.eq(icon.texture, driver.env.MuberX.Constants.HeaderIcon,
        "the tab icon is the bundled portal texture")
    T.eq(icon.atlas, nil, "the tab icon draws no faction atlas")
    T.clean(world)
end)

T.test("drivers get five tabs and non-drivers get four, with no offering side", function()
    -- The Offer Rides tab is built only for Mages: class cannot change during
    -- a session, so this stays a build-time branch. The Stats tab
    -- and the Favorites tab exist for everyone: riders track
    -- requests, spend and favorite drivers too.
    local world = T.newWorld()
    local driver = world:addClient("M", { spells = H.ALLIANCE_MAGE_SPELLS })
    local grunt = world:addClient("G", { class = "Warrior" })
    T.settle(world)

    local driverUI = H.openWindow(driver)
    T.eq(#driverUI.tabOrder, 5, "driver tab strip has five tabs")
    T.ok(driverUI.tabs.requestRide and driverUI.tabs.favorites and driverUI.tabs.offerRides
        and driverUI.tabs.settings and driverUI.tabs.statistics,
        "find, favorites, portals, settings and stats tabs all exist")
    T.ok(driverUI.onlineButton, "the offering toggle lives on the Offer Rides tab")

    local gruntUI = H.openWindow(grunt)
    T.eq(#gruntUI.tabOrder, 4, "non-driver tab strip has four tabs")
    T.ok(gruntUI.tabs.statistics, "the Stats tab exists for non-drivers too")
    T.ok(gruntUI.tabs.favorites, "the Favorites tab exists for non-drivers too")
    T.eq(gruntUI.tabs.offerRides, nil, "no Offer Rides tab for a non-driver")
    T.eq(gruntUI.onlineButton, nil, "no offering toggle for a non-driver")
    T.eq(#gruntUI.portalRows, 0, "no portal rows for a non-driver")
    T.eq(#gruntUI.requestRows, 0, "no request rows for a non-driver")
    T.eq(gruntUI.requestsTitle, nil, "no Requests title for a non-driver")
    T.eq(gruntUI.requestSeparator, nil, "no request separator for a non-driver")
    T.ok(gruntUI.driverScroll, "the driver list survives for everyone")
    T.ok(gruntUI.requestButton, "the Request Portal button survives for everyone")
    T.eq(#gruntUI.requestPortalRows, 3, "portal check rows survive for everyone")

    -- Selecting the missing tab is a silent no-op.
    gruntUI:SelectTab("offerRides")
    T.eq(gruntUI.activeTab, "requestRide", "SelectTab on a missing tab changes nothing")

    -- The non-driver SetOnline guard still prints its message.
    grunt.env.MuberX.Services.SetOnline(true)
    T.eq(grunt.env.MuberXDB.online, false, "a non-driver cannot turn advertising on")
    local guardMessage = false
    for _, text in ipairs(world:visibleTexts("G")) do
        if text:find("Portal advertising is Mage-only", 1, true) then guardMessage = true end
    end
    T.ok(guardMessage, "the SetOnline non-driver message prints")
    T.clean(world)
end)

T.test("the strip orders Statistics before Network and the tab is renamed", function()
    local world = T.newWorld()
    local driver = world:addClient("M", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(driver)

    -- The swap (user request ): Statistics takes the slot
    -- Network used to hold and Network moves to the end. then moved
    -- Favorites after Offer Rides, so the driver strip reads find, portals,
    -- favorites, stats, settings; Statistics still sits immediately before
    -- Network.
    T.eq(ui.tabOrder[1], "requestRide", "Find stays first")
    T.eq(ui.tabOrder[2], "offerRides", "Offer Rides sits second")
    T.eq(ui.tabOrder[3], "favorites", "Favorites sits after Offer Rides")
    T.eq(ui.tabOrder[4], "statistics", "Statistics sits before Network")
    T.eq(ui.tabOrder[5], "settings", "Settings sits last")
    T.eq(ui.tabs.statistics.button.label, "Statistics", "the tab reads Statistics, not Stats")
    T.eq(ui.tabs.requestRide.button.label, "Request a Ride", "the rider tab reads Request a Ride")
    T.eq(ui.tabs.offerRides.button.label, "Offer Rides", "the driver tab reads Offer Rides")
    T.eq(ui.requestButton.text, "Request Ride", "the request button reads Request Ride")

    -- The tab id stays "statistics": selection and refresh dispatch are id-based,
    -- so the swap needs no dispatch change.
    ui:SelectTab("statistics")
    T.eq(ui.activeTab, "statistics", "the Statistics tab still selects by its id")
    T.ok(ui.tabs.statistics.content.shown, "the Statistics content shows")
    T.clean(world)
end)

T.test("the tab strip fills the content width with even tabs", function()
    -- CONTENT_WIDTH is 1252 and TAB_GAP 6, so the even share is
    -- floor((1252 - (count-1)*6)/count): 245 for the driver's five tabs, 308
    -- for the non-driver's four. Every tab (and its highlight and selection
    -- bar) takes that width, left-aligned from CONTENT_LEFT 14, so the strip
    -- spans the content whether the Offer Rides tab exists or not.
    local world = T.newWorld()
    local driver = world:addClient("M", { spells = H.ALLIANCE_MAGE_SPELLS })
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

    checkStrip(H.openWindow(driver), 5, 245)
    checkStrip(H.openWindow(grunt), 4, 308)
    T.clean(world)
end)

T.test("clicking a tab shows its content and hides the others", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)

    -- The window always opens on Find (user decision ).
    T.eq(ui.activeTab, "requestRide", "the window opens on the Request a Ride tab")
    T.ok(ui.tabs.requestRide.content.shown, "Find content visible")
    T.ok(not ui.tabs.offerRides.content.shown, "Offer Rides content hidden")
    T.ok(not ui.tabs.settings.content.shown, "Network content hidden")
    T.ok(ui.tabs.requestRide.selectedBar.shown, "Request a Ride tab shows its selected bar")
    -- the selection underline carries the full gold triple. An
    -- unpack(GoldColor) in a non-tail position truncated it to two components
    -- and crashed the window open on the client.
    T.eq(ui.tabs.requestRide.selectedBar.colorTexture[3], 0, "the selection underline is gold (blue-free)")
    T.eq(ui.tabs.requestRide.selectedBar.colorTexture[4], 1, "the selection underline is full alpha")

    ui.tabs.settings.button:RunScript("OnClick")
    T.eq(ui.activeTab, "settings", "click selects the Settings tab")
    T.ok(ui.tabs.settings.content.shown, "Network content visible")
    T.ok(not ui.tabs.requestRide.content.shown, "Find content hidden")
    T.ok(not ui.tabs.requestRide.selectedBar.shown, "Find selected bar hidden")
    T.ok(ui.tabs.settings.selectedBar.shown, "Network selected bar shown")

    ui.tabs.offerRides.button:RunScript("OnClick")
    T.eq(ui.activeTab, "offerRides", "click selects the Offer Rides tab")
    T.ok(ui.tabs.offerRides.content.shown, "Offer Rides content visible")

    -- Reopening the window returns to Find.
    ui.frame:Hide()
    H.openWindow(client)
    T.eq(ui.activeTab, "requestRide", "reopen returns to the Request a Ride tab")
    T.clean(world)
end)

T.test("combat lockdown blocks tab switches silently", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)

    client.env.SetInCombatLockdownForTests(true)
    ui.tabs.settings.button:RunScript("OnClick")
    T.eq(ui.activeTab, "requestRide", "tab switch blocked during lockdown")
    T.ok(ui.tabs.requestRide.content.shown, "Find content stays visible")
    T.ok(not ui.tabs.settings.content.shown, "Network content stays hidden")

    client.env.SetInCombatLockdownForTests(false)
    ui.tabs.settings.button:RunScript("OnClick")
    T.eq(ui.activeTab, "settings", "tab switch resumes out of combat")
    T.clean(world)
end)

T.test("the Find status row toggle leaves and rejoins MuberXMesh", function()
    -- Beta.8 playtest: leaving and re-joining the network was slash-command
    -- only, and the toggle lived on the Network tab. The toggle now
    -- sits on the Find status row as Connect/Disconnect, mirroring
    -- /muberx disconnect and /muberx connect: leave goes silent and stops
    -- offering, rejoin restores presence but not offering (the Offer Rides
    -- toggle owns that). The Network tab keeps the self-test and help only.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local NS = client.env.MuberX
    NS.Services.SetOnline(true)
    T.eq(client.env.MuberXDB.online, true, "the driver starts offering")

    local ui = H.openWindow(client)
    local button = ui.connectButton
    T.ok(button, "the Request a Ride tab has the network toggle")
    T.eq(button.text, "Disconnect", "on the network the toggle offers to disconnect")
    T.ok(not ui.networkButton, "the Network tab no longer carries the toggle")
    T.eq(ui.networkTestButton.points[1][4], 100, "Network Test sits right of Help")

    button:RunScript("OnEnter")
    local tip = client.env.GameTooltip.text or ""
    T.ok(tip:find("Disconnect", 1, true), "the connected tooltip explains disconnecting")
    T.ok(tip:find("offering", 1, true), "the tooltip explains the offering split")

    button:RunScript("OnClick")
    T.ok(not NS.Mesh.Channel.OnNetwork(), "the toggle leaves MuberXMesh")
    T.eq(client.env.MuberXDB.online, false, "leaving stops portal offering")
    T.eq(button.text, "Connect", "off the network the toggle offers to connect")
    button:RunScript("OnEnter")
    tip = client.env.GameTooltip.text or ""
    T.ok(tip:find("Connect", 1, true), "the disconnected tooltip explains connecting")

    -- The 5s maintenance ticker must not silently re-join while disconnected.
    T.settle(world)
    T.ok(not NS.Mesh.Channel.OnNetwork(), "the ticker does not re-join after the toggle leave")

    button:RunScript("OnClick")
    T.ok(NS.Mesh.Channel.OnNetwork(), "the toggle rejoins MuberXMesh")
    T.eq(button.text, "Disconnect", "the label flips back after rejoining")
    T.eq(client.env.MuberXDB.online, false, "rejoining does not restart offering; that stays on Offer Rides")
    T.clean(world)
end)

T.test("table headers carry the status font size and the shared gold", function()
    -- Beta.8 playtest: the table headers rendered one step smaller than the
    -- golden "Portal Service:" status text, and the selection gold triple was
    -- inlined at every call site. Every header now uses the status label's
    -- GameFontNormal size, and the gold rides one shared constant that the
    -- headers, the selection borders and the tab underline all read.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local NS = client.env.MuberX
    local ui = H.openWindow(client)

    T.ok(NS.Constants.GoldColor, "the shared gold constant exists")
    T.eq(NS.Constants.GoldColor[1], 1, "the gold constant is full red")
    T.eq(NS.Constants.GoldColor[2], 0.82, "the gold constant keeps the selection green")
    T.eq(NS.Constants.GoldColor[3], 0, "the gold constant is blue-free")
    T.eq(NS.Constants.GoldCode, "|cffffd100", "the inline gold code matches the constant")

    local headers = {
        { ui.findHeaders[1], "requestRide" },
        { ui.portalHeaders[1], "offerRides" },
        { ui.favHeaders[1], "favorites" },
        { ui.statsHeaders.driver, "statistics" },
    }
    for _, pair in ipairs(headers) do
        local header, tab = pair[1], pair[2]
        T.eq(header.fontObject, "GameFontNormal", tab .. " headers use the status font size")
        T.eq(header.textColor[1], 1, tab .. " headers are gold")
        T.eq(header.textColor[2], 0.82, tab .. " headers keep the selection gold")
        T.eq(header.textColor[3], 0, tab .. " headers are blue-free")
    end
    T.clean(world)
end)

T.test("every table divider leaves a 6px gap before the first data row", function()
    -- Beta.8 playtest: the four table dividers sat 1-5px above the first
    -- data row; the rule is now a 6px gap on every tab. Measured as the
    -- distance from the divider's bottom edge (its 1px texture) to the first
    -- row's top edge.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    injectRequest(client.env.MuberXDB, "Test B", "SW", 5)
    ui:Refresh()

    local findDivider = ui.findHeaderDivider.points[1][5]
    T.eq((findDivider - 1) - ui.driverScroll.points[1][5], 6,
        "the Find divider leaves 6px before the driver list")

    local favDivider = ui.favHeaderDivider.points[1][5]
    T.eq((favDivider - 1) - ui.favScroll.points[1][5], 6,
        "the Favorites divider leaves 6px before the list")

    local statsDivider = ui.statsHeaderDividers.driver.points[1][5]
    T.eq((statsDivider - 1) - ui.statsLines.driver[1].points[1][5], 6,
        "the Stats divider leaves 6px before the first stat row")

    local portalDivider = ui.portalHeaderDivider.points[1][5]
    T.eq((portalDivider - 1) - ui.portalRows[1].holder.points[1][5], 6,
        "the Offer Rides divider leaves 6px before the first portal row")

    T.clean(world)
end)

T.test("selectable data rows light up under the mouse", function()
    -- Beta.8 playtest: the Find driver rows carried the hover highlight; the
    -- Offer Rides request rows and the Favorites rows are data rows too and
    -- join the same pattern (the Find row's white 0.12-alpha HIGHLIGHT
    -- texture, shown on enter, hidden on leave).
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local NS = client.env.MuberX
    local ui = H.openWindow(client)

    H.injectListings(client, { { name = "Thankfulday", prices = { SW = 0, IF = 20, DN = 50 } } })
    ui:Refresh()
    local row = ui.driverRows[1]
    T.ok(row.highlightTex, "the driver row carries a hover highlight")
    row:RunScript("OnEnter")
    T.ok(row.highlightTex.shown, "the driver row lights up on hover")
    row:RunScript("OnLeave")
    T.ok(not row.highlightTex.shown, "the driver row highlight hides on leave")

    injectRequest(client.env.MuberXDB, "Test B", "SW", 5)
    ui:Refresh()
    local requestRow = ui.requestRows[1]
    T.ok(requestRow.mouseEnabled, "the request row takes the mouse")
    T.ok(requestRow.highlightTex, "the request row carries a hover highlight")
    T.eq(requestRow.highlightTex.colorTexture[4], 0.12, "the request highlight matches the Find alpha")
    requestRow:RunScript("OnEnter")
    T.ok(requestRow.highlightTex.shown, "the request row lights up on hover")
    requestRow:RunScript("OnLeave")
    T.ok(not requestRow.highlightTex.shown, "the request row highlight hides on leave")

    NS.Services.ToggleFavorite("Thankfulday")
    ui.tabs.favorites.button:RunScript("OnClick")
    ui:Refresh()
    local favRow = ui.favRows[1]
    T.ok(favRow.mouseEnabled, "the favorites row takes the mouse")
    T.ok(favRow.highlightTex, "the favorites row carries a hover highlight")
    favRow:RunScript("OnEnter")
    T.ok(favRow.highlightTex.shown, "the favorites row lights up on hover")
    favRow:RunScript("OnLeave")
    T.ok(not favRow.highlightTex.shown, "the favorites row highlight hides on leave")

    T.clean(world)
end)

T.test("the Help tooltip explains the commands and the manual sentence leaves the footer", function()
    -- Beta.5 playtest: the Help button's default tooltip ("Click to Help.")
    -- said nothing about what the help looks like, and the "Portal casting,
 -- grouping, and payment remain manual." sentence moved to the bottom of
    -- the Request a Ride tab (ui_find_test pins its new home), leaving the footer
    -- about the network concepts only.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)

    local help = ui.networkHelpButton
    T.ok(help, "the Network tab stores the Help button handle")
    help:RunScript("OnEnter")
    local tip = client.env.GameTooltip.text or ""
    T.ok(tip:find("slash-command", 1, true), "the tooltip names what help prints: " .. tip)

    T.ok(ui.networkFooter, "the Network tab stores the footer handle")
    T.ok(ui.versionLabel, "the Diagnostics section stores a version label handle")
    T.eq(ui.versionLabel.text, "Installed version: " .. client.env.MuberX.Constants.Version, "the version label reads the installed version")
    T.ok(ui.versionLabel.points[1][5] > ui.networkFooter.points[1][5], "the version label sits above the footer")
    T.ok(not ui.networkFooter.text:find("remain manual", 1, true),
        "the manual sentence left the footer")
    T.ok(ui.networkFooter.text:find("second MuberX client", 1, true),
        "the footer keeps the network concepts")
    T.clean(world)
end)

T.test("the Diagnostics Debug button runs the /muberx debug report", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)

    T.ok(ui.debugButton, "the Diagnostics section stores a Debug button handle")
    T.eq(ui.debugButton.text, "Debug", "the button reads Debug")
    T.eq(ui.debugButton.points[1][4], 306, "the Debug button sits right of Peers")
    T.eq(ui.debugButton.points[1][5], ui.networkHelpButton.points[1][5],
        "the Debug button shares the Diagnostics button row")

    ui.debugButton:RunScript("OnClick")
    local seen = false
    for _, text in ipairs(world:visibleTexts()) do
        if text:find("Realm identity:", 1, true) then seen = true end
    end
    T.ok(seen, "clicking Debug prints the same realm identity line as /muberx debug")

    ui.debugButton:RunScript("OnEnter")
    local tip = client.env.GameTooltip.text or ""
    T.ok(tip:find("/muberx debug", 1, true), "the Debug tooltip names the slash command it runs: " .. tip)
    T.clean(world)
end)

T.test("the Diagnostics Peers button runs the /muberx peers report", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)

    T.ok(ui.peersButton, "the Diagnostics section stores a Peers button handle")
    T.eq(ui.peersButton.text, "Peers", "the button reads Peers")
    T.eq(ui.peersButton.points[1][4], 218, "the Peers button sits right of Network Test")
    T.eq(ui.peersButton.points[1][5], ui.debugButton.points[1][5],
        "the Peers button shares the Diagnostics button row")

    ui.peersButton:RunScript("OnClick")
    local seen = false
    for _, text in ipairs(world:visibleTexts()) do
        if text:find("MuberX directory:", 1, true) then seen = true end
    end
    T.ok(seen, "clicking Peers prints the same directory line as /muberx peers")

    ui.peersButton:RunScript("OnEnter")
    local tip = client.env.GameTooltip.text or ""
    T.ok(tip:find("/muberx peers", 1, true), "the Peers tooltip names the slash command it runs: " .. tip)
    T.clean(world)
end)

T.test("the window is 1280x720 and content fits inside", function()
    -- The 860x600 window crowded every column once the favorites list and the
    -- request box arrived; the resize batch moves to an exact
    -- 1280x720 and redistributes the columns inside it.
    local world = T.newWorld()
    local driver = world:addClient("M", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(driver)

    T.eq(ui.frame.width, 1280, "window width")
    T.eq(ui.frame.height, 720, "window height")
    T.eq(ui.tabs.requestRide.content.width, 1252, "content width")
    T.eq(ui.tabs.requestRide.content.height, 644, "content height")
end)

T.test("the window content spans the full width", function()
    -- , playtest: the old window underused its width. Every
    -- Find list element ended short of the Scan column, and the Offer Rides
    -- separator, the request rows and the Network text ended at that same
    -- short boundary. The content now reaches x=1240 (a 12px right margin
    -- inside the 1252px content frame) and Scan shares the city filter row,
    -- right-aligned (user suggestion ).
    local world = T.newWorld()
    local driver = world:addClient("M", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(driver)

    -- Scan: same row as the city filters, right-aligned to the right margin.
    local all = ui.filterButtons[1]
    local scan = ui.scanButton
    T.ok(scan, "the Scan button handle is kept for the refresh path")
    T.eq(scan.points[1][1], "TOPLEFT", "Scan anchors to the content")
    T.eq(scan.points[1][2], ui.tabs.requestRide.content, "Scan anchors to the Find content")
    T.eq(scan.points[1][5], -6, "Scan sits on the filter row")
    T.eq(scan.points[1][5], all.button.points[2][5], "Scan shares the All button's row")
    T.eq(scan.width, 76, "Scan width")
    T.eq(scan.points[1][4] + scan.width, 1240, "Scan's right edge reaches the right margin")

    -- Status bubble: the presence dot and text inside one top-right
    -- bubble, with the Connect/Disconnect toggle chaining left of it.
    T.eq(ui.statusDot.width, 12, "the bubble dot is 12px")
    T.eq(ui.statusDot.height, 12, "the bubble dot is square")
    T.eq(ui.statusDot.points[1][1], "LEFT", "the dot anchors by its left edge")
    T.eq(ui.statusDot.points[1][2], ui.statusPill, "the dot anchors to the bubble")
    T.eq(ui.statusDot.points[1][5], 0, "the dot shares the bubble's vertical centre")
    T.eq(ui.statusPillText.points[1][2], ui.statusDot, "the bubble text chains right of the dot")
    T.eq(ui.connectButton.points[1][1], "TOPLEFT", "the toggle anchors to the Settings content")
    T.eq(ui.connectButton.points[1][4], 12, "the toggle sits on the left margin")
    T.eq(ui.connectButton.points[1][5], ui.settingsSectionHeaders.Network.points[1][5] - 20,
        "the toggle leads the Network section, 20px below its header")

    -- Find list: the scroll area, the rows and the columns reach the margin.
    T.eq(ui.driverScroll.width, 1228, "the driver list spans the content width")
    H.injectListings(driver, { { name = "Thankfulday", prices = { SW = 0, IF = 20, DN = 50 } } })
    ui:Refresh()
    local row = ui.driverRows[1]
    T.eq(row.width, 1228, "the driver row spans the content width")
    T.eq(row.nameText.width, 232, "the name column fits the 25-char Forever name cap")
    T.eq(row.zoneText.points[1][4], 240, "the zone column starts after the widened name")
    T.eq(row.zoneText.width, 200, "the zone column is tightened while still carrying the longest zone names")
    T.eq(row.cells[3].icon.points[1][4], 448 + 2 * 62, "the third portal cell keeps the tighter pitch")

    -- Offer Rides: the request separator spans the content width.
    T.eq(ui.requestSeparator.width, 1228, "the request separator spans the content width")

    -- Request rows: the label widens and Accept/Decline shift right, inside
    -- the row.
    injectRequest(driver.env.MuberXDB, "Test B", "SW", 5)
    ui:Refresh()
    -- the request label is sized to its measured text and the answer
    -- buttons anchor to its right edge, so they travel with the text
    -- instead of pinning to the row's right margin.
    local requestRow = ui.requestRows[1]
    T.eq(requestRow.label.width, math.ceil(requestRow.label:GetStringWidth()),
        "the request label is sized to its measured text")
    T.eq(requestRow.ratingIcon.points[1][2], requestRow.label, "the rating star follows the label")
    T.eq(requestRow.accept.points[1][1], "LEFT", "Accept anchors to the rating text edge")
    T.eq(requestRow.accept.points[1][2], requestRow.ratingText, "Accept follows the star pair on pending rows")
    T.eq(requestRow.accept.points[1][3], "RIGHT", "Accept sits right of the rating text")
    T.eq(requestRow.accept.points[1][4], 12, "Accept sits 12px after the rating text")
    T.eq(requestRow.decline.points[1][1], "LEFT", "Decline anchors to the label row")
    T.eq(requestRow.decline.points[1][2], requestRow.accept, "Decline anchors to Accept")

    -- Network: the status lines span the content width.
    T.eq(ui.networkLines[1].width, 1228, "the network status lines span the content width")

    T.clean(world)
end)

T.test("the Offer Rides tab carries a gold (N) counter with the total request count", function()
    -- , feedback: the red corner badge read as an error state;
    -- the count now reads as a gold "(N)" beside the tab label instead.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    local counter = ui.tabs.offerRides.countLabel
    T.ok(counter, "the counter exists")
    T.ok(not counter.shown, "no counter with zero requests")

    injectRequest(client.env.MuberXDB, "Test B", "SW", 5)
    ui:Refresh()
    T.ok(counter.shown, "counter appears with a pending request")
    T.eq(tostring(counter.text), "(1)", "counter counts one pending request")

    injectRequest(client.env.MuberXDB, "Test C", "IF", 0)
    ui:Refresh()
    T.eq(tostring(counter.text), "(2)", "counter counts two pending requests")

    -- Answering one keeps the count: accepted rides still need casting
    -- and payment, so the tab counts accepted plus pending. (The accept
    -- flow itself is covered end-to-end by the two-client round-trip
    -- test; here we only need the DB state to change.)
    local pending = client.env.MuberX.Services.PendingIncoming()
    pending[1].status = "Accepted"
    ui:Refresh()
    T.eq(tostring(counter.text), "(2)", "counter keeps the total after one request is answered")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- Main window basics
-- ---------------------------------------------------------------------------

T.test("close button hides the window even during combat lockdown", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)
    T.ok(ui.frame:IsShown(), "window open")

    client.env.SetInCombatLockdownForTests(true)
    ui.closeButton:RunScript("OnClick")
    T.ok(not ui.frame:IsShown(), "closing hides the plain window frame even in combat")
    T.clean(world)
end)

T.test("the window shows the template's close button, not a duplicate", function()
    -- the addon wires the template's own CloseButton
    -- (UIPanelCloseButtonDefaultAnchors, sized and anchored by its own
    -- OnLoad mixin) with a combat-gated OnClick, and leaves the
    -- template-provided anchors and art alone.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)

    T.ok(ui.frame.CloseButton, "the template ships a CloseButton")
    T.ok(ui.frame.CloseButton:IsShown(), "the template's close button is shown, not hidden")
    T.eq(ui.closeButton, ui.frame.CloseButton,
        "the addon wires the template's button instead of drawing its own")
    T.clean(world)
end)

T.test("main frame sits above other addon frames (DIALOG strata)", function()
    -- Beta.5 playtest: other addons covered the MuberX frame because
    -- it inherited the default MEDIUM strata. The resize batch
    -- raises it one more step: DIALOG puts it above addon frames that also
    -- climbed to HIGH, below only Blizzard's FULLSCREEN and TOOLTIP layers.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)
    T.eq(ui.frame.strata, "DIALOG", "main frame uses DIALOG strata")
    T.clean(world)
end)

T.test("a failing minimap refresh cannot take down the panel refresh", function()
    -- UI:Refresh() pcall-wraps the minimap refresh, so one
    -- widget's failure can never abort the tab refreshes again (the
    -- single-point-of-failure pattern).
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)
    H.injectListings(client, { { name = "Test A", prices = { SW = 5 } } })
    ui:Refresh()

    local minimap = client.env.MuberX.MinimapButton
    local original = minimap.Refresh
    minimap.Refresh = function() error("simulated widget failure") end
    local ok = pcall(function() ui:Refresh() end)
    minimap.Refresh = original
    T.ok(ok, "UI:Refresh survives a broken minimap widget")
    -- RefreshRequestRide ran to completion after the pcall: the listing row is
    -- populated and the empty state resolved.
    T.ok(ui.driverRows[1].shown, "the listing row still updates")
    T.ok(not ui.emptyState.shown, "the empty state still resolves")
    T.clean(world)
end)

-- regression: opening the window must complete the whole build. The
-- original trigger (a FontString carrying an OnClick, rejected by the real
-- client with "script type not supported by this object", aborting UI:Show
-- midway so the Network tab was never created) disappeared with the
-- last-price label it protected; the build-completion pins stay so any
-- future widget that aborts the build mid-way fails here.

T.test("the Offer Rides requests section names its empty case", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("offerRides")
    T.ok(ui.requestsEmpty, "the requests section stores an empty-state label")
    T.eq(ui.requestsEmpty.shown, true, "the empty label shows with no requests")
    T.eq(ui.requestsEmpty.text, "No requests yet. Riders will appear here when they ask for a portal.",
        "the empty label says riders will appear when they ask")
    T.eq(ui.requestsEmpty.width, 1228, "the empty label spans the requests band")
    T.clean(world)
end)

T.test("opening the window builds every tab including Network", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = { 10059 } })
    T.settle(world)
    local ui = H.openWindow(client)
    T.ok(ui.frame and ui.frame.shown, "the window is shown")
    T.ok(ui.tabs and ui.tabs.requestRide, "the Request a Ride tab is built")
    T.ok(ui.tabs and ui.tabs.offerRides, "the Offer Rides tab is built")
    T.ok(ui.tabs and ui.tabs.settings, "the Settings tab is built (build not aborted midway)")
    T.ok(#ui.portalRows > 0, "the portal rows are built")
    T.clean(world)
end)
