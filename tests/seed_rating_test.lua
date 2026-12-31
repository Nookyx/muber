-- Beta.16: the seeded outgoing rides must present the Accepted ride
-- as the latest, so the rate row and the "Latest request" line agree
-- on the same driver. The gate itself (Accepted and unreviewed only)
-- is pinned in ui_find_reviews_test; this pins the seed state.

local T, H = ...


T.test("the seed's latest outgoing request is the pending Zevkarin Thunvel ride", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    client.env.SlashCmdList.MUBERX("")
    local ui = client.env.MuberX.UI
    T.ok(client.env.MuberX.Seed.Apply(), "the seed applies")
    T.eq(client.env.MuberXDB.outgoing[1].status, "Pending", "the latest outgoing request is pending")
    T.eq(client.env.MuberXDB.outgoing[1].driver, "Zevkarin Thunvel", "the pending ride targets the seeded listing")
    T.eq(client.env.MuberXDB.outgoing[2].status, "Accepted", "an accepted ride waits behind the pending one")
    T.eq(client.env.MuberXDB.outgoing[2].reviewed, nil, "the accepted ride is unreviewed, so it is rateable")
    T.eq(client.env.MuberXDB.outgoing[4].status, "Accepted", "a third accepted ride waits behind that")
    T.ok(ui.outgoingInfo.text:find("Pending", 1, true), "the Latest request line shows Pending")
    T.ok(ui.rateLabel.shown, "the rate row shows for the accepted ride behind it")
    T.ok(ui.rateStars[1].shown and ui.rateStars[5].shown, "all five stars show")
    T.clean(world)
end)

T.test("rating from the seeded state marks the latest ride reviewed", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    client.env.SlashCmdList.MUBERX("")
    local ui = client.env.MuberX.UI
    client.env.MuberX.Seed.Apply()
    ui.rateStars[4]:RunScript("OnClick")
    T.settle(world)
    T.eq(client.env.MuberXDB.outgoing[2].reviewed, true, "the first accepted ride is marked reviewed")
    T.eq(client.env.MuberXDB.outgoing[2].rating, 4, "the rating lands on the first accepted ride")
    T.eq(client.env.MuberXDB.outgoing[3].reviewed, nil, "the next accepted ride is untouched")
    T.clean(world)
end)
