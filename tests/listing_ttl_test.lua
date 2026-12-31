-- W-11: one TTL helper; whisper listings stay requestable for
-- the whisper TTL, not the shorter channel TTL.

local T = ...

T.test("W-11: ListingTTLFor picks whisper vs channel TTL", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local C = client.env.MuberX.Constants
    T.eq(C.ListingTTLFor({ via = "CHANNEL" }), C.ListingTTL, "channel listing uses channel TTL")
    T.eq(C.ListingTTLFor({ via = "WHISPER" }), C.WhisperListingTTL, "whisper listing uses whisper TTL")
    T.eq(C.ListingTTLFor(nil), C.ListingTTL, "nil listing falls back to channel TTL")
    T.clean(world)
end)

T.test("W-11: a 200-second-old whisper listing is still requestable", function()
    local world = T.newWorld()
    local client = world:addClient("Rider", { faction = "Alliance" })
    T.settle(world)
    local NS = client.env.MuberX
    local Util = NS.Util
    NS.State.listings = {}
    NS.State.listings[Util.NameKey("Test Mage")] = {
        name = "Test Mage", zone = "Stormwind City", seen = Util.Now() - 200,
        via = "WHISPER", prices = { SW = 1 }, whisperAddress = "Test Mage",
    }
    T.ok(client.env.MuberX.Services.RequestPortal("Test Mage", "SW"),
        "whisper listing aged past channel TTL but within whisper TTL requests")
    T.clean(world)
end)
