-- Find request box tests (MUB-125): the two-column portal check list
-- and the Muber Eats column, plus the column-heading visibility rule.

local T = ...

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

-- Inject listings directly (the beacon path is covered by the network
-- tests), replacing any previous injections so each scenario starts clean.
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

T.test("the request box lists portals left and Muber Eats right, packed from the first row", function()
    -- Portal rows run top to down under the gold "Portal" heading and the
    -- Muber Eats checks run top to down under the gold "Muber Eats"
    -- heading, split by a vertical hairline. A lone water takes the first
    -- eats row, like the portal rows pack by offer order.
    local world = T.newWorld()
    local customer = world:addClient("B")
    T.settle(world)
    injectListings(customer, {
        { name = "Mage One", prices = { DN = 3 }, water = "2" },
    })
    local ui = openWindow(customer)
    ui.mageRows[1]:RunScript("OnClick")
    T.ok(ui.portalHeading.shown, "the Portal heading shows with a selection")
    T.ok(ui.eatsHeading.shown, "the Muber Eats heading shows with a selection")
    T.ok(ui.requestColumnDivider.shown, "the column divider shows with a selection")
    T.eq(ui.requestPortalRows[1].check.points[1][4], 24, "the portal check sits on the box inset")
    T.eq(ui.requestPortalRows[1].check.points[1][5], -498, "the first portal row sits under its heading")
    T.ok(ui.requestPortalRows[1].label.text:find("Darnassus", 1, true), "the portal row names the city in full")
    T.eq(ui.waterCheck.points[1][4], 346, "the lone water check takes the Muber Eats column, directly right of the portals")
    T.eq(ui.waterCheck.points[1][5], -498, "a lone water takes the first eats row")
    T.eq(ui.requestButton.points[1][4], 470, "the request button sits right of the driver line")
    T.eq(ui.requestButton.points[1][5], -462, "the request button shares the driver line row at the top of the box")
    T.eq(ui.requestColumnDivider.points[1][4], 332, "the hairline sits between the portal rows and the Muber Eats column")
    T.ok(not ui.noEatsLabel.shown, "the no-offer note hides while water is offered")
    injectListings(customer, {
        { name = "Mage One", prices = { DN = 3 }, food = "0", water = "2" },
    })
    ui:Refresh()
    T.eq(ui.foodCheck.points[1][5], -498, "food takes the first eats row when both are offered")
    T.eq(ui.waterCheck.points[1][5], -526, "water takes the second eats row when both are offered")
    -- A driver offering neither Food nor Water gets the note in the
    -- Muber Eats column instead of an empty column.
    injectListings(customer, {
        { name = "Mage One", prices = { DN = 3 } },
    })
    ui:Refresh()
    T.ok(ui.noEatsLabel.shown, "the no-offer note shows when neither Food nor Water is offered")
    T.ok(ui.noEatsLabel.text:find("No Food/Water offered", 1, true), "the note reads No Food/Water offered")
    T.eq(ui.noEatsLabel.points[1][4], 346, "the note sits in the Muber Eats column")
    T.clean(world)
end)

T.test("the latest request and rate row sit clear of the portal rows", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    T.eq(ui.requestPortalRows[2].check.points[1][5], -526, "portal rows run at a 28px pitch")
    T.eq(ui.requestPortalRows[3].check.points[1][5], -554, "the third portal row ends well above the latest request")
    T.eq(ui.outgoingInfo.points[1][5], -594, "the latest request sits clear below the portal rows")
    T.eq(ui.requestAgainButton.points[1][5], -590, "the Request again button rides the latest-request line")
    T.eq(ui.rateLabel.points[1][5], -616, "the rate row sits below the latest request")
    T.eq(ui.rateStars[1].points[1][5], -613, "the stars sit with the rate row")
    T.ok(ui.rateStars[1].points[1][5] - 20 > -634, "the stars still clear the box bottom")
    T.eq(ui.requestBox.borders[2].points[1][5], -634, "the box bottom contains the rate row")
    T.eq(ui.manualNote.points[1][5], -638, "the manual note sits below the grown box")
    T.clean(world)
end)

T.test("MUB-86: the golden Select Portal label shows only with a mage selected", function()
    -- MUB-81 added the golden "Select Portal and optional Services:" label as
    -- a fixed second row. The beta.6 playtest asked for it to appear only
    -- when there is a driver to pick a portal from: with no selection the
    -- label hides, selecting a listing shows it, and a selection that stops
    -- resolving (the listing withdraws) hides it again.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    injectListings(client, {
        { name = "Mage One", prices = { SW = 5 } },
    })
    local ui = openWindow(client)

    -- No selection: the label is hidden and the driver line still prompts.
    T.eq(ui.selectedMage, nil, "no mage is selected yet")
    T.ok(not ui.portalHeading.shown, "the Portal heading hides with no selection")
    T.ok(not ui.eatsHeading.shown, "the Muber Eats heading hides with no selection")

    -- Selecting the listing (OnClick sets selectedMage and refreshes) shows it.
    ui.mageRows[1]:RunScript("OnClick")
    T.eq(ui.selectedMage, "Mage One", "the mage is selected")
    T.ok(ui.portalHeading.shown, "the Portal heading shows with a selection")
    T.ok(ui.eatsHeading.shown, "the Muber Eats heading shows with a selection")

    -- The listing withdraws: the selection stops resolving and the next
    -- refresh hides the label again.
    injectListings(client, {})
    ui:Refresh()
    T.ok(not ui.portalHeading.shown, "the Portal heading hides when the listing withdraws")

    T.clean(world)
end)

T.test("picking a city filter first preselects that city when a driver is chosen", function()
    -- The filter preselect is not tied to the filter click order: choosing
    -- the driver after the filter ticks the filter city's check, so the
    -- request box opens on the city the rider already narrowed to.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    injectListings(client, {
        { name = "SW Mage", prices = { SW = 5 } },
        { name = "IF Mage", prices = { IF = 3 } },
    })
    ui:Refresh()
    ui.filterButtons[2].button:RunScript("OnClick") -- SW, before any selection
    T.eq(ui.selectedPortal, nil, "no portal is ticked before a driver is chosen")
    ui.mageRows[1]:RunScript("OnClick")
    T.eq(ui.selectedMage, "SW Mage", "the filtered driver is selected")
    T.eq(ui.selectedPortal, "SW", "the filter city preselects on driver choice")
    T.ok(ui.requestPortalRows[1].check.checked, "the SW portal check is ticked")
    T.clean(world)
end)
