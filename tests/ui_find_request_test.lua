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
    T.eq(ui.waterCheck.points[1][4], 634, "the lone water check takes the Muber Eats column")
    T.eq(ui.waterCheck.points[1][5], -498, "a lone water takes the first eats row")
    T.eq(ui.requestButton.points[1][4], 430, "the request button sits between the columns")
    T.eq(ui.requestButton.points[1][5], -528, "the request button centres on the rows")
    injectListings(customer, {
        { name = "Mage One", prices = { DN = 3 }, food = "0", water = "2" },
    })
    ui:Refresh()
    T.eq(ui.foodCheck.points[1][5], -498, "food takes the first eats row when both are offered")
    T.eq(ui.waterCheck.points[1][5], -528, "water takes the second eats row when both are offered")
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
