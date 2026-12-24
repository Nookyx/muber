-- W-18: usual customer prices, favorites-first, rating filter, per-day stats.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 }

T.test("advertised and usual price tracking is gone: no stamp, no customerPrices", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)
    T.ok(mage.env.Muber.Services.SetOnline(true))
    T.settle(world)
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(#mage.env.MuberDB.incoming, 1, "the request still lands")
    T.eq(mage.env.MuberDB.incoming[1].advertisedPrice, nil, "incoming requests carry no advertisedPrice stamp")
    T.eq(mage.env.MuberDB.customerPrices, nil, "no customerPrices table is created")
    T.clean(world)
end)

T.test("W-18: favorites first reorders, rating filter drops unrated", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.Muber
    client.env.SlashCmdList.MUBER("")
    local ui = client.env.Muber.UI
    NS.State.listings = {}
    local function add(name, rating)
        NS.State.listings[NS.Util.NameKey(name)] = { name = name, zone = "Stormwind City", prices = { SW = 1 }, rating = rating, seen = NS.Util.Now() }
    end
    add("Plain Mage", 5)
    add("Star Mage", 4.5)
    add("Unrated Mage", nil)
    NS.Modules["Services.PortalServices"].ToggleFavorite("Star Mage")
    ui.findFavoritesFirst = true
    ui:Refresh()
    T.eq(ui.findVisible[1], "Star Mage", "the favorite renders first")
    T.eq(ui.findVisible[2], "Plain Mage", "non-favorites keep their order")
    ui.findFavoritesFirst = false
    ui.findRatingFilter = "4"
    ui:Refresh()
    T.eq(#ui.findVisible, 2, "the 4+ filter drops the unrated driver")
    T.clean(world)
end)

T.test("W-18: a sent request records a per-day bucket", function()
    local world = T.newWorld()
    local client = world:addClient("Rider", { faction = "Alliance" })
    T.settle(world)
    local NS = client.env.Muber
    NS.State.listings = {}
    NS.State.listings[NS.Util.NameKey("Test Mage")] = {
        name = "Test Mage", zone = "Stormwind City", seen = NS.Util.Now(),
        prices = { SW = 1 }, whisperAddress = "Test Mage",
    }
    T.ok(client.env.Muber.Services.RequestPortal("Test Mage", "SW"))
    local ok, today = pcall(os.date, "%Y-%m-%d")
    T.ok(ok and client.env.MuberDB.statsByDay and client.env.MuberDB.statsByDay[today], "a bucket for today exists")
    T.eq(client.env.MuberDB.statsByDay[today]["rider.requests"], 1, "today's bucket counts the request")
    T.clean(world)
end)
