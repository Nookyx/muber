-- Beta.19: the Driver Note label is white, and the seed plants
-- several Accepted unrated rides so the offline-drop advance can
-- be exercised in game (artificial driver names never answer).

local T, H = ...


T.test("the Driver Note label uses the standard white font object", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    T.eq(ui.noteLabel.fontObject, "GameFontHighlight", "Driver Note is white, not gold")
    T.clean(world)
end)

T.test("the seed plants several Accepted unrated rides behind the pending one", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    H.openWindow(client)
    T.ok(client.env.MuberX.Seed.Apply(), "the seed applies")
    T.eq(#client.env.MuberXDB.outgoing, 20, "twenty seeded outgoing requests (the pending request leads, history trails)")
    T.eq(client.env.MuberXDB.outgoing[1].status, "Pending", "the latest request is pending, so the Cancel button is reachable")
    T.eq(client.env.MuberXDB.outgoing[2].status, "Accepted", "an accepted ride waits behind the pending one")
    T.eq(client.env.MuberXDB.outgoing[3].status, "Accepted", "a second accepted ride waits behind that")
    T.eq(client.env.MuberXDB.outgoing[4].status, "Accepted", "a third accepted ride waits behind that")
    for index = 2, 4 do
        T.eq(client.env.MuberXDB.outgoing[index].reviewed, nil, "seeded ride " .. index .. " is unrated")
    end
    T.clean(world)
end)

T.test("rating the seeded rides drops each offline driver and advances", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS, sendResult = 12 })
    T.settle(world)
    local ui = H.openWindow(client)
    client.env.MuberX.Seed.Apply()
    T.eq(ui.rateLabel.text, "Rate Vyr Keth:", "the latest accepted ride leads")
    ui.rateStars[4]:RunScript("OnClick")
    T.settle(world)
    T.eq(client.env.MuberXDB.outgoing[2].reviewSkipped, true, "the first offline rating is dropped")
    T.eq(ui.rateLabel.text, "Rate Threlvastrin Dunquorathen:", "the queue advances to the next accepted ride")
    ui.rateStars[4]:RunScript("OnClick")
    T.settle(world)
    T.eq(client.env.MuberXDB.outgoing[3].reviewSkipped, true, "the second offline rating is dropped")
    T.eq(ui.rateLabel.text, "Rate Drekh Vorlanis:", "the queue advances again")
    ui.rateStars[4]:RunScript("OnClick")
    T.settle(world)
    T.eq(client.env.MuberXDB.outgoing[4].reviewSkipped, true, "the third offline rating is dropped")
    -- The rate queue is empty and the latest ride was dropped, so
    -- the row hides: an older reviewed ride must not surface as a
    -- Rated label beside the dropped one.
    T.ok(not ui.rateLabel.shown, "the row hides once the queue is empty")
    T.ok(not ui.rateRatedLabel.shown, "no stale Rated label from an older reviewed ride")
    T.clean(world)
end)
