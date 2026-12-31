-- W-19: the rating beacon carries the review count as field 12.

local T, H = ...


T.test("W-19: BuildBeacon rides the review count as field 12", function()
    local world = T.newWorld()
    local client = world:addClient("Mage", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    client.env.MuberXDB.stats.driver.reviewsReceived = 12
    client.env.MuberXDB.stats.driver.reviewPoints = 51.6
    client.env.MuberX.Services.SetOnline(true)
    T.settle(world)
    local fields = client.env.MuberX.Mesh.Beacons.BuildBeacon()
    T.eq(fields[11], "4.3", "field 11 is the average")
    T.eq(fields[12], "12", "field 12 is the review count")
    T.clean(world)
end)

T.test("W-19: a received beacon shows the average without the ride count", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.MuberX
    client.env.SlashCmdList.MUBERX("")
    local ui = client.env.MuberX.UI
    NS.State.listings = {}
    NS.State.listings[NS.Util.NameKey("Rated Mage")] = {
        name = "Rated Mage", zone = "Stormwind City", prices = { SW = 1 },
        rating = 4.3, ratingCount = 12, seen = NS.Util.Now(),
    }
    ui:Refresh()
    T.eq(ui.driverRows[1].ratingText.text, "4.3", "the card shows only the average, no ride count")
    T.clean(world)
end)
