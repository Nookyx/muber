-- Beta.17: the rate row names the driver the stars will rate, and
-- the "Rated N/5" fallback reads the newest reviewed ride, not the
-- newest ride overall.

local T, H = ...


local function ride(driver, status, reviewed, rating)
    return { driver = driver, whisperAddress = driver, portalCode = "SW", price = 1,
        status = status, reviewed = reviewed, rating = rating, created = 0 }
end

T.test("the rate label names the seeded accepted driver", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    client.env.MuberX.Seed.Apply()
    T.eq(ui.rateLabel.text, "Rate Vyr Keth:", "the label names the latest accepted driver")
    T.clean(world)
end)

T.test("with several accepted rides the label names the newest unrated one, then the next", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)
    client.env.MuberXDB.outgoing = {
        ride("Test A", "Accepted"),
        ride("Test B", "Accepted"),
    }
    ui:Refresh()
    T.eq(ui.rateLabel.text, "Rate Test A:", "the newest unrated ride leads")
    ui.rateStars[4]:RunScript("OnClick")
    T.settle(world)
    T.eq(client.env.MuberXDB.outgoing[1].reviewed, true, "the newest ride is rated first")
    T.eq(ui.rateLabel.text, "Rate Test B:", "the label advances to the next unrated ride")
    T.ok(ui.rateStars[1].shown, "the stars stay up for the next ride")
    T.clean(world)
end)

T.test("a newer pending ride does not hide which accepted ride is rateable", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)
    client.env.MuberXDB.outgoing = {
        ride("Test Pending", "Pending"),
        ride("Test Accepted", "Accepted"),
    }
    ui:Refresh()
    T.eq(ui.rateLabel.text, "Rate Test Accepted:", "the label names the accepted ride behind the pending one")
    T.ok(ui.rateStars[1].shown, "the stars show for the accepted ride")
    T.clean(world)
end)

T.test("a newer request hides a rated older ride: the Rated state describes the latest ride only", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)
    client.env.MuberXDB.outgoing = {
        ride("Test Pending", "Pending"),
        ride("Test Rated", "Accepted", true, 3),
    }
    ui:Refresh()
    T.ok(not ui.rateLabel.shown, "the row hides: the latest ride is a fresh request, not the rated one")
    T.ok(not ui.rateStars[1].shown, "no stars for a pending ride")
    T.ok(not ui.rateRatedLabel.shown, "an older rating is not shown beside a new request")
    T.clean(world)
end)

T.test("a declined latest ride hides a rated older ride too", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)
    client.env.MuberXDB.outgoing = {
        ride("Test Declined", "Declined"),
        ride("Test Rated", "Accepted", true, 4),
    }
    ui:Refresh()
    T.ok(not ui.rateLabel.shown, "the row hides behind a declined latest ride")
    T.ok(not ui.rateRatedLabel.shown, "no stale Rated label after a decline")
    T.clean(world)
end)
