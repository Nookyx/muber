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
    ui:SelectTab("portals")
    return driver, rider, ui
end

local function pickMenuRating(button, text)
    for _, entry in ipairs(button.contextMenuButtons) do
        if entry.text == text then entry.func(); return true end
    end
    return false
end

T.test("unrated completed rides sit in their own Completed group with Rate and Remove", function()
    local world = T.newWorld()
    local driver, rider, ui = openDriver(world)
    injectRequest(driver.env.MuberDB, "Test B", "SW", 5, "Completed")
    injectRequest(driver.env.MuberDB, "Test B", "IF", 2, "Accepted")
    ui:Refresh()

    T.eq(ui.requestSectionHeaders[1].text, "Accepted (1)", "Accepted header counts accepted rides only")
    T.eq(ui.requestSectionHeaders[2].text, "Completed (1)", "Completed header counts unrated completed rides")
    local completedRow = ui.requestRows[2]
    T.ok(completedRow.rate.shown, "the completed row carries a Rate button")
    T.ok(completedRow.remove.shown, "the completed row carries a Remove button")
    T.ok(not completedRow.cancel.shown and not completedRow.complete.shown,
        "Cancel and Complete give way on completed rows")
    T.clean(world)
end)

T.test("completed rides group by destination inside the Completed group", function()
    local world = T.newWorld()
    local driver, rider, ui = openDriver(world)
    injectRequest(driver.env.MuberDB, "Alice", "SW", 5, "Completed")
    injectRequest(driver.env.MuberDB, "Carol", "IF", 2, "Completed")
    injectRequest(driver.env.MuberDB, "Bob", "SW", 5, "Completed")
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
    injectRequest(driver.env.MuberDB, "Test B", "SW", 5, "Completed", { reviewed = true, rating = 5 })
    injectRequest(driver.env.MuberDB, "Test B", "IF", 2, "Completed", { reviewSkipped = true })
    ui:Refresh()

    T.eq(#ui.requestSectionHeaders, 0, "no Completed header for rated or skipped rides")
    T.clean(world)
end)

T.test("completing an accepted ride moves its row to the Completed group", function()
    local world = T.newWorld()
    local driver, rider, ui = openDriver(world)
    driver.env.Muber.Services.SetOnline(true)
    T.settle(world)
    -- Book a real ride so the completion whisper lands.
    rider.env.Muber.Services.RequestPortal("Test A", "SW")
    T.settle(world)
    driver.env.Muber.Services.ReplyToRequest(1, true)
    T.settle(world)
    ui:Refresh()
    T.eq(ui.requestSectionHeaders[1].text, "Accepted (1)", "the ride starts under Accepted")

    ui.requestRows[1].complete:RunScript("OnClick")
    T.settle(world)
    ui:Refresh()

    T.eq(driver.env.MuberDB.incoming[1].status, "Completed", "the record completed")
    T.eq(ui.requestSectionHeaders[1].text, "Completed (1)", "the row moved to the Completed group")
    T.ok(ui.requestRows[1].rate.shown and ui.requestRows[1].remove.shown,
        "the completed row carries Rate and Remove")
    T.clean(world)
end)

T.test("rating from the Rate menu marks the record reviewed and exits the Completed row", function()
    local world = T.newWorld()
    local driver, rider, ui = openDriver(world)
    injectRequest(driver.env.MuberDB, "Test B", "SW", 5, "Completed")
    ui:Refresh()

    ui.requestRows[1].rate:RunScript("OnClick")
    T.ok(ui.requestRows[1].rate.contextMenuRegistered, "the Rate button opens a context menu")
    T.ok(pickMenuRating(ui.requestRows[1].rate, "5/5"), "the menu offers a 5/5 rating")
    T.settle(world)

    T.eq(driver.env.MuberDB.incoming[1].reviewed, true, "the record is marked reviewed")
    T.eq(driver.env.MuberDB.incoming[1].rating, nil, "the request-time average is not clobbered by the rating given")
    ui:Refresh()
    T.ok(not ui.requestSectionHeaders[1].shown, "the rated row exits the Completed group")
    T.clean(world)
end)

T.test("rating an Accepted row hides only the Rate button", function()
    local world = T.newWorld()
    local driver, rider, ui = openDriver(world)
    injectRequest(driver.env.MuberDB, "Test B", "SW", 5, "Accepted")
    ui:Refresh()

    ui.requestRows[1].rate:RunScript("OnClick")
    T.ok(pickMenuRating(ui.requestRows[1].rate, "4/5"), "the menu offers a 4/5 rating")
    T.settle(world)
    ui:Refresh()

    T.eq(driver.env.MuberDB.incoming[1].reviewed, true, "the record is marked reviewed")
    T.ok(ui.requestRows[1].cancel.shown and ui.requestRows[1].complete.shown,
        "Cancel and Complete stay on the rated Accepted row")
    T.ok(not ui.requestRows[1].rate.shown, "only the Rate button hides")
    T.clean(world)
end)

T.test("Remove deletes a Completed record locally and refuses other statuses", function()
    local world = T.newWorld()
    local driver, rider, ui = openDriver(world)
    injectRequest(driver.env.MuberDB, "Test B", "SW", 5, "Completed")
    ui:Refresh()
    ui.requestRows[1].remove:RunScript("OnClick")
    ui:Refresh()
    T.eq(#driver.env.MuberDB.incoming, 0, "the completed record is removed")
    T.ok(not ui.requestSectionHeaders[1].shown, "the Completed group is gone")

    local accepted = injectRequest(driver.env.MuberDB, "Test B", "SW", 5, "Accepted")
    T.eq(driver.env.Muber.Services.RemoveCompletedRide(accepted), false,
        "Remove refuses a non-Completed record")
    T.eq(#driver.env.MuberDB.incoming, 1, "the accepted record survives")
    T.clean(world)
end)

T.test("without MenuUtil the inline stars rate the row's record", function()
    local world = T.newWorld()
    local driver, rider, ui = openDriver(world)
    driver.env.MenuUtil.CreateContextMenu = nil
    injectRequest(driver.env.MuberDB, "Test B", "SW", 5, "Accepted")
    ui:Refresh()

    T.ok(not ui.requestRows[1].rate.shown, "the Rate button gives way to stars")
    T.ok(ui.requestRows[1].rateStars[3].shown, "the inline stars show")
    ui.requestRows[1].rateStars[3]:RunScript("OnClick")
    T.settle(world)
    T.eq(driver.env.MuberDB.incoming[1].rating, nil, "the request-time average is not clobbered by the rating given")
    T.clean(world)
end)

T.test("the star pair shows on pending, accepted and completed rows", function()
    local world = T.newWorld()
    local driver, rider, ui = openDriver(world)
    injectRequest(driver.env.MuberDB, "Test B", "SW", 5, "New", { rating = "4.5", ratingCount = 2 })
    injectRequest(driver.env.MuberDB, "Test B", "IF", 2, "Accepted", { rating = "3.0", ratingCount = 1 })
    injectRequest(driver.env.MuberDB, "Test B", "UC", 1, "Completed", { rating = "2.5", ratingCount = 3 })
    injectRequest(driver.env.MuberDB, "Test B", "SW", 1, "New")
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
    T.eq(unrated.ratingIcon.atlas, driver.env.Muber.Constants.StarAtlasUnlit, "an unrated rider gets the dimmed star")
    T.eq(accepted.cancel.points[1][2], accepted.ratingText, "Cancel chains past the star pair")
    T.eq(completed.rate.points[1][2], completed.ratingText, "Rate chains past the star pair")
    T.eq(pending.accept.points[1][2], pending.ratingText, "Accept chains past the star pair")
    T.clean(world)
end)

T.test("a rated accepted row blends the average with the rating just given", function()
    local world = T.newWorld()
    local driver, rider, ui = openDriver(world)
    injectRequest(driver.env.MuberDB, "Test B", "SW", 5, "Accepted",
        { rating = "4.5", ratingCount = 2, reviewed = true, givenRating = 5 })
    injectRequest(driver.env.MuberDB, "Test B", "IF", 2, "Accepted",
        { reviewed = true, givenRating = 3 })
    injectRequest(driver.env.MuberDB, "Test B", "UC", 1, "Accepted",
        { rating = "3.0", ratingCount = 1, reviewed = true })
    ui:Refresh()

    T.eq(ui.requestRows[1].ratingText.text, "4.5/5 - Rated 5/5",
        "the blend keeps the decimal average and the integer rating given")
    T.eq(ui.requestRows[1].ratingIcon.atlas, driver.env.Muber.Constants.StarAtlasLit,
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
    injectRequest(driver.env.MuberDB, "Test B", "SW", 5, "New", { rating = "4.5", ratingCount = 2 })
    injectRequest(driver.env.MuberDB, "Test B", "IF", 2, "New")
    injectRequest(driver.env.MuberDB, "Test B", "UC", 1, "Accepted",
        { rating = "4.5", ratingCount = 2, reviewed = true, givenRating = 5 })
    injectRequest(driver.env.MuberDB, "Test B", "TB", 1, "Accepted",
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
