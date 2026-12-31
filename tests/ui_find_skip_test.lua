-- Skip and Skip all on the rider rate row: unrated rides leave
-- the rate queue permanently without a packet or stats change,
-- and the Stats tab shows the rider reviews line.

local T, H = ...

local function injectOutgoing(db, driver, status, extra)
    local request = { driver = driver, whisperAddress = driver, portalCode = "SW", price = 1, status = status, created = 0 }
    if extra then for key, value in pairs(extra) do request[key] = value end end
    table.insert(db.outgoing, 1, request)
    return request
end

T.test("Skip marks the newest unreviewed ride and hides the stars", function()
    local world = T.newWorld()
    local rider = world:addClient("B")
    T.settle(world)
    local older = injectOutgoing(rider.env.MuberXDB, "Test A", "Accepted")
    local newest = injectOutgoing(rider.env.MuberXDB, "Test A", "Accepted")
    local ui = H.openWindow(rider)
    ui:SelectTab("requestRide")
    ui:Refresh()

    T.ok(ui.skipReviewButton.shown and ui.skipAllButton.shown, "Skip buttons show with the stars")
    ui.skipReviewButton:RunScript("OnClick")
    ui:Refresh()

    T.eq(newest.reviewSkipped, true, "the newest unreviewed ride is skipped")
    T.eq(older.reviewSkipped, nil, "the older ride still waits its turn")
    T.ok(ui.rateStars[1].shown, "the stars remain for the next unrated ride")
    T.clean(world)
end)

T.test("Skip all marks every unreviewed ride and hides the rate row", function()
    local world = T.newWorld()
    local rider = world:addClient("B")
    T.settle(world)
    injectOutgoing(rider.env.MuberXDB, "Test A", "Accepted")
    injectOutgoing(rider.env.MuberXDB, "Test A", "Completed")
    injectOutgoing(rider.env.MuberXDB, "Test A", "Pending")
    local ui = H.openWindow(rider)
    ui:SelectTab("requestRide")
    ui:Refresh()

    ui.skipAllButton:RunScript("OnClick")
    ui:Refresh()

    -- Head-inserted: Pending is index 1, Completed index 2, Accepted index 3.
    T.eq(rider.env.MuberXDB.outgoing[1].reviewSkipped, nil, "Pending rides are not rateable, so not skipped")
    T.eq(rider.env.MuberXDB.outgoing[2].reviewSkipped, true, "the Completed ride is skipped")
    T.eq(rider.env.MuberXDB.outgoing[3].reviewSkipped, true, "the Accepted ride is skipped")
    T.ok(not ui.rateStars[1].shown, "the stars hide once nothing is rateable")
    T.ok(not ui.skipReviewButton.shown and not ui.skipAllButton.shown, "the Skip buttons hide with the stars")
    T.clean(world)
end)

T.test("skipping the newest ride does not resurrect an older Rated label", function()
    local world = T.newWorld()
    local rider = world:addClient("B")
    T.settle(world)
    injectOutgoing(rider.env.MuberXDB, "Test A", "Accepted", { reviewed = true, rating = 5 })
    injectOutgoing(rider.env.MuberXDB, "Test A", "Accepted")
    local ui = H.openWindow(rider)
    ui:SelectTab("requestRide")
    ui:Refresh()
    T.ok(ui.rateStars[1].shown, "the stars show while the newest ride is unrated")

    ui.skipReviewButton:RunScript("OnClick")
    ui:Refresh()

    T.eq(rider.env.MuberXDB.outgoing[1].reviewSkipped, true, "the newest ride is skipped")
    T.ok(not ui.rateLabel.shown, "the rate row hides once the newest ride is skipped")
    T.ok(not ui.rateRatedLabel.shown, "an older rating is not shown as if it were this ride's")
    T.ok(not ui.rateStars[1].shown, "the stars hide once nothing is rateable")
    T.clean(world)
end)

T.test("Skip is local only: no stats change and no review sent", function()
    local world = T.newWorld()
    local rider = world:addClient("B")
    T.settle(world)
    injectOutgoing(rider.env.MuberXDB, "Test A", "Accepted")
    local sentBefore = #rider.sent
    rider.env.MuberX.Services.SkipReview()

    T.eq(rider.env.MuberXDB.outgoing[1].reviewSkipped, true)
    T.eq(#rider.sent, sentBefore, "Skip sends no packet")
    T.eq(rider.env.MuberXDB.stats.rider.reviewsReceived or 0, 0, "Skip changes no stats")
    T.clean(world)
end)

T.test("the Stats rider reviews line sits on the row matched with the driver column", function()
    local world = T.newWorld()
    local rider = world:addClient("B")
    T.settle(world)
    rider.env.MuberXDB.stats.rider.reviewsReceived = 2
    rider.env.MuberXDB.stats.rider.reviewPoints = 9
    local ui = H.openWindow(rider)
    ui:SelectTab("statistics")
    ui:Refresh()

    T.eq(ui.statsLines.rider[1].text, "Rides taken: 0", "the rides row leads the rider column")
    T.eq(ui.statsLines.rider[4].text, "Reviews received: 2 (avg 4.5/5)", "the rider reviews line sits on the matched row")
    T.eq(ui.statsLines.rider[6].text:find("Requests sent", 1, true) and true or false, true,
        "the requests row follows the matched block")
    T.clean(world)
end)

T.test("the rider reviews line shows zero without reviews", function()
    local world = T.newWorld()
    local rider = world:addClient("B")
    T.settle(world)
    local ui = H.openWindow(rider)
    ui:SelectTab("statistics")
    ui:Refresh()

    T.eq(ui.statsLines.rider[4].text, "Reviews received: 0", "no reviews reads as zero")
    T.clean(world)
end)
