-- W-19: the rating beacon carries the review count as field 12.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 }

T.test("W-19: BuildBeacon rides the review count as field 12", function()
    local world = T.newWorld()
    local client = world:addClient("Mage", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    client.env.MuberDB.stats.provider.reviewsReceived = 12
    client.env.MuberDB.stats.provider.reviewPoints = 51.6
    client.env.Muber.Services.SetOnline(true)
    T.settle(world)
    local fields = client.env.Muber.Net.Beacons.BuildBeacon()
    T.eq(fields[11], "4.3", "field 11 is the average")
    T.eq(fields[12], "12", "field 12 is the review count")
    T.clean(world)
end)

T.test("W-19: a received beacon shows the count beside the rating", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.Muber
    client.env.SlashCmdList.MUBER("")
    local ui = client.env.Muber.UI
    NS.State.listings = {}
    NS.State.listings[NS.Util.NameKey("Rated Mage")] = {
        name = "Rated Mage", zone = "Stormwind City", prices = { SW = 1 },
        rating = 4.3, ratingCount = 12, seen = NS.Util.Now(),
    }
    ui:Refresh()
    T.eq(ui.mageRows[1].ratingText.text, "4.3 (12 rides)", "the card shows the average with its ride count")
    T.clean(world)
end)
