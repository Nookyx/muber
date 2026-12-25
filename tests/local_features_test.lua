-- W-17: here-only filter, Stats history, and the MUB-122 removals.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 }

T.test("MUB-122: no benchmark and no batch accept remain", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    T.eq(client.env.Muber.Services.BenchmarkPrice, nil, "the benchmark is removed")
    T.eq(client.env.Muber.Services.BatchAcceptRequests, nil, "batch accept is removed")
    T.clean(world)
end)

T.test("W-17: here-only hides the Elsewhere group", function()
    local world = T.newWorld()
    local client = world:addClient("Solo") -- Stormwind City
    T.settle(world)
    local NS = client.env.Muber
    client.env.SlashCmdList.MUBER("")
    local ui = client.env.Muber.UI
    NS.State.listings = {}
    local function add(name, zone)
        NS.State.listings[NS.Util.NameKey(name)] = { name = name, zone = zone, prices = { SW = 1 }, seen = NS.Util.Now() }
    end
    add("Here Mage", "Stormwind City")
    add("Away Mage", "Ironforge")
    ui.findHereOnly = true
    ui:Refresh()
    T.eq(#ui.findVisible, 1, "here-only keeps only the local driver")
    T.eq(ui.findVisible[1], "Here Mage", "the local driver remains")
    T.clean(world)
end)

T.test("W-17: Stats shows ride history (the On Muber directory is gone)", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.Muber
    client.env.SlashCmdList.MUBER("")
    local ui = client.env.Muber.UI
    client.env.MuberDB.outgoing = {
        { mage = "Seed Mage", portalCode = "SW", status = "Accepted", price = 2 },
    }
    NS.State.presence = { seed = { name = "Seed Mage", zone = "Stormwind City", level = 60 } }
    ui:RefreshStats()
    T.ok(ui.statsExtraLines[1].text:find("Ride: Seed Mage", 1, true), "history names the ride")
    T.ok(not ui.statsExtraLines[2].shown, "no second extra line: the presence directory is removed")
    T.clean(world)
end)
