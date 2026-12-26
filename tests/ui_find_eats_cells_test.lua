-- MUB-126: Food/Water icons and prices fit into the Portals column of
-- the available mages table, as extra icon-plus-price cells after the
-- offered portals.

local T = ...

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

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

T.test("MUB-126: food and water ride as extra cells after the portal cells", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    injectListings(client, {
        { name = "Full Mage", prices = { SW = 5, IF = 3, DN = 2 }, food = "2", water = "0" },
    })
    local ui = openWindow(client)
    local row = ui.mageRows[1]
    T.eq(#row.cells, 5, "the row builds five cells: three portals, food, water")
    T.ok(row.cells[4].icon.shown, "the food cell shows")
    T.ok(row.cells[5].icon.shown, "the water cell shows")
    T.eq(row.cells[4].icon.points[1][4], 366 + 3 * 62, "food takes the fourth cell")
    T.eq(row.cells[5].icon.points[1][4], 366 + 4 * 62, "water takes the fifth cell")
    local gold = client.env.Muber.Constants.GoldCode
    T.eq(row.cells[4].price.text, gold .. "2g|r", "food carries its price in gold")
    T.eq(row.cells[5].price.text, client.env.Muber.Theme.PositiveCode() .. "FREE|r",
        "a zero-priced water renders FREE")
    T.eq(row.cells[4].icon.texture, client.env.Muber.Constants.MuberEatsIcons.Food,
        "the food cell uses the food icon")
    T.eq(row.cells[5].icon.texture, client.env.Muber.Constants.MuberEatsIcons.Water,
        "the water cell uses the water icon")

    -- Hovering an eats cell names the service, like portal cells name cities.
    row.cells[4].hover:RunScript("OnEnter")
    T.ok((client.env.GameTooltip.text or ""):find("Food", 1, true), "the food cell tooltip names Food")
    row.cells[5].hover:RunScript("OnEnter")
    T.ok((client.env.GameTooltip.text or ""):find("Water", 1, true), "the water cell tooltip names Water")
    T.clean(world)
end)

T.test("MUB-126: eats cells pack into the first free slots", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    -- One portal plus water only: water takes the second cell, not a
    -- fixed food slot.
    injectListings(client, {
        { name = "Water Mage", prices = { SW = 5 }, water = "1" },
    })
    local ui = openWindow(client)
    local row = ui.mageRows[1]
    T.ok(row.cells[1].icon.shown, "the portal cell shows")
    T.ok(row.cells[2].icon.shown, "water packs into the first free cell")
    T.eq(row.cells[2].icon.texture, client.env.Muber.Constants.MuberEatsIcons.Water,
        "the packed cell is the water icon")
    T.ok(not row.cells[3].icon.shown, "no third cell without an offer")

    -- Neither service offered: no eats cells at all.
    injectListings(client, {
        { name = "Portal Mage", prices = { SW = 5, IF = 3 } },
    })
    ui:Refresh()
    row = ui.mageRows[1]
    T.ok(not row.cells[3].icon.shown, "no third cell when nothing extra is offered")
    T.clean(world)
end)

T.test("MUB-126: the note column moves right but keeps the full 48-char note", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    injectListings(client, {
        { name = "Full Mage", prices = { SW = 5 }, food = "1", water = "1", note = ("x"):rep(48) },
    })
    local ui = openWindow(client)
    local row = ui.mageRows[1]
    T.eq(row.noteText.points[1][4], 690, "the note column follows the five cells")
    T.eq(row.noteText.width, 430, "the note column keeps its width")
    T.eq(row.noteText.text, ("x"):rep(48), "a wire-max note still renders in full")
    T.eq(row.ratingIcon.points[1][4], 1128, "the rating column tightens right of the note")
    T.eq(row.favButton.points[1][4], 1196, "the favorite toggle tightens right of the rating")
    T.eq(row.ratingText.text, "No rating", "the unrated placeholder tightens to fit")
    T.clean(world)
end)
