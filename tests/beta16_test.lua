-- Beta.16: the seeded outgoing rides must present the Accepted ride
-- as the latest, so the rate row and the "Latest request" line agree
-- on the same driver. The gate itself (Accepted and unreviewed only)
-- is pinned in ui_find_reviews_test; this pins the seed state.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 }

T.test("beta.16: the seed's latest outgoing ride is the Accepted, rateable one", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    client.env.SlashCmdList.MUBER("")
    local ui = client.env.Muber.UI
    T.ok(client.env.Muber.Seed.Apply(), "the seed applies")
    T.eq(client.env.MuberDB.outgoing[1].status, "Accepted", "the latest outgoing ride is accepted")
    T.eq(client.env.MuberDB.outgoing[1].reviewed, nil, "the latest ride is unreviewed, so it is rateable")
    T.eq(client.env.MuberDB.outgoing[2].status, "Accepted", "a second accepted ride waits behind the latest")
    T.eq(client.env.MuberDB.outgoing[4].status, "Pending", "the pending ride trails")
    T.ok(ui.outgoingInfo.text:find("Accepted", 1, true), "the Latest request line shows Accepted")
    T.ok(ui.rateLabel.shown, "the rate row shows for the accepted latest ride")
    T.ok(ui.rateStars[1].shown and ui.rateStars[5].shown, "all five stars show")
    T.clean(world)
end)

T.test("beta.16: rating from the seeded state marks the latest ride reviewed", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    client.env.SlashCmdList.MUBER("")
    local ui = client.env.Muber.UI
    client.env.Muber.Seed.Apply()
    ui.rateStars[4]:RunScript("OnClick")
    T.settle(world)
    T.eq(client.env.MuberDB.outgoing[1].reviewed, true, "the latest ride is marked reviewed")
    T.eq(client.env.MuberDB.outgoing[1].rating, 4, "the rating lands on the latest ride")
    T.eq(client.env.MuberDB.outgoing[2].reviewed, nil, "the next accepted ride is untouched")
    T.clean(world)
end)
