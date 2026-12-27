-- Beta.19: the Driver Note label is white, and the seed plants
-- several Accepted unrated rides so the offline-drop advance can
-- be exercised in game (artificial driver names never answer).

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 }

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

T.test("beta.19: the Driver Note label uses the standard white font object", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    T.eq(ui.noteLabel.fontObject, "GameFontHighlight", "Driver Note is white, not gold")
    T.clean(world)
end)

T.test("beta.19: the seed plants several Accepted unrated rides ahead of the pending one", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    openWindow(client)
    T.ok(client.env.Muber.Seed.Apply(), "the seed applies")
    T.eq(#client.env.MuberDB.outgoing, 4, "four seeded outgoing requests")
    T.eq(client.env.MuberDB.outgoing[1].status, "Accepted", "the latest ride is accepted")
    T.eq(client.env.MuberDB.outgoing[2].status, "Accepted", "a second accepted ride waits behind it")
    T.eq(client.env.MuberDB.outgoing[3].status, "Accepted", "a third accepted ride waits behind that")
    T.eq(client.env.MuberDB.outgoing[4].status, "Pending", "the pending ride trails")
    for index = 1, 3 do
        T.eq(client.env.MuberDB.outgoing[index].reviewed, nil, "seeded ride " .. index .. " is unrated")
    end
    T.clean(world)
end)

T.test("beta.19: rating the seeded rides drops each offline driver and advances", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS, sendResult = 12 })
    T.settle(world)
    local ui = openWindow(client)
    client.env.Muber.Seed.Apply()
    T.eq(ui.rateLabel.text, "Rate Al:", "the latest accepted ride leads")
    ui.rateStars[4]:RunScript("OnClick")
    T.settle(world)
    T.eq(client.env.MuberDB.outgoing[1].reviewSkipped, true, "the first offline rating is dropped")
    T.eq(ui.rateLabel.text, "Rate AAAAAAAAAAAA BBBBBBBBBBBB:", "the queue advances to the next accepted ride")
    ui.rateStars[4]:RunScript("OnClick")
    T.settle(world)
    T.eq(client.env.MuberDB.outgoing[2].reviewSkipped, true, "the second offline rating is dropped")
    T.eq(ui.rateLabel.text, "Rate Seed Mage 4:", "the queue advances again")
    ui.rateStars[4]:RunScript("OnClick")
    T.settle(world)
    T.eq(client.env.MuberDB.outgoing[3].reviewSkipped, true, "the third offline rating is dropped")
    T.ok(not ui.rateLabel.shown, "only the pending ride remains, so the rate row hides")
    T.clean(world)
end)
