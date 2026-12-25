-- Find a Portal tab tests, part 2: the rate row and the rating stars
-- (MUB-35/47/58), including the bundled star art check. The listing, filter,
-- selection, request, note, favorites toggle and tab-bottom note tests live
-- in ui_find_test.lua.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 } -- Portal: SW, IF, DN

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

-- ---------------------------------------------------------------------------
-- Reviews (MUB-35): after an accepted ride the rider rates the driver from
-- the Find tab; the rating folds into the MUB-33 provider stats.
-- ---------------------------------------------------------------------------

T.test("MUB-35: the rider rates an accepted ride from the Find tab", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)
    mage.env.Muber.Services.SetOnline(true)
    T.settle(world)

    -- Book the ride through the window (the round-trip flow above).
    local ui = openWindow(customer)
    ui.mageRows[1]:RunScript("OnClick")
    ui.requestPortalRows[1].check:RunScript("OnClick")
    ui.requestButton:RunScript("OnClick")
    T.settle(world)
    local mageUI = openWindow(mage)
    mageUI:SelectTab("portals")
    mageUI.requestRows[1].accept:RunScript("OnClick")
    T.settle(world)
    T.eq(customer.env.MuberDB.outgoing[1].status, "Accepted")

    -- The customer's Find tab now shows the rate row: five stars on the
    -- verified star icon, no rated label yet.
    T.ok(ui.rateLabel and ui.rateRatedLabel and #ui.rateStars == 5, "the rate row widgets exist")
    T.ok(ui.rateLabel.shown, "the rate row appears after the ride is accepted")
    for index, star in ipairs(ui.rateStars) do
        T.ok(star.shown, "star " .. index .. " visible")
        T.eq(star.starTex.texture, customer.env.Muber.Constants.StarIcon, "star " .. index .. " uses the star icon")
    end
    T.ok(not ui.rateRatedLabel.shown, "no rated label before the rating is sent")

    -- Clicking the 4th star sends the rating and marks the ride reviewed...
    ui.rateStars[4]:RunScript("OnClick")
    T.settle(world)
    T.eq(customer.env.MuberDB.outgoing[1].reviewed, true, "the ride is marked reviewed")
    T.eq(customer.env.MuberDB.outgoing[1].rating, 4, "the rating is stored")
    -- ...and the driver folds it into the provider stats.
    T.eq(mage.env.MuberDB.stats.provider.reviewsReceived, 1, "the driver counted the review")
    T.eq(mage.env.MuberDB.stats.provider.reviewPoints, 4, "the driver banked the points")

    -- The row flips to "Rated 4/5" and the stars disappear.
    T.ok(not ui.rateStars[1].shown, "the stars hide after the rating is sent")
    T.ok(ui.rateRatedLabel.shown, "the rated label shows")
    T.ok(ui.rateRatedLabel.text:find("Rated 4/5", 1, true), "the label reads Rated 4/5")

    -- A second rating is refused: the ride was the only one.
    T.eq(mage.env.Muber.Services.SendReview(5), false, "a second rating is refused")
    T.eq(mage.env.MuberDB.stats.provider.reviewsReceived, 1, "no double count")
    T.clean(world)
end)

T.test("MUB-35: the rate row follows the reviewable state of the outgoing rides", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    -- No rides at all: the whole row is hidden.
    T.ok(ui.rateLabel and ui.rateRatedLabel and #ui.rateStars == 5, "the rate row widgets exist")
    T.ok(not ui.rateLabel.shown, "hidden with no rides")
    for _, star in ipairs(ui.rateStars) do T.ok(not star.shown, "star hidden with no rides") end
    T.ok(not ui.rateRatedLabel.shown, "rated label hidden with no rides")

    -- A declined ride is not rateable.
    client.env.MuberDB.outgoing[1] = { mage = "Test A", whisperAddress = "Test A", portalCode = "SW",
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
    client.env.MuberDB.outgoing[2] = { mage = "Test C", whisperAddress = "Test C", portalCode = "IF",
        price = 2, status = "Accepted", created = 0 }
    ui:Refresh()
    T.ok(ui.rateStars[3].shown, "an older pending ride re-opens the stars")
    T.ok(not ui.rateRatedLabel.shown, "the rated label hides while a ride pends")
    T.clean(world)
end)

T.test("MUB-35: a pending ride never shows the rating stars (beta.14 regression)", function()
    -- Beta.14 feedback: a seeded ride showed stars and the reporter read
    -- them as ungated. The gate only opens for an Accepted, unreviewed
    -- outgoing ride (the same predicate SendReview scans with); a ride that
    -- still pends the driver's answer shows neither stars nor a rated
    -- label, and SendReview refuses it.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    client.env.MuberDB.outgoing[1] = { mage = "Test A", whisperAddress = "Test A", portalCode = "SW",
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

T.test("MUB-47: stars are dim by default and hover colors stars 1..N", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    -- An accepted, unreviewed ride shows the stars.
    client.env.MuberDB.outgoing[1] = { mage = "Test A", whisperAddress = "Test A", portalCode = "SW",
        price = 1, status = "Accepted", created = 0 }
    ui:Refresh()
    T.ok(ui.rateStars[1].shown and ui.rateStars[5].shown, "the stars show for a pending ride")

    -- Default state: every star dim through a vertex color (alpha stays
    -- untouched; the dim is the color, per the ticket).
    local function dimOf(star)
        local vc = star.starTex.vertexColor
        return vc and vc[1] == 0.4 and vc[2] == 0.4 and vc[3] == 0.4
    end
    for index, star in ipairs(ui.rateStars) do
        T.ok(dimOf(star), "star " .. index .. " starts dim")
    end

    -- Hovering star 3 colors stars 1..3 natural and leaves 4..5 dim.
    ui.rateStars[3]:RunScript("OnEnter")
    for index, star in ipairs(ui.rateStars) do
        if index <= 3 then
            local vc = star.starTex.vertexColor
            T.ok(vc[1] == 1 and vc[2] == 1 and vc[3] == 1, "star " .. index .. " colors up to the hover")
        else
            T.ok(dimOf(star), "star " .. index .. " stays dim past the hover")
        end
    end

    -- Leaving dims everything again.
    ui.rateStars[3]:RunScript("OnLeave")
    for index, star in ipairs(ui.rateStars) do
        T.ok(dimOf(star), "star " .. index .. " dims on leave")
    end

    -- Hovering the first star colors only star 1.
    ui.rateStars[1]:RunScript("OnEnter")
    local vc1 = ui.rateStars[1].starTex.vertexColor
    T.ok(vc1[1] == 1 and vc1[2] == 1 and vc1[3] == 1, "star 1 colors on its own hover")
    T.ok(dimOf(ui.rateStars[2]), "star 2 stays dim")
    ui.rateStars[1]:RunScript("OnLeave")

    -- The click still rates and the row still flips to "Rated 2/5".
    ui.rateStars[2]:RunScript("OnClick")
    T.settle(world)
    T.eq(client.env.MuberDB.outgoing[1].rating, 2, "the click still sends the rating")
    T.ok(ui.rateRatedLabel.text:find("Rated 2/5", 1, true), "the row flips to Rated 2/5")
    T.clean(world)
end)

T.test("MUB-59: a tab refresh failure cannot surface from an unrelated control", function()
    -- The beta.6 playtest reported a Lua error on the star click while the
    -- remove icon worked. The star path is fully guarded, so the error had
    -- to come from a tab refresh surfacing through whatever control called
    -- UI:Refresh() (the star click is one of the few synchronous ones).
    -- Refresh() now pcall-guards the tab counter and the active tab's refresh and
    -- attributes any failure to the tab; this test pins both halves.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    -- An accepted, unreviewed ride shows the stars.
    client.env.MuberDB.outgoing[1] = { mage = "Test A", whisperAddress = "Test A", portalCode = "SW",
        price = 1, status = "Accepted", created = 0 }
    ui:Refresh()
    T.ok(ui.rateStars[3].shown, "the stars show for a pending ride")

    -- A Find tab refresh that throws (the simulated beta.6 failure shape).
    -- The star click must still rate, and the error must not surface as the
    -- generic "That action failed" from the clicked control.
    local originalFind = ui.RefreshFind
    ui.RefreshFind = function() error("simulated tab refresh failure") end
    ui.rateStars[3]:RunScript("OnClick")
    T.settle(world)
    T.eq(client.env.MuberDB.outgoing[1].rating, 3, "the rating still lands")

    local tabDiagnostic, actionFailed = false, false
    for _, text in ipairs(client.chatTexts) do
        if text:find("Find a Portal tab refresh failed", 1, true) then tabDiagnostic = true end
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

T.test("MUB-58: the rating stars use the bundled original star art", function()
    -- The beta.5 playtest asked for the FDJ-style golden star. FDJ's texture
    -- is unlicensed, so Muber draws its own and bundles it; the MUB-47 test
    -- above already proves the rate stars render Constants.StarIcon.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    T.eq(client.env.Muber.Constants.StarIcon, "Interface\\AddOns\\Muber\\Media\\Star.tga",
        "the star icon is the bundled Media/Star.tga, not a Blizzard icon")
    T.clean(world)
end)
