-- W-16: Find search, price filter, and keyboard navigation.

local T = ...

local function setup(client)
    client.env.SlashCmdList.MUBERX("")
    return client.env.MuberX.UI
end

T.test("W-16: search narrows by name and zone, case-insensitively", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.MuberX
    local ui = setup(client)
    NS.State.listings = {}
    local function add(name, zone, price)
        NS.State.listings[NS.Util.NameKey(name)] = { name = name, zone = zone, prices = { SW = price }, seen = NS.Util.Now() }
    end
    add("Aldric Moonwhisper", "Stormwind City", 5)
    add("Brianna Stormfall", "Elwynn Forest", 1)
    ui:Refresh()
    T.eq(#ui.driverRows, 2, "both drivers render before search")
    NS.State.listings = NS.State.listings -- keep
    ui.findSearchQuery = "stormfall"
    ui:Refresh()
    T.eq(#ui.findVisible, 1, "search by name leaves one driver")
    T.eq(ui.findVisible[1], "Brianna Stormfall", "the matching driver remains")
    ui.findSearchQuery = "elwynn"
    ui:Refresh()
    T.eq(#ui.findVisible, 1, "search by zone leaves one driver")
    T.eq(client.env.MuberXDB.settings.findSearch, nil, "the search text is runtime-only, never saved")
    T.clean(world)
end)

T.test("W-16: price filter Any, Free, and ceilings use the cheapest offer", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.MuberX
    local ui = setup(client)
    NS.State.listings = {}
    local function add(name, price)
        NS.State.listings[NS.Util.NameKey(name)] = { name = name, zone = "Stormwind City", prices = { SW = price }, seen = NS.Util.Now() }
    end
    add("Free Mage", 0)
    add("Cheap Mage", 1)
    add("Dear Mage", 5)
    client.env.MuberXDB.settings.findPriceFilter = "Free"
    ui:Refresh()
    T.eq(#ui.findVisible, 1, "Free keeps only the free driver")
    client.env.MuberXDB.settings.findPriceFilter = "1"
    ui:Refresh()
    T.eq(#ui.findVisible, 2, "at most 1g keeps free and cheap")
    client.env.MuberXDB.settings.findPriceFilter = "Any"
    ui:Refresh()
    T.eq(#ui.findVisible, 3, "Any keeps all")
    T.clean(world)
end)

T.test("the selected driver line carries no usual price", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.MuberX
    local ui = setup(client)
    NS.State.listings = {}
    local function add(name, price)
        NS.State.listings[NS.Util.NameKey(name)] = { name = name, zone = "Stormwind City", prices = { SW = price }, seen = NS.Util.Now() }
    end
    add("Cheap Mage", 1)
    add("Mid Mage", 2)
    add("Dear Mage", 5)
    ui.selectedDriver = "Cheap Mage"
    ui.selectedPortal = "SW"
    ui:Refresh()
    T.ok(not ui.selectedInfo.text:find("Usual price", 1, true), "no usual price line even with three drivers offering")
    T.eq(NS.Services.BenchmarkPrice, nil, "the benchmark function is gone")
    T.clean(world)
end)
