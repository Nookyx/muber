-- Zero-rune grace hold: a request arriving while the driver is
-- paused at zero runes is held as New instead of declined at once,
-- so a driver who restocks at a vendor in time can still accept
-- it. If the driver is still paused when the grace window closes,
-- the driver declines with the runes reason instead of the
-- request hanging to the RequestTTL.

local T, H = ...

local RUNE_ID = 17032

local function setRunes(world, client, count)
    client.itemCounts[RUNE_ID] = count
    world:queueEvent(client, "BAG_UPDATE")
    T.settle(world)
end

local function requestFromDriverSide(driver, portalCode)
    local NS = driver.env.MuberX
    return NS.Services.HandleBookingMessage("Test B", { "R", NS.Constants.ProtocolVersion, portalCode, "1", NS.Util.FactionCode() })
end

T.test("a request arriving while paused is held and can be accepted", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    driver.itemCounts[RUNE_ID] = 5
    T.ok(driver.env.MuberX.Services.SetOnline(true), "driver starts offering")
    T.settle(world)
    setRunes(world, driver, 0)
    T.ok(driver.env.MuberX.Services.RunePaused(), "the driver is paused at zero")
    requestFromDriverSide(driver, "SW")
    T.eq(#driver.env.MuberXDB.incoming, 1, "the held request lands as New, not declined")
    T.eq(driver.env.MuberXDB.incoming[1].status, "New", "the held request stays New")
    T.ok(driver.env.MuberX.Services.ReplyToRequest(1, true), "the held request can still be accepted")
    T.eq(driver.env.MuberXDB.incoming[1].status, "Accepted", "accepting a held request works while paused")
    T.clean(world)
end)

T.test("restocking inside the grace window leaves the held request acceptable", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    driver.itemCounts[RUNE_ID] = 5
    T.ok(driver.env.MuberX.Services.SetOnline(true), "driver starts offering")
    T.settle(world)
    setRunes(world, driver, 0)
    requestFromDriverSide(driver, "SW")
    T.eq(#driver.env.MuberXDB.incoming, 1, "the request is held while paused")
    world:advance(30)
    setRunes(world, driver, 2)
    T.eq(driver.env.MuberX.Services.RunePaused(), false, "restocking resumes offering")
    T.ok(driver.env.MuberX.Services.ReplyToRequest(1, true), "the held request accepts after restock")
    T.eq(driver.env.MuberXDB.incoming[1].status, "Accepted", "the held booking survives the pause")
    T.clean(world)
end)

T.test("still paused at grace expiry declines the held request with the runes reason", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    driver.itemCounts[RUNE_ID] = 5
    T.ok(driver.env.MuberX.Services.SetOnline(true), "driver starts offering")
    T.settle(world)
    T.ok(rider.env.MuberX.State.listings.testa, "rider sees the listing")
    setRunes(world, driver, 0)
    -- The X drops the rider's listing; a request sent against a
    -- stale listing before the rider re-scans is the case the
    -- hold exists for, so restore a fresh listing and send.
    rider.env.MuberX.State.listings.testa = {
        name = "Test A", zone = "Stormwind City", seen = rider.env.MuberX.Util.Now(),
        prices = { SW = 1 }, whisperAddress = "Test A",
    }
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"), "rider sends against the stale listing")
    T.settle(world)
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Pending", "the request is Pending on the rider")
    T.eq(driver.env.MuberXDB.incoming[1].status, "New", "the request is held as New on the driver")
    world:advance(91)
    driver.env.MuberX.Services.ExpireStaleRequests()
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].status, "Declined", "the driver declines at grace expiry")
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Declined", "the rider's request becomes Declined")
    local heard = false
    for _, text in ipairs(rider.chatTexts or {}) do
        if text:find("out of Runes of Portals", 1, true) and text:find("may be back shortly", 1, true) then heard = true end
    end
    T.ok(heard, "the rider hears the runes reason and that the driver may be back shortly")
    T.clean(world)
end)
