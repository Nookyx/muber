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

T.test("the rating suffix shows on pending and accepted rows only", function()
    local world = T.newWorld()
    local driver, rider, ui = openDriver(world)
    injectRequest(driver.env.MuberDB, "Test B", "SW", 5, "New", { rating = "4.5", ratingCount = 2 })
    injectRequest(driver.env.MuberDB, "Test B", "IF", 2, "Accepted", { rating = "3.0", ratingCount = 1 })
    injectRequest(driver.env.MuberDB, "Test B", "SW", 1, "New")
    ui:Refresh()

    -- Display order is Accepted first, then Pending, regardless of
    -- injection order.
    T.eq(ui.requestRows[1].label.text:find("3.0/5", 1, true) and true or false, true,
        "the accepted row shows the rating suffix")
    T.eq(ui.requestRows[2].label.text:find("4.5/5", 1, true) and true or false, false,
        "the pending row carries its rating in the star pair, not the label")
    T.eq(ui.requestRows[3].label.text:find("/5", 1, true) and true or false, false,
        "an unrated request shows no suffix")
    T.clean(world)
end)

T.test("pending rows show the rider average as a star pair like the Find rating column", function()
    local world = T.newWorld()
    local driver, rider, ui = openDriver(world)
    injectRequest(driver.env.MuberDB, "Test B", "SW", 5, "New", { rating = "4.5", ratingCount = 2 })
    injectRequest(driver.env.MuberDB, "Test B", "IF", 2, "New")
    injectRequest(driver.env.MuberDB, "Test B", "UC", 1, "Accepted", { rating = "3.0", ratingCount = 1 })
    ui:Refresh()

    -- Accepted first, then pending in record order.
    local rated, unrated, accepted = ui.requestRows[2], ui.requestRows[3], ui.requestRows[1]
    T.ok(rated.ratingIcon and rated.ratingText, "a pending row carries a star pair")
    T.eq(rated.ratingIcon.shown, true, "the rated pending row shows its star")
    T.eq(rated.ratingIcon.atlas, driver.env.Muber.Constants.StarAtlasLit, "a rated rider gets the lit star")
    T.eq(rated.ratingText.text, "4.5/5", "the rated pending row shows the one-decimal average")
    T.eq(unrated.ratingIcon.shown, true, "the unrated pending row still shows its star")
    T.eq(unrated.ratingIcon.atlas, driver.env.Muber.Constants.StarAtlasUnlit, "an unrated rider gets the dimmed star")
    T.eq(unrated.ratingText.text, "No rating", "the unrated pending row explains the missing rating")
    T.eq(accepted.ratingIcon.shown, false, "accepted rows keep the label suffix, not the star pair")
    T.clean(world)
end)
