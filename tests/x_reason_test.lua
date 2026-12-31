-- The X offline beacon carries an optional reason code (field 4):
-- RUNES for a zero-rune pause, OFF for a deliberate stop. The rider
-- hears why the listing vanished, but a Pending request is never
-- settled by X: the driver can still accept an existing booking.
-- A 3-field X from an old client still drops the listing silently.

local T, H = ...

local RUNE_ID = 17032

local function textsContaining(world, needle)
    local found = {}
    for _, text in ipairs(world:visibleTexts()) do
        if text:find(needle, 1, true) then found[#found + 1] = text end
    end
    return found
end

local function setRunes(world, client, count)
    client.itemCounts[RUNE_ID] = count
    world:queueEvent(client, "BAG_UPDATE")
    T.settle(world)
end

T.test("a rune pause X tells the rider why and leaves the Pending request alone", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    driver.itemCounts[RUNE_ID] = 5
    T.ok(driver.env.MuberX.Services.SetOnline(true), "driver starts offering")
    T.settle(world)
    T.ok(rider.env.MuberX.State.listings.testa, "rider sees the listing")
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"), "rider requests a portal")
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Pending", "request is Pending")
    T.settle(world)
    setRunes(world, driver, 0)
    T.ok(driver.env.MuberX.Services.RunePaused(), "the driver is paused at zero")
    T.eq(rider.env.MuberX.State.listings.testa, nil, "the X beacon drops the listing")
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Pending", "the rune-pause X does not settle the request")
    T.ok(#textsContaining(world, "paused offering") > 0, "the rider hears the pause")
    T.ok(#textsContaining(world, "can still be accepted") > 0, "the rider is told the request is still acceptable")
    T.clean(world)
end)

T.test("a deliberate stop X tells the rider and leaves the Pending request alone", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    driver.itemCounts[RUNE_ID] = 5
    T.ok(driver.env.MuberX.Services.SetOnline(true), "driver starts offering")
    T.settle(world)
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"), "rider requests a portal")
    T.settle(world)
    driver.env.MuberX.Services.SetOnline(false)
    T.settle(world)
    T.eq(rider.env.MuberX.State.listings.testa, nil, "the X beacon drops the listing")
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Pending", "the stop X does not settle the request")
    T.ok(#textsContaining(world, "stopped offering portals") > 0, "the rider hears the deliberate stop")
    T.ok(#textsContaining(world, "can still be accepted") > 0, "the rider is told the request is still acceptable")
    T.clean(world)
end)

T.test("a 3-field X from an old client drops the listing without a reason line", function()
    local world = T.newWorld()
    local rider = world:addClient("Rider", { faction = "Alliance" })
    T.settle(world)
    H.injectListings(rider, { { name = "Test Mage", prices = { SW = 1 } } })
    T.ok(rider.env.MuberX.State.listings[rider.env.MuberX.Util.NameKey("Test Mage")], "listing present")
    rider.env.MuberX.Services.ReceiveOffline("Test Mage", { "X", "1", "A" })
    T.eq(rider.env.MuberX.State.listings[rider.env.MuberX.Util.NameKey("Test Mage")], nil, "the old-style X drops the listing")
    T.eq(#textsContaining(world, "can still be accepted"), 0, "no reason line for a 3-field X")
    T.clean(world)
end)

T.test("SendOffline appends a known reason and omits an unknown one", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local Beacons = driver.env.MuberX.Mesh.Beacons
    local function xFieldsAfter(before)
        for index = before + 1, #driver.sent do
            local fields = {}
            for field in (driver.sent[index][2] .. "~"):gmatch("(.-)~") do fields[#fields + 1] = field end
            if fields[1] == "X" then return fields end
        end
        return nil
    end
    Beacons.SendOffline("RUNES")
    world:advance(60)
    local runesFields = xFieldsAfter(0)
    T.ok(runesFields and #runesFields == 4 and runesFields[4] == "RUNES", "a known reason rides as field 4")
    local before = #driver.sent
    Beacons.SendOffline("BOGUS")
    world:advance(60)
    local bogusFields = xFieldsAfter(before)
    T.ok(bogusFields and #bogusFields == 3, "an unknown reason is omitted, keeping a 3-field X")
    T.clean(world)
end)
