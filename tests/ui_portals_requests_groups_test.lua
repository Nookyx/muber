-- Offer Rides requests grouping: Accepted and Pending section
-- headers inside the scroll band, Accepted first, no "Accepted: "
-- row prefix, rows re-anchored under their headers.

local T, H = ...

local function injectRequest(db, rider, portalCode, price, status)
    db.incoming[#db.incoming + 1] = {
        rider = rider, portalCode = portalCode, price = price or 0,
        status = status or "New", created = 0,
    }
end

local function openDriver(world)
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("offerRides")
    return client, ui
end

T.test("requests group under Accepted and Pending headers, Accepted first", function()
    local world = T.newWorld()
    local client, ui = openDriver(world)

    injectRequest(client.env.MuberXDB, "Pending Rider", "SW", 3, "New")
    injectRequest(client.env.MuberXDB, "Accepted Rider", "SW", 5, "Accepted")
    ui:Refresh()

    T.eq(#ui.requestSectionHeaders, 2, "two section headers are pooled")
    T.ok(ui.requestSectionHeaders[1].shown, "the Accepted header shows")
    T.eq(ui.requestSectionHeaders[1].text, "Accepted (1)", "the Accepted header counts accepted rides")
    T.ok(ui.requestSectionHeaders[2].shown, "the Pending header shows")
    T.eq(ui.requestSectionHeaders[2].text, "Pending (1)", "the Pending header counts pending requests")
    T.eq(ui.requestRows[1].label.text:find("Accepted Rider", 1, true) and true or false, true,
        "the accepted row sits under the Accepted header")
    T.eq(ui.requestRows[2].label.text:find("Pending Rider", 1, true) and true or false, true,
        "the pending row sits under the Pending header")
    T.ok(not ui.requestRows[1].label.text:find("Accepted: ", 1, true),
        "accepted rows no longer carry the Accepted prefix")
    T.eq(#ui.requestSectionHeaders, 2, "both headers carry the counts the old title carried")
    T.clean(world)
end)

T.test("a single-group requests band shows only that group's header", function()
    local world = T.newWorld()
    local client, ui = openDriver(world)

    injectRequest(client.env.MuberXDB, "Only Pending", "SW", 3, "New")
    ui:Refresh()
    T.eq(#ui.requestSectionHeaders, 1, "one header is pooled for one group")
    T.eq(ui.requestSectionHeaders[1].text, "Pending (1)", "the Pending header shows alone")
    T.eq(ui.requestRows[1].points[1][5], -28, "the row sits one pitch below the header")
    T.clean(world)
end)

T.test("accepting a request moves its row into the Accepted block", function()
    local world = T.newWorld()
    local client, ui = openDriver(world)

    injectRequest(client.env.MuberXDB, "First Rider", "SW", 3, "New")
    injectRequest(client.env.MuberXDB, "Second Rider", "IF", 2, "New")
    ui:Refresh()
    ui.requestRows[1].accept:RunScript("OnClick")
    T.settle(world)
    ui:Refresh()

    T.eq(ui.requestSectionHeaders[1].text, "Accepted (1)", "the accepted header appears after acceptance")
    T.eq(ui.requestSectionHeaders[2].text, "Pending (1)", "one pending request remains")
    T.eq(ui.requestRows[1].label.text:find("First Rider", 1, true) and true or false, true,
        "the accepted row leads under its header")
    T.eq(ui.requestRows[2].label.text:find("Second Rider", 1, true) and true or false, true,
        "the pending row follows under its header")
    T.eq(ui.requestRows[1].points[1][5], -28, "the accepted row sits below the Accepted header")
    T.eq(ui.requestRows[2].points[1][5], -84, "the pending row sits below both headers and the accepted row")
    T.clean(world)
end)

T.test("the requests scroll child extent includes the header pitches", function()
    local world = T.newWorld()
    local client, ui = openDriver(world)

    injectRequest(client.env.MuberXDB, "Accepted One", "SW", 3, "Accepted")
    injectRequest(client.env.MuberXDB, "Pending One", "SW", 3, "New")
    ui:Refresh()
    -- Two headers plus two rows at one 28px pitch each.
    T.eq(ui.requestScrollChild.height, 4 * 28, "the scroll child covers headers and rows")
    T.clean(world)
end)

T.test("accepted rows keep destination grouping inside the Accepted block", function()
    local world = T.newWorld()
    local client, ui = openDriver(world)

    injectRequest(client.env.MuberXDB, "Alice", "SW", 5, "Accepted")
    injectRequest(client.env.MuberXDB, "Carol", "IF", 2, "Accepted")
    injectRequest(client.env.MuberXDB, "Bob", "SW", 5, "Accepted")
    ui:Refresh()

    T.eq(ui.requestSectionHeaders[1].text, "Accepted (3)", "all accepted rides sit in one block")
    T.eq(ui.requestRows[1].label.text:find("Alice", 1, true) and true or false, true,
        "the first Stormwind rider leads")
    T.eq(ui.requestRows[2].label.text:find("Bob", 1, true) and true or false, true,
        "the second Stormwind rider stays grouped")
    T.eq(ui.requestRows[3].label.text:find("Carol", 1, true) and true or false, true,
        "the Ironforge rider follows")
    T.clean(world)
end)
