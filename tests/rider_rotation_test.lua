-- W-09: the rider heartbeat cap rotates instead of always
-- serving the first 24 names alphabetically.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 }

T.test("W-09: rider heartbeats rotate past the first 24 names", function()
    local world = T.newWorld()
    local provider = world:addClient("Beacon", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    T.ok(provider.env.Muber.Services.SetOnline(true))
    T.settle(world)
    local Beacons = provider.env.Muber.Net.Beacons
    local names = {}
    for index = 1, 30 do
        local name = string.format("Rider%02d Test", index)
        names[index] = name
        Beacons.HeardQuery(name, { "Q", "1", "A", "" }, "WHISPER")
    end
    T.settle(world)
    local function xRecipients()
        local found = {}
        for _, sent in ipairs(provider.sent) do
            if sent[3] == "WHISPER" and sent[2]:sub(1, 2) == "X~" then found[sent[4]] = true end
        end
        return found
    end
    Beacons.SendOffline()
    world:advance(60) -- pump the outbox past its pacing tokens
    local first = xRecipients()
    T.ok(first["Rider01 Test"] and first["Rider24 Test"], "first batch serves the first 24")
    T.ok(not first["Rider25 Test"], "first batch does not reach rider 25")
    local before = #provider.sent
    Beacons.SendOffline()
    world:advance(60)
    local second = {}
    for index = before + 1, #provider.sent do
        local sent = provider.sent[index]
        if sent[3] == "WHISPER" and sent[2]:sub(1, 2) == "X~" then second[sent[4]] = true end
    end
    T.ok(second["Rider25 Test"] and second["Rider30 Test"], "second batch rotates to riders 25-30")
    T.clean(world)
end)
