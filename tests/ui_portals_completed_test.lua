-- Offer Rides Completed group: unrated completed rides stay
-- reachable with Rate and Remove, Accepted rows gain a Rate
-- control, and rider ratings suffix the request lines.

local T, H = ...

local function injectRequest(db, rider, portalCode, price, status, extra)
    local request = {
        rider = rider, portalCode = portalCode, price = price or 0,
        status = status or "New", created = 0,
    }
    if extra then for key, value in pairs(extra) do request[key] = value end end
    db.incoming[#db.incoming + 1] = request
    return request
end

local function openDriver(world)
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    local ui = H.openWindow(driver)
    ui:SelectTab("offerRides")
    return driver, rider, ui
end

T.test("unrated completed rides sit in their own Completed group with Rate and Remove", function()
    local world = T.newWorld()
    local driver, rider, ui = openDriver(world)
    injectRequest(driver.env.MuberXDB, "Test B", "SW", 5, "Completed")
    injectRequest(driver.env.MuberXDB, "Test B", "IF", 2, "Accepted")
    ui:Refresh()

    T.eq(ui.requestSectionHeaders[1].text, "Accepted (1)", "Accepted header counts accepted rides only")
    T.eq(ui.requestSectionHeaders[2].text, "Completed (1)", "Completed header counts unrated completed rides")
    local completedRow = ui.requestRows[2]
    T.eq(completedRow.rate, nil, "the completed row carries no Rate button")
    T.ok(completedRow.rateStars[1].shown and completedRow.rateStars[5].shown, "the completed row carries rating stars")
    T.ok(completedRow.remove.shown, "the completed row carries a Remove button")
    T.ok(not completedRow.cancel.shown and not completedRow.complete.shown,
        "Cancel and Complete give way on completed rows")
    T.clean(world)
end)

T.test("completed rides group by destination inside the Completed group", function()
    local world = T.newWorld()
    local driver, rider, ui = openDriver(world)
    injectRequest(driver.env.MuberXDB, "Alice", "SW", 5, "Completed")
    injectRequest(driver.env.MuberXDB, "Carol", "IF", 2, "Completed")
    injectRequest(driver.env.MuberXDB, "Bob", "SW", 5, "Completed")
    ui:Refresh()

    T.eq(ui.requestSectionHeaders[1].text, "Completed (3)", "all completed rides sit in one block")
    T.eq(ui.requestRows[1].label.text:find("Alice", 1, true) and true or false, true,
        "the first Stormwind rider leads")
    T.eq(ui.requestRows[2].label.text:find("Bob", 1, true) and true or false, true,
        "the second Stormwind rider stays grouped")
    T.eq(ui.requestRows[3].label.text:find("Carol", 1, true) and true or false, true,
        "the Ironforge rider follows")
    T.clean(world)
end)

T.test("rated completed rides leave the Completed group", function()
    local world = T.newWorld()
    local driver, rider, ui = openDriver(world)
    injectRequest(driver.env.MuberXDB, "Test B", "SW", 5, "Completed", { reviewed = true, rating = 5 })
    injectRequest(driver.env.MuberXDB, "Test B", "IF", 2, "Completed", { reviewSkipped = true })
    ui:Refresh()

    T.eq(#ui.requestSectionHeaders, 0, "no Completed header for rated or skipped rides")
    T.clean(world)
end)

T.test("completing an accepted ride moves its row to the Completed group", function()
    local world = T.newWorld()
    local driver, rider, ui = openDriver(world)
    driver.env.MuberX.Services.SetOnline(true)
    T.settle(world)
    -- Book a real ride so the completion whisper lands.
    rider.env.MuberX.Services.RequestPortal("Test A", "SW")
    T.settle(world)
    driver.env.MuberX.Services.ReplyToRequest(1, true)
    T.settle(world)
    ui:Refresh()
    T.eq(ui.requestSectionHeaders[1].text, "Accepted (1)", "the ride starts under Accepted")

    ui.requestRows[1].complete:RunScript("OnClick")
    T.settle(world)
    ui:Refresh()

    T.eq(driver.env.MuberXDB.incoming[1].status, "Completed", "the record completed")
    T.eq(ui.requestSectionHeaders[1].text, "Completed (1)", "the row moved to the Completed group")
    T.ok(ui.requestRows[1].rateStars[1].shown and ui.requestRows[1].remove.shown,
        "the completed row carries rating stars and Remove")
    T.clean(world)
end)

T.test("rating from the inline stars marks the record reviewed and exits the Completed row", function()
    local world = T.newWorld()
    local driver, rider, ui = openDriver(world)
    injectRequest(driver.env.MuberXDB, "Test B", "SW", 5, "Completed")
    ui:Refresh()

    ui.requestRows[1].rateStars[5]:RunScript("OnClick")
    T.settle(world)

    T.eq(driver.env.MuberXDB.incoming[1].reviewed, true, "the record is marked reviewed")
    T.eq(driver.env.MuberXDB.incoming[1].givenRating, 5, "the rating just given is stored separately")
    T.eq(driver.env.MuberXDB.incoming[1].rating, nil, "the request-time average is not clobbered by the rating given")
    ui:Refresh()
    T.ok(not ui.requestSectionHeaders[1].shown, "the rated row exits the Completed group")
    T.clean(world)
end)

T.test("rating an Accepted row hides only the rating stars", function()
    local world = T.newWorld()
    local driver, rider, ui = openDriver(world)
    injectRequest(driver.env.MuberXDB, "Test B", "SW", 5, "Accepted")
    ui:Refresh()

    ui.requestRows[1].rateStars[4]:RunScript("OnClick")
    T.settle(world)
    ui:Refresh()

    T.eq(driver.env.MuberXDB.incoming[1].reviewed, true, "the record is marked reviewed")
    T.eq(driver.env.MuberXDB.incoming[1].givenRating, 4, "the rating just given is stored separately")
    T.ok(ui.requestRows[1].cancel.shown and ui.requestRows[1].complete.shown,
        "Cancel and Complete stay on the rated Accepted row")
    T.ok(not ui.requestRows[1].rateStars[1].shown, "only the rating stars hide")
    T.clean(world)
end)

T.test("inline rating stars sit at the far right and light up on hover", function()
    local world = T.newWorld()
    local driver, rider, ui = openDriver(world)
    injectRequest(driver.env.MuberXDB, "Test B", "SW", 5, "Accepted", { inviteState = "failed" })
    injectRequest(driver.env.MuberXDB, "Test B", "IF", 2, "Completed")
    ui:Refresh()

    local accepted, completed = ui.requestRows[1], ui.requestRows[2]
    T.eq(accepted.rate, nil, "accepted rows carry no Rate button")
    T.eq(accepted.rateStars[1].points[1][2], accepted.invite, "accepted stars chain after Invite")
    T.eq(completed.rate, nil, "completed rows carry no Rate button")
    T.eq(completed.remove.points[1][2], completed.ratingText, "Remove chains past the star pair")
    T.eq(completed.rateStars[1].points[1][2], completed.remove, "completed stars chain after Remove")
    for _, row in ipairs({ accepted, completed }) do
        for _, star in ipairs(row.rateStars) do
            T.eq(star.width, 12, "rating stars are 12px")
            T.eq(star.height, 12, "rating stars are 12px")
            T.ok(star.shown, "every rating star shows")
        end
        T.eq(row.rateStars[2].points[1][2], row.rateStars[1], "stars chain off the previous star")
        T.eq(row.rateStars[2].points[1][4], 4, "stars keep a 4px gap")
    end

    local lit, unlit = driver.env.MuberX.Constants.StarAtlasLit, driver.env.MuberX.Constants.StarAtlasUnlit
    accepted.rateStars[3]:RunScript("OnEnter")
    T.eq(accepted.rateStars[1].starTex.atlas, lit, "hovering star 3 lights star 1")
    T.eq(accepted.rateStars[3].starTex.atlas, lit, "hovering star 3 lights star 3")
    T.eq(accepted.rateStars[4].starTex.atlas, unlit, "hovering star 3 leaves star 4 dimmed")
    T.eq(driver.env.GameTooltip.text, "Rate this rider 3/5", "hovering a star names the rating")
    accepted.rateStars[3]:RunScript("OnLeave")
    T.eq(accepted.rateStars[3].starTex.atlas, unlit, "leaving the stars dims them again")
    T.clean(world)
end)

T.test("rated and skipped rows hide the rating stars", function()
    local world = T.newWorld()
    local driver, rider, ui = openDriver(world)
    injectRequest(driver.env.MuberXDB, "Test B", "SW", 5, "Accepted", { reviewed = true, givenRating = 4 })
    injectRequest(driver.env.MuberXDB, "Test B", "IF", 2, "Accepted", { reviewSkipped = true })
    ui:Refresh()

    for _, row in ipairs(ui.requestRows) do
        T.ok(not row.rateStars[1].shown, "rated and skipped rows hide their rating stars")
        T.ok(row.cancel.shown and row.complete.shown, "the action buttons stay")
    end
    T.clean(world)
end)

T.test("Remove deletes a Completed record locally and refuses other statuses", function()
    local world = T.newWorld()
    local driver, rider, ui = openDriver(world)
    injectRequest(driver.env.MuberXDB, "Test B", "SW", 5, "Completed")
    ui:Refresh()
    ui.requestRows[1].remove:RunScript("OnClick")
    ui:Refresh()
    T.eq(#driver.env.MuberXDB.incoming, 0, "the completed record is removed")
    T.ok(not ui.requestSectionHeaders[1].shown, "the Completed group is gone")

    local accepted = injectRequest(driver.env.MuberXDB, "Test B", "SW", 5, "Accepted")
    T.eq(driver.env.MuberX.Services.RemoveCompletedRide(accepted), false,
        "Remove refuses a non-Completed record")
    T.eq(#driver.env.MuberXDB.incoming, 1, "the accepted record survives")
    T.clean(world)
end)

T.test("the inline stars rate the row's record with or without MenuUtil", function()
    for _, dropMenu in ipairs({ false, true }) do
        local world = T.newWorld()
        local driver, rider, ui = openDriver(world)
        if dropMenu then driver.env.MenuUtil.CreateContextMenu = nil end
        injectRequest(driver.env.MuberXDB, "Test B", "SW", 5, "Accepted")
        ui:Refresh()

        T.eq(ui.requestRows[1].rate, nil, "there is no Rate button to fall back to")
        T.ok(ui.requestRows[1].rateStars[3].shown, "the inline stars show")
        ui.requestRows[1].rateStars[3]:RunScript("OnClick")
        T.settle(world)
        T.eq(driver.env.MuberXDB.incoming[1].reviewed, true, "the record is marked reviewed")
        T.eq(driver.env.MuberXDB.incoming[1].rating, nil, "the request-time average is not clobbered by the rating given")
        T.clean(world)
    end
end)

T.test("the star pair shows on pending, accepted and completed rows", function()
    local world = T.newWorld()
    local driver, rider, ui = openDriver(world)
    injectRequest(driver.env.MuberXDB, "Test B", "SW", 5, "New", { rating = "4.5", ratingCount = 2 })
    injectRequest(driver.env.MuberXDB, "Test B", "IF", 2, "Accepted", { rating = "3.0", ratingCount = 1 })
    injectRequest(driver.env.MuberXDB, "Test B", "UC", 1, "Completed", { rating = "2.5", ratingCount = 3 })
    injectRequest(driver.env.MuberXDB, "Test B", "SW", 1, "New")
    ui:Refresh()

    -- Display order is Accepted, Completed, then Pending.
    local accepted, completed, pending, unrated = ui.requestRows[1], ui.requestRows[2], ui.requestRows[3], ui.requestRows[4]
    for _, row in ipairs({ accepted, completed, pending, unrated }) do
        T.ok(row.ratingIcon and row.ratingText, "every kind carries a star pair")
        T.eq(row.ratingIcon.width, 12, "the star pair uses the 12px star")
        T.eq(row.ratingIcon.height, 12, "the star pair uses the 12px star")
        T.eq(row.ratingIcon.shown, true, "every kind shows its star")
        T.eq(row.label.text:find("/5", 1, true) and true or false, false,
            "the label carries no rating suffix on any kind")
    end
    T.eq(accepted.ratingText.text, "3.0/5", "the accepted row shows the one-decimal average")
    T.eq(completed.ratingText.text, "2.5/5", "the completed row shows the one-decimal average")
    T.eq(pending.ratingText.text, "4.5/5", "the pending row shows the one-decimal average")
    T.eq(unrated.ratingText.text, "No rating", "the unrated pending row explains the missing rating")
    T.eq(unrated.ratingIcon.atlas, driver.env.MuberX.Constants.StarAtlasUnlit, "an unrated rider gets the dimmed star")
    T.eq(accepted.cancel.points[1][2], accepted.ratingText, "Cancel chains past the star pair")
    T.eq(completed.remove.points[1][2], completed.ratingText, "Remove chains past the star pair")
    T.eq(pending.accept.points[1][2], pending.ratingText, "Accept chains past the star pair")
    T.clean(world)
end)

T.test("a rated accepted row blends the average with the rating just given", function()
    local world = T.newWorld()
    local driver, rider, ui = openDriver(world)
    injectRequest(driver.env.MuberXDB, "Test B", "SW", 5, "Accepted",
        { rating = "4.5", ratingCount = 2, reviewed = true, givenRating = 5 })
    injectRequest(driver.env.MuberXDB, "Test B", "IF", 2, "Accepted",
        { reviewed = true, givenRating = 3 })
    injectRequest(driver.env.MuberXDB, "Test B", "UC", 1, "Accepted",
        { rating = "3.0", ratingCount = 1, reviewed = true })
    ui:Refresh()

    T.eq(ui.requestRows[1].ratingText.text, "4.5/5 - Rated 5/5",
        "the blend keeps the decimal average and the integer rating given")
    T.eq(ui.requestRows[1].ratingIcon.atlas, driver.env.MuberX.Constants.StarAtlasLit,
        "a rated row keeps the lit star")
    T.eq(ui.requestRows[2].ratingText.text, "Rated 3/5",
        "a rating without a prior average shows only the rating given")
    T.eq(ui.requestRows[3].ratingText.text, "3.0/5",
        "a rated record without a stored given rating falls back to the average")
    T.clean(world)
end)

T.test("the star pair tooltip names the average, the missing rating, and the rating given", function()
    local world = T.newWorld()
    local driver, rider, ui = openDriver(world)
    injectRequest(driver.env.MuberXDB, "Test B", "SW", 5, "New", { rating = "4.5", ratingCount = 2 })
    injectRequest(driver.env.MuberXDB, "Test B", "IF", 2, "New")
    injectRequest(driver.env.MuberXDB, "Test B", "UC", 1, "Accepted",
        { rating = "4.5", ratingCount = 2, reviewed = true, givenRating = 5 })
    injectRequest(driver.env.MuberXDB, "Test B", "TB", 1, "Accepted",
        { reviewed = true, givenRating = 4 })
    ui:Refresh()

    -- Accepted first, then Pending.
    local rated, ratedNoAverage, pending, unrated = ui.requestRows[1], ui.requestRows[2], ui.requestRows[3], ui.requestRows[4]
    T.ok(pending.ratingHover, "the star pair carries a hover region")
    T.eq(pending.ratingHover.points[1][2], pending.label, "the hover region spans the star pair after the label")
    pending.ratingHover:RunScript("OnEnter")
    T.ok((driver.env.GameTooltip.text or ""):find("average rating from previous rides", 1, true),
        "the average tooltip names the average")
    unrated.ratingHover:RunScript("OnEnter")
    T.ok((driver.env.GameTooltip.text or ""):find("has not been rated yet", 1, true),
        "the missing-rating tooltip says so")
    rated.ratingHover:RunScript("OnEnter")
    T.ok((driver.env.GameTooltip.text or ""):find("You rated this rider 5/5", 1, true),
        "the rated tooltip names the rating given")
    T.ok((driver.env.GameTooltip.text or ""):find("was 4.5/5", 1, true),
        "the rated tooltip keeps the request-time average")
    ratedNoAverage.ratingHover:RunScript("OnEnter")
    T.eq(driver.env.GameTooltip.text, "You rated this rider 4/5.",
        "the rated tooltip without an average names only the rating given")
    T.clean(world)
end)
