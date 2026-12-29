-- Find a Portal tab tests, part 2: the rate row and the rating stars
-- (/47/58), including the bundled star art check. The listing, filter,
-- selection, request, note, favorites toggle and tab-bottom note tests live
-- in the other ui_find_*_test.lua files.

local T, H = ...


-- ---------------------------------------------------------------------------
-- Reviews: after an accepted ride the rider rates the driver from
-- the Find tab; the rating folds into the driver stats.
-- ---------------------------------------------------------------------------

T.test("the rider rates an accepted ride from the Find tab", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    driver.env.Muber.Services.SetOnline(true)
    T.settle(world)

    -- Book the ride through the window (the round-trip flow above).
    local ui = H.openWindow(rider)
    ui.driverRows[1]:RunScript("OnClick")
    ui.requestPortalRows[1].check:RunScript("OnClick")
    ui.requestButton:RunScript("OnClick")
    T.settle(world)
    local driverUI = H.openWindow(driver)
    driverUI:SelectTab("portals")
    driverUI.requestRows[1].accept:RunScript("OnClick")
    T.settle(world)
    T.eq(rider.env.MuberDB.outgoing[1].status, "Accepted")

    -- The rider's Find tab now shows the rate row: five stars on the
    -- verified star icon, no rated label yet.
    T.ok(ui.rateLabel and ui.rateRatedLabel and #ui.rateStars == 5, "the rate row widgets exist")
    T.ok(ui.rateLabel.shown, "the rate row appears after the ride is accepted")
    for index, star in ipairs(ui.rateStars) do
        T.ok(star.shown, "star " .. index .. " visible")
        T.eq(star.starTex.atlas, rider.env.Muber.Constants.StarAtlasUnlit, "star " .. index .. " starts as the off cell")
        T.eq(star.starTex.texture, nil, "star " .. index .. " draws no texture")
    end
    T.ok(not ui.rateRatedLabel.shown, "no rated label before the rating is sent")

    -- Clicking the 4th star sends the rating and marks the ride reviewed...
    ui.rateStars[4]:RunScript("OnClick")
    T.settle(world)
    T.eq(rider.env.MuberDB.outgoing[1].reviewed, true, "the ride is marked reviewed")
    T.eq(rider.env.MuberDB.outgoing[1].rating, 4, "the rating is stored")
    -- ...and the driver folds it into the driver stats.
    T.eq(driver.env.MuberDB.stats.driver.reviewsReceived, 1, "the driver counted the review")
    T.eq(driver.env.MuberDB.stats.driver.reviewPoints, 4, "the driver banked the points")

    -- The row flips to "Rated 4/5" and the stars disappear.
    T.ok(not ui.rateStars[1].shown, "the stars hide after the rating is sent")
    T.ok(ui.rateRatedLabel.shown, "the rated label shows")
    T.ok(ui.rateRatedLabel.text:find("Rated 4/5", 1, true), "the label reads Rated 4/5")

    -- A second rating is refused: the ride was the only one.
    T.eq(driver.env.Muber.Services.SendReview(5), false, "a second rating is refused")
    T.eq(driver.env.MuberDB.stats.driver.reviewsReceived, 1, "no double count")
    T.clean(world)
end)

T.test("the rate row follows the reviewable state of the outgoing rides", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)

    -- No rides at all: the whole row is hidden.
    T.ok(ui.rateLabel and ui.rateRatedLabel and #ui.rateStars == 5, "the rate row widgets exist")
    T.ok(not ui.rateLabel.shown, "hidden with no rides")
    for _, star in ipairs(ui.rateStars) do T.ok(not star.shown, "star hidden with no rides") end
    T.ok(not ui.rateRatedLabel.shown, "rated label hidden with no rides")

    -- A declined ride is not rateable.
    client.env.MuberDB.outgoing[1] = { driver = "Test A", whisperAddress = "Test A", portalCode = "SW",
        price = 1, status = "Declined", created = 0 }
    ui:Refresh()
    T.ok(not ui.rateLabel.shown, "hidden for a declined ride")

    -- An accepted, unreviewed ride shows the stars.
    client.env.MuberDB.outgoing[1].status = "Accepted"
    ui:Refresh()
    T.ok(ui.rateLabel.shown, "stars appear for an accepted ride")
    T.ok(ui.rateStars[1].shown and ui.rateStars[5].shown, "all five stars visible")
    T.ok(not ui.rateRatedLabel.shown, "no rated label while a ride pends")

    -- Marking it reviewed flips the row to "Rated 3/5".
    client.env.MuberDB.outgoing[1].reviewed = true
    client.env.MuberDB.outgoing[1].rating = 3
    ui:Refresh()
    T.ok(not ui.rateStars[1].shown, "stars hide once the ride is rated")
    T.ok(ui.rateRatedLabel.shown, "the rated label shows")
    T.ok(ui.rateRatedLabel.text:find("Rated 3/5", 1, true), "the label reads Rated 3/5")

    -- An older unreviewed accepted ride re-opens the stars even though the
    -- newest ride is already rated (SendReview scans newest-first).
    client.env.MuberDB.outgoing[2] = { driver = "Test C", whisperAddress = "Test C", portalCode = "IF",
        price = 2, status = "Accepted", created = 0 }
    ui:Refresh()
    T.ok(ui.rateStars[3].shown, "an older pending ride re-opens the stars")
    T.ok(not ui.rateRatedLabel.shown, "the rated label hides while a ride pends")
    T.clean(world)
end)

T.test("a pending ride never shows the rating stars ( regression)", function()
    -- Beta.14 feedback: a seeded ride showed stars and the reporter read
    -- them as ungated. The gate only opens for an Accepted, unreviewed
    -- outgoing ride (the same predicate SendReview scans with); a ride that
    -- still pends the driver's answer shows neither stars nor a rated
    -- label, and SendReview refuses it.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)

    client.env.MuberDB.outgoing[1] = { driver = "Test A", whisperAddress = "Test A", portalCode = "SW",
        price = 1, status = "Pending", created = 0 }
    ui:Refresh()
    T.ok(not ui.rateLabel.shown, "no rate row for a pending ride")
    for _, star in ipairs(ui.rateStars) do T.ok(not star.shown, "star hidden for a pending ride") end
    T.ok(not ui.rateRatedLabel.shown, "no rated label for a pending ride")
    T.eq(client.env.Muber.Services.SendReview(5), false, "SendReview refuses a pending ride")

    -- The same ride flips to stars the moment the driver accepts it.
    client.env.MuberDB.outgoing[1].status = "Accepted"
    ui:Refresh()
    T.ok(ui.rateLabel.shown, "the rate row appears once the ride is accepted")
    T.ok(ui.rateStars[5].shown, "the stars appear once the ride is accepted")
    T.clean(world)
end)

T.test("stars are dim by default and hover colors stars 1..N", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)

    -- An accepted, unreviewed ride shows the stars.
    client.env.MuberDB.outgoing[1] = { driver = "Test A", whisperAddress = "Test A", portalCode = "SW",
        price = 1, status = "Accepted", created = 0 }
    ui:Refresh()
    T.ok(ui.rateStars[1].shown and ui.rateStars[5].shown, "the stars show for a pending ride")

    -- Default state: every star as the off cell.
    local function offOf(star)
        return star.starTex.atlas == client.env.Muber.Constants.StarAtlasUnlit
    end
    local function litOf(star)
        return star.starTex.atlas == client.env.Muber.Constants.StarAtlasLit
    end
    for index, star in ipairs(ui.rateStars) do
        T.ok(offOf(star), "star " .. index .. " starts as the off cell")
    end

    -- Hovering star 3 lights stars 1..3 and leaves 4..5 as the off cell.
    ui.rateStars[3]:RunScript("OnEnter")
    for index, star in ipairs(ui.rateStars) do
        if index <= 3 then
            T.ok(litOf(star), "star " .. index .. " lights up to the hover")
        else
            T.ok(offOf(star), "star " .. index .. " stays as the off cell past the hover")
        end
    end

    -- Leaving turns every star back to the off cell.
    ui.rateStars[3]:RunScript("OnLeave")
    for index, star in ipairs(ui.rateStars) do
        T.ok(offOf(star), "star " .. index .. " returns to the off cell on leave")
    end

    -- Hovering the first star lights only star 1.
    ui.rateStars[1]:RunScript("OnEnter")
    T.ok(litOf(ui.rateStars[1]), "star 1 lights on its own hover")
    T.ok(offOf(ui.rateStars[2]), "star 2 stays as the off cell")
    ui.rateStars[1]:RunScript("OnLeave")

    -- The click still rates and the row still flips to "Rated 2/5".
    ui.rateStars[2]:RunScript("OnClick")
    T.settle(world)
    T.eq(client.env.MuberDB.outgoing[1].rating, 2, "the click still sends the rating")
    T.ok(ui.rateRatedLabel.text:find("Rated 2/5", 1, true), "the row flips to Rated 2/5")
    T.clean(world)
end)

T.test("a tab refresh failure cannot surface from an unrelated control", function()
    -- The playtest reported a Lua error on the star click while the
    -- remove icon worked. The star path is fully guarded, so the error had
    -- to come from a tab refresh surfacing through whatever control called
    -- UI:Refresh() (the star click is one of the few synchronous ones).
    -- Refresh() now pcall-guards the tab counter and the active tab's refresh and
    -- attributes any failure to the tab; this test pins both halves.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)

    -- An accepted, unreviewed ride shows the stars.
    client.env.MuberDB.outgoing[1] = { driver = "Test A", whisperAddress = "Test A", portalCode = "SW",
        price = 1, status = "Accepted", created = 0 }
    ui:Refresh()
    T.ok(ui.rateStars[3].shown, "the stars show for a pending ride")

    -- A Find tab refresh that throws (the simulated failure shape).
    -- The star click must still rate, and the error must not surface as the
    -- generic "That action failed" from the clicked control.
    local originalFind = ui.RefreshFind
    ui.RefreshFind = function() error("simulated tab refresh failure") end
    ui.rateStars[3]:RunScript("OnClick")
    T.settle(world)
    T.eq(client.env.MuberDB.outgoing[1].rating, 3, "the rating still lands")

    local tabDiagnostic, actionFailed = false, false
    for _, text in ipairs(client.chatTexts) do
        if text:find("Request a Ride tab refresh failed", 1, true) then tabDiagnostic = true end
        if text:find("That action failed", 1, true) then actionFailed = true end
    end
    T.ok(tabDiagnostic, "the failure is attributed to the tab, not the control")
    T.ok(not actionFailed, "no generic action-failed line surfaces from the star click")
    ui.RefreshFind = originalFind

    -- A counter failure must not abort the tab refresh either.
    ui.RefreshBadge = function() error("simulated counter failure") end
    local refreshes = 0
    ui.RefreshFind = function(self)
        refreshes = refreshes + 1
        return originalFind(self)
    end
    ui:Refresh()
    T.ok(refreshes == 1, "the tab refresh still runs after a counter failure")
    local counterDiagnostic = false
    for _, text in ipairs(client.chatTexts) do
        if text:find("tab counter refresh failed", 1, true) then counterDiagnostic = true end
    end
    T.ok(counterDiagnostic, "the counter failure prints its own diagnostic")
    T.clean(world)
end)

T.test("the rate row survives a client without Texture:SetAtlas", function()
    -- SetStar guards the atlas call, so a client without SetAtlas
    -- shows the rate row with blank stars instead of erroring.
    local world = T.newWorld()
    local client = world:addClient("Solo", { noTextureSetAtlas = true })
    T.settle(world)
    local ui = H.openWindow(client)
    client.env.MuberDB.outgoing[1] = { driver = "Test A", whisperAddress = "Test A", portalCode = "SW",
        price = 1, status = "Accepted", created = 0 }
    ui:Refresh()
    T.ok(ui.rateStars[1].shown, "the stars show without SetAtlas")
    T.eq(ui.rateStars[1].starTex.atlas, nil, "no atlas is recorded without SetAtlas")
    T.clean(world)
end)

T.test("the rate stars are 16px at a 20px pitch, centred on the label", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)

    for index, star in ipairs(ui.rateStars) do
        T.eq(star.width, 16, "star " .. index .. " is 16px wide")
        T.eq(star.height, 16, "star " .. index .. " is 16px tall")
        T.eq(star.starTex.width, 16, "star " .. index .. " texture matches the button")
        T.eq(star.starTex.height, 16, "star " .. index .. " texture matches the button")
    end
    T.eq(ui.rateStars[1].points[1][1], "LEFT", "the first star midpoint-anchors to the label")
    T.eq(ui.rateStars[1].points[1][2], ui.rateLabel, "the first star anchors to the rate label")
    T.eq(ui.rateStars[1].points[1][5], 0, "the first star centres on the label's vertical centre")
    T.eq(ui.rateStars[2].points[1][4] - ui.rateStars[1].points[1][4], 20, "stars pitch at 20px")
    T.clean(world)
end)

T.test("the rating stars use the Auction House atlas pair", function()
    -- The star is the Auction House favorite pair, drawn at 20x18 and
    -- 13x12 in game, so the rate row and rating cells use its cells.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    T.eq(client.env.Muber.Constants.StarAtlasLit, "auctionhouse-icon-favorite",
        "the lit star is the Auction House favorite atlas")
    T.eq(client.env.Muber.Constants.StarAtlasUnlit, "auctionhouse-icon-favorite-off",
        "the unlit star is the Auction House favorite-off atlas")
    T.clean(world)
end)
