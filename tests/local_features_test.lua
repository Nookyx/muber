-- W-17: benchmark, batch accept, here-only filter, Stats history.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 }

T.test("W-17: benchmark takes the median advertised price", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.Muber
    NS.State.listings = {}
    local function add(name, price)
        NS.State.listings[NS.Util.NameKey(name)] = { name = name, zone = "Stormwind City", prices = { SW = price }, seen = NS.Util.Now() }
    end
    add("Cheap", 1)
    add("Mid", 2)
    add("Dear", 5)
    local price, count = client.env.Muber.Services.BenchmarkPrice("SW")
    T.eq(price, 2, "the median of 1, 2, 5 is 2")
    T.eq(count, 3, "three drivers offer the destination")
    T.clean(world)
end)

T.test("W-17: batch accept enqueues every pending request", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)
    T.ok(mage.env.Muber.Services.SetOnline(true))
    T.settle(world)
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(#mage.env.MuberDB.incoming, 1, "one request lands")
    T.eq(mage.env.Muber.Services.BatchAcceptRequests(), 1, "batch accepts the pending request")
    T.settle(world)
    T.eq(mage.env.MuberDB.incoming[1].status, "Accepted", "the batch-accepted request is accepted on delivery")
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

T.test("W-17: Stats shows ride history and the Muber directory", function()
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
    T.ok(ui.statsExtraLines[2].text:find("On Muber: Seed Mage", 1, true), "directory names the presence entry")
    T.clean(world)
end)
