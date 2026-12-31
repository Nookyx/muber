-- Offer Rides accepted-rides tests: accepted records stay visible,
-- one line per rider grouped by destination, with the portal price,
-- booked Muber Eats and the total due, snapshotted at acceptance.

local T, H = ...

local function injectRequest(db, rider, portalCode, price, muberxXEats)
    db.incoming[#db.incoming + 1] = {
        rider = rider, portalCode = portalCode, price = price or 0,
        status = "New", created = 0, muberxXEats = muberxXEats,
    }
end

local function acceptFirstPending(ui, world)
    ui:Refresh()
    for _, row in ipairs(ui.requestRows) do
        if row.shown and row.accept.shown then
            row.accept:RunScript("OnClick")
            T.settle(world)
            return true
        end
    end
    return false
end

local function openDriver(world)
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("offerRides")
    return client, ui
end

T.test("accepted rides stay visible, grouped by destination with price and eats", function()
    local world = T.newWorld()
    local client, ui = openDriver(world)

    injectRequest(client.env.MuberXDB, "Alice", "SW", 5, "FW")
    injectRequest(client.env.MuberXDB, "Carol", "IF", 2)
    injectRequest(client.env.MuberXDB, "Bob", "SW", 5, "F")
    ui:Refresh()

    T.ok(acceptFirstPending(ui, world), "the first request accepts")
    -- Accepting one ride does not make the driver busy: the next
    -- pending request is still answerable.
    ui:Refresh()
    T.ok(ui.requestRows[2].accept.shown, "a pending request still shows Accept after an acceptance")
    T.ok(acceptFirstPending(ui, world), "the second request accepts")
    T.ok(acceptFirstPending(ui, world), "the third request accepts")
    ui:Refresh()

    T.eq(#client.env.MuberX.Services.ActiveIncoming(), 3, "the active reader returns all accepted rides")
    T.eq(ui.requestSectionHeaders[1].text, "Accepted (3)", "all three rides sit under the Accepted header")

    -- Grouped by destination: the two Stormwind riders sit together,
    -- ahead of the Ironforge rider, each with price, eats and total.
    local stormwind1, stormwind2, ironforge = ui.requestRows[1], ui.requestRows[2], ui.requestRows[3]
    T.ok(stormwind1.shown and stormwind2.shown and ironforge.shown, "all accepted lines show")
    T.ok(stormwind1.label.text:find("Alice", 1, true), "first line names Alice")
    T.ok(stormwind1.label.text:find("Stormwind", 1, true), "first line names Stormwind")
    T.ok(stormwind1.label.text:find("+ food", 1, true), "first line books food")
    T.ok(stormwind1.label.text:find("+ water", 1, true), "first line books water")
    T.ok(stormwind1.label.text:find("Total:", 1, true) and stormwind1.label.text:find("7g", 1, true), "first line totals portal plus both eats")
    T.ok(stormwind2.label.text:find("Bob", 1, true), "second line names Bob")
    T.ok(stormwind2.label.text:find("Stormwind", 1, true), "second line stays in the Stormwind group")
    T.ok(stormwind2.label.text:find("+ food", 1, true), "second line books food")
    T.ok(not stormwind2.label.text:find("+ water", 1, true), "second line books no water")
    T.ok(stormwind2.label.text:find("Total:", 1, true) and stormwind2.label.text:find("6g", 1, true), "second line totals portal plus food")
    T.ok(ironforge.label.text:find("Carol", 1, true), "third line names Carol")
    T.ok(ironforge.label.text:find("Ironforge", 1, true), "third line names Ironforge")
    T.ok(not ironforge.label.text:find("+ food", 1, true), "third line books no eats")
    T.ok(ironforge.label.text:find("Total:", 1, true) and ironforge.label.text:find("2g", 1, true), "third line totals the portal price only")
    for _, row in ipairs({ stormwind1, stormwind2, ironforge }) do
        T.ok(not row.accept.shown, "an accepted line shows no Accept button")
        T.ok(not row.decline.shown, "an accepted line shows no Decline button")
    end

    -- The snapshot froze the amounts promised on accept.
    local byName = {}
    for _, request in ipairs(client.env.MuberXDB.incoming) do byName[request.rider] = request end
    T.eq(byName.Alice.acceptedTotal, 7, "Alice's snapshot total is portal plus food plus water")
    T.eq(byName.Bob.acceptedTotal, 6, "Bob's snapshot total is portal plus food")
    T.eq(byName.Carol.acceptedTotal, 2, "Carol's snapshot total is the portal price")
    T.clean(world)
end)

T.test("the accepted snapshot survives a later eats price change", function()
    local world = T.newWorld()
    local client, ui = openDriver(world)
    injectRequest(client.env.MuberXDB, "Alice", "SW", 5, "FW")
    T.ok(acceptFirstPending(ui, world), "the request accepts")
    ui:Refresh()
    T.ok(ui.requestRows[1].label.text:find("Total:", 1, true) and ui.requestRows[1].label.text:find("7g", 1, true), "the line totals 7g at acceptance prices")

    client.env.MuberXDB.eatsDefaultPrice = 9
    ui:Refresh()
    T.ok(ui.requestRows[1].label.text:find("Total:", 1, true) and ui.requestRows[1].label.text:find("7g", 1, true), "a later eats price change does not move the snapshot total")
    T.ok(ui.requestRows[1].label.text:find("1g", 1, true), "the snapshot eats prices still show")
    T.clean(world)
end)

T.test("an accepted record without a snapshot falls back to live eats pricing", function()
    local world = T.newWorld()
    local client, ui = openDriver(world)
    client.env.MuberXDB.incoming[#client.env.MuberXDB.incoming + 1] = {
        rider = "Legacy", portalCode = "SW", price = 5, status = "Accepted", muberxXEats = "FW",
    }
    client.env.MuberXDB.eatsDefaultPrice = 3
    ui:Refresh()
    T.ok(ui.requestRows[1].label.text:find("Legacy", 1, true), "the legacy accepted line shows")
    T.ok(ui.requestRows[1].label.text:find("Total:", 1, true) and ui.requestRows[1].label.text:find("11g", 1, true), "live pricing totals portal plus both eats")
    T.clean(world)
end)

T.test("bounds: accepted lines stay inside the content and disjoint from neighbours", function()
    local world = T.newWorld()
    local client, ui = openDriver(world)
    injectRequest(client.env.MuberXDB, "Alice", "SW", 5, "FW")
    injectRequest(client.env.MuberXDB, "Carol", "IF", 2)
    T.ok(acceptFirstPending(ui, world), "the first request accepts")
    T.ok(acceptFirstPending(ui, world), "the second request accepts")
    ui:Refresh()
    -- Rows parent to the scroll child, so bounds are proven against the
    -- child: the pitch exceeds the row height (no overlap) and the
    -- scroll viewport itself stays inside the content.
    T.eq(ui.requestRows[1].points[1][2], ui.requestScrollChild, "the accepted line parents to the scroll child")
    T.eq(ui.requestRows[2].points[1][5], -56, "the second accepted line sits one pitch below the first, under the Accepted header")
    T.ok(ui.requestRows[2].height < 28, "the row height stays under the pitch, so lines cannot overlap")
    T.ok(T.within(T.rect(ui.requestScroll), T.rect(ui.tabs.offerRides.content)), "the requests viewport stays inside the content")
    T.clean(world)
end)
