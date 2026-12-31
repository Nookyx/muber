-- Request a Ride tab selection tests: the portal check list on selection, the
-- Request Portal enable rule, selection clearing, and the two-client
-- request round-trip. Extracted from ui_find_test.lua; the helpers are
-- duplicated here on purpose so the files stay independent.

local T, H = ...


T.test("selecting a row shows the portal check list, unchecked until a portal is picked", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)

    H.injectListings(client, {
        { name = "Test A", prices = { SW = 5, IF = 3 } },
    })
    ui:Refresh()
    local row = ui.driverRows[1]
    row:RunScript("OnClick")
    T.eq(ui.selectedDriver, "Test A", "click selects the driver")
    T.ok(row.border.parts[1].shown, "selected row shows its gold border")
    T.ok(ui.requestPortalRows[1].check.shown, "first portal check visible")
    T.eq(ui.requestPortalRows[1].portalCode, "SW", "first portal is SW")
    T.ok(ui.requestPortalRows[1].label.text:find("Stormwind", 1, true), "the portal row names the city in full")
    T.ok(ui.requestPortalRows[1].label.text:find("5g", 1, true), "the portal row carries its price")
    T.eq(ui.selectedPortal, nil, "portals start unchecked on a fresh selection")
    T.ok(not ui.requestPortalRows[1].check.checked, "no portal check starts ticked")
    T.eq(ui.requestButton.enabled, false, "the request button is disabled until a portal is checked")
    T.ok(ui.requestButton.shown, "the disabled button stays visible")

    -- Clicking the second portal check switches the selection exclusively.
    ui.requestPortalRows[2].check:RunScript("OnClick")
    T.eq(ui.selectedPortal, "IF", "portal check selects its portal")
    T.ok(not ui.requestPortalRows[1].check.checked, "first check unticks")
    T.ok(ui.requestPortalRows[2].check.checked, "second check ticks")
    T.eq(ui.requestButton.enabled, true, "checking a portal enables the request button")

    -- The request button sends with the destination; removed the tip
    -- rider, so the request carries the listing's IF price (3).
    ui.requestButton:RunScript("OnClick")
    T.eq(#client.env.MuberXDB.outgoing, 1, "an outgoing request was recorded")
    T.eq(client.env.MuberXDB.outgoing[1].portalCode, "IF", "the request carries the chosen destination")
    T.eq(client.env.MuberXDB.outgoing[1].price, 3, "the request carries the listed price")
    T.ok(ui.outgoingInfo.text:find("Latest request", 1, true), "the latest-request line updates")
    T.ok(ui.outgoingInfo.text:find("|cff3FC7EB", 1, true), "the line carries the driver blue name")
    T.ok(ui.outgoingInfo.text:find("Ironforge", 1, true), "the line names the destination")
    T.ok(ui.outgoingInfo.text:find("Pending", 1, true), "the line shows the pending status")

    -- color round: the outgoing request status follows the calm
    -- palette (soft green accepted, dusty rose declined).
    client.env.MuberXDB.outgoing[1].status = "Accepted"
    ui:Refresh()
    T.ok(ui.outgoingInfo.text:find("78c778", 1, true), "Accepted shows the soft green status")
    client.env.MuberXDB.outgoing[1].status = "Declined"
    ui:Refresh()
    T.ok(ui.outgoingInfo.text:find("cc7777", 1, true), "Declined shows the dusty rose status")
    T.clean(world)
end)

-- the request button must not be actionable without an offering driver
-- selected. The playtest asked for the button to be hidden
-- entirely instead of greyed: a disabled button still drew a dead grey block
-- inside the request box. RefreshRequestRide shows it only with a selection; the
-- OnClick guard stays as defense for every path a hidden button could still
-- take. Show/Hide is not combat-protected, so no lockdown deferral is needed.

T.test("the Request Portal button stays visible but disabled until a portal is checked", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)

    -- No selection: the button is visible but disabled, and the guard
    -- refuses the click as defense.
    T.ok(not ui.requestButton.shown, "Request Portal stays hidden with no selection")
    T.eq(ui.requestButton.enabled, false, "Request Portal is disabled with no selection")
    ui.requestButton:RunScript("OnClick")
    T.eq(#client.env.MuberXDB.outgoing, 0, "the guard refuses the click as defense")

    -- Selecting a driver alone still leaves the button disabled: portals
    -- start unchecked and only a checked portal enables it.
    H.injectListings(client, { { name = "Test A", prices = { SW = 5 } } })
    ui:Refresh()
    ui.driverRows[1]:RunScript("OnClick")
    T.eq(ui.requestButton.enabled, false, "a driver selection alone does not enable the button")
    T.ok(ui.requestButton.shown, "Request Portal shows once a driver is selected")

    -- Checking a portal enables it, and the click sends the request.
    ui.requestPortalRows[1].check:RunScript("OnClick")
    T.eq(ui.requestButton.enabled, true, "checking a portal enables the button")
    ui.requestButton:RunScript("OnClick")
    T.eq(#client.env.MuberXDB.outgoing, 1, "the enabled button sends the request")
    T.clean(world)
end)

T.test("an expired or filtered-out selection clears itself", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)
    local NS = client.env.MuberX

    H.injectListings(client, { { name = "Test A", prices = { SW = 5, IF = 3 } } })
    ui:Refresh()
    ui.driverRows[1]:RunScript("OnClick")
    T.eq(ui.selectedDriver, "Test A", "selection made")

    -- The listing expires: the selection must clear on the next refresh.
    local key = NS.Util.NameKey("Test A")
    NS.State.listings[key].seen = NS.Util.Now() - (NS.Constants.ListingTTL + 1)
    ui:Refresh()
    T.eq(ui.selectedDriver, nil, "expired selection clears")
    T.eq(ui.selectedPortal, nil, "expired destination clears")
    -- the button follows the selection back down and hides.
    T.eq(ui.requestButton.enabled, false, "the request button disables again with the selection")

    -- Fresh listing, select again, then hide it behind the filter.
    NS.State.listings[key].seen = NS.Util.Now()
    ui:Refresh()
    ui.driverRows[1]:RunScript("OnClick")
    T.eq(ui.selectedDriver, "Test A", "selection restored")
    T.eq(ui.selectedPortal, nil, "re-selecting the driver leaves portals unchecked")
    ui.filterButtons[2].button:RunScript("OnClick") -- SW filter; listing offers SW, stays
    T.eq(ui.selectedPortal, "SW", "SW filter keeps the SW selection")
    ui.filterButtons[3].button:RunScript("OnClick") -- IF filter... listing offers IF too
    T.eq(ui.selectedPortal, "IF", "IF filter keeps the IF selection")

    -- A listing that does not offer the filter city loses its selection.
    NS.State.listings[key].prices = { SW = 5 }
    ui.filterButtons[3].button:RunScript("OnClick") -- IF filter, no longer offered
    T.eq(ui.selectedDriver, nil, "selection clears when the filter hides the portal")
    T.eq(ui.findFilter, "IF", "the filter itself stays selected")
    T.clean(world)
end)

-- the request button must not be actionable without an offering driver
-- selected. The playtest asked for the button to be hidden
-- entirely instead of greyed: a disabled button still drew a dead grey block
-- inside the request box. RefreshRequestRide shows it only with a selection; the
-- OnClick guard stays as defense for every path a hidden button could still
-- take. Show/Hide is not combat-protected, so no lockdown deferral is needed.

T.test("a max-length Forever name renders in full", function()
    -- Forever's character creation caps each name field at 12 letters
    -- (letters="12" in the client's own CharacterCreate XML for both the
    -- first-name and surname boxes), so the longest display name is
    -- 12 + 1 space + 12 = 25 chars. The name column is sized for that
    -- cap and the row text never truncates a name.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)
    H.injectListings(client, { { name = "Threlvastrin Dunquorathen", prices = { SW = 5 } } })
    ui:Refresh()

    local row = ui.driverRows[1]
    T.ok(row.nameText.text:find("Threlvastrin Dunquorathen", 1, true),
        "the 25-char max-length name renders in full")
    T.eq(row.nameText.text, "|cff3FC7EBThrelvastrin Dunquorathen|r",
        "the rendered name carries no ellipsis or cut")
    T.eq(row.nameText.wordWrap, false, "the name text never wraps to a second line")
    T.clean(world)
end)

T.test("driver rows list peers and a request round-trips through the window", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    driver.env.MuberX.Services.SetOnline(true)
    T.settle(world)

    -- The rider opens the window and sees the driver listed.
    local ui = H.openWindow(rider)
    local row = ui.driverRows[1]
    T.ok(row.shown, "driver row visible")
    T.ok(row.nameText.text:find("Test A", 1, true), "row names the driver")

    -- Select the driver and request Stormwind. : no offer box anymore;
    -- the request carries the driver's advertised SW price (the default, 1g).
    row:RunScript("OnClick")
    T.eq(ui.selectedDriver, "Test A")
    ui.requestPortalRows[1].check:RunScript("OnClick")
    T.eq(ui.selectedPortal, "SW")
    ui.requestButton:RunScript("OnClick")
    T.settle(world)
    T.eq(#driver.env.MuberXDB.incoming, 1, "driver received the request")

    -- The driver opens the window: the request waits on the Offer Rides tab.
    local driverUI = H.openWindow(driver)
    T.ok(driverUI.tabs.offerRides.countLabel.shown, "the tab counter hints at the pending request")
    driverUI:SelectTab("offerRides")
    local requestRow = driverUI.requestRows[1]
    T.ok(requestRow.shown, "request row visible")
    T.ok(requestRow.label.text:find("Test B", 1, true), "request row names the rider")
    T.ok(requestRow.label.text:find("Stormwind", 1, true), "request row names the destination")
    T.ok(requestRow.label.text:find("1g", 1, true), "request row shows the claimed price")
    requestRow.accept:RunScript("OnClick")
    T.settle(world)
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Accepted")
    T.clean(world)
end)

