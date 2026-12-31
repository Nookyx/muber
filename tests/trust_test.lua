-- W-18: usual rider prices, favorites-first, rating filter, per-day stats.

local T, H = ...


T.test("advertised and usual price tracking is gone: no stamp, no customerPrices", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    T.ok(driver.env.MuberX.Services.SetOnline(true))
    T.settle(world)
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(#driver.env.MuberXDB.incoming, 1, "the request still lands")
    T.eq(driver.env.MuberXDB.incoming[1].advertisedPrice, nil, "incoming requests carry no advertisedPrice stamp")
    T.eq(driver.env.MuberXDB.customerPrices, nil, "no customerPrices table is created")
    T.clean(world)
end)

T.test("W-18: favorites first reorders, rating filter drops unrated", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.MuberX
    client.env.SlashCmdList.MUBERX("")
    local ui = client.env.MuberX.UI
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
    local NS = client.env.MuberX
    NS.State.listings = {}
    NS.State.listings[NS.Util.NameKey("Test Mage")] = {
        name = "Test Mage", zone = "Stormwind City", seen = NS.Util.Now(),
        prices = { SW = 1 }, whisperAddress = "Test Mage",
    }
    T.ok(client.env.MuberX.Services.RequestPortal("Test Mage", "SW"))
    local ok, today = pcall(os.date, "%Y-%m-%d")
    T.ok(ok and client.env.MuberXDB.statsByDay and client.env.MuberXDB.statsByDay[today], "a bucket for today exists")
    T.eq(client.env.MuberXDB.statsByDay[today]["rider.requests"], 1, "today's bucket counts the request")
    T.clean(world)
end)
