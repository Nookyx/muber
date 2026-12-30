-- Booking exchange: the round-trip, friendly notes, payment
-- confirmations, driver/rider counters and the decimal-price path.
-- Everything runs through the module boundary.
local T, H = ...


T.test("online driver is listed for a peer, and a booking round-trips", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)

    -- The driver goes online and advertises.
    local driverServices = driver.env.Muber.Services
    T.ok(driverServices.SetOnline(true))
    T.eq(driver.env.MuberDB.online, true)
    T.settle(world)

    -- The rider hears the D beacon and records a listing.
    local listings = rider.env.Muber.State.listings
    T.ok(listings and listings.testa, "rider saw the driver's listing")
    local listing = listings.testa
    T.eq(listing.name, "Test A")
    T.ok(listing.prices.SW ~= nil, "listing advertises Stormwind")

    -- The rider books Stormwind. removed the tip rider: the
    -- request carries the listing's advertised price (the default here),
    -- and the requester pays it.
    local customerServices = rider.env.Muber.Services
    T.ok(customerServices.RequestPortal("Test A", "SW"))
    T.settle(world)

    -- The driver has a new incoming request.
    local incoming = driver.env.MuberDB.incoming
    T.eq(#incoming, 1)
    T.eq(incoming[1].rider, "Test B")
    T.eq(incoming[1].portalCode, "SW")
    T.eq(incoming[1].price, 1, "the request carries the advertised price")
    T.eq(incoming[1].tip, nil, "the tip rider is gone from the record")
    T.eq(incoming[1].status, "New")

    -- The driver accepts; the rider's outgoing request updates.
    T.ok(driverServices.ReplyToRequest(1, true))
    T.settle(world)

    local outgoing = rider.env.MuberDB.outgoing
    T.eq(#outgoing, 1)
    T.eq(outgoing[1].driver, "Test A")
    T.eq(outgoing[1].status, "Accepted")

    -- the request carried a short friendly plain-chat note to the
    -- driver with the destination and the price the requester pays.
    T.eq(#rider.plainChats, 1, "the requester sent one friendly note")
    T.eq(rider.plainChats[1].chatType, "WHISPER")
    T.eq(rider.plainChats[1].target, "Test A")
    T.ok(rider.plainChats[1].text:find("Stormwind", 1, true), "the note names the destination")
    T.ok(rider.plainChats[1].text:find("1g", 1, true), "the note states the price to pay")

    -- the accept carried a short friendly plain-chat reply to the
    -- requester with the destination and the price.
    T.eq(#driver.plainChats, 1, "the driver sent one friendly reply")
    T.eq(driver.plainChats[1].chatType, "WHISPER")
    T.eq(driver.plainChats[1].target, "Test B")
    T.ok(driver.plainChats[1].text:find("Stormwind", 1, true), "the reply names the destination")
    T.ok(driver.plainChats[1].text:find("1g", 1, true), "the reply states the price")
    T.clean(world)
end)

T.test("/26: friendly notes skip while chat messaging is locked", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B", { chatMessagingLocked = true })
    T.settle(world)

    local driverServices = driver.env.Muber.Services
    T.ok(driverServices.SetOnline(true))
    T.settle(world)

    -- Chat messaging is locked: the booking R goes to the outbox (Transport
    -- defers it and retries), while the plain-chat note is skipped outright
    -- instead of being queued.
    T.ok(rider.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(#rider.plainChats, 0, "no plain-chat note while chat is locked")
    T.eq(#rider.env.MuberDB.outgoing, 1, "the booking itself is still recorded")
    T.eq(#driver.env.MuberDB.incoming, 0, "the deferred R has not landed yet")
    T.clean(world)
end)

T.test("/26: a missing SendChatMessage global never breaks a request", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    rider.env.SendChatMessage = nil -- pretend the client lacks plain chat
    T.settle(world)

    local driverServices = driver.env.Muber.Services
    T.ok(driverServices.SetOnline(true))
    T.settle(world)

    T.ok(rider.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(#rider.env.MuberDB.outgoing, 1, "the request still goes out")
    T.eq(#driver.env.MuberDB.incoming, 1, "the driver still receives it")
    T.ok(driverServices.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(rider.env.MuberDB.outgoing[1].status, "Accepted", "the reply still lands")
    T.clean(world)
end)

T.test("a received payment whispers the rider a confirmation", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)

    local driverServices = driver.env.Muber.Services
    driverServices.SetOnline(true)
    T.settle(world)
    T.ok(rider.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.ok(driverServices.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(driver.env.MuberDB.incoming[1].status, "Accepted")

    -- The accept reply is already in the log; start from a clean slate.
    driver.plainChats = {}

    -- The rider pays the advertised 1g (10000 copper); PLAYER_MONEY fires and
    -- the driver's confirmation whisper goes back to the rider.
    driver:addMoney(10000)
    T.settle(world)
    T.eq(#driver.plainChats, 1, "one confirmation whisper")
    T.eq(driver.plainChats[1].chatType, "WHISPER")
    T.eq(driver.plainChats[1].target, "Test B")
    T.ok(driver.plainChats[1].text:find("1g", 1, true), "the amount is stated: " .. driver.plainChats[1].text)
    T.ok(driver.plainChats[1].text:find("Thank you", 1, true), "the rider is thanked")
    T.ok(driver.plainChats[1].text:find("good ride with Muber", 1, true), "the good-ride wish is there")
    T.ok(driver.plainChats[1].text:find("safe travels", 1, true), "the safe-travels wish is there")
    T.ok(driver.env.MuberDB.incoming[1].paidAt, "the booking is marked paid")

    -- A second identical payment matches nothing (paidAt is set): silent, no
    -- duplicate whisper, no duplicate mark.
    driver.plainChats = {}
    driver:addMoney(10000)
    T.settle(world)
    T.eq(#driver.plainChats, 0, "no duplicate confirmation")

    -- Unmatched gold (loot-shaped delta) stays silent: PLAYER_MONEY fires on
    -- every money change, so an unmatched delta must not whisper or print.
    driver:addMoney(500)
    T.settle(world)
    T.eq(#driver.plainChats, 0, "loot gold never whispers")
    T.clean(world)
end)

T.test("a sub-gold payment confirms with two decimals", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)

    local driverServices = driver.env.Muber.Services
    T.ok(driverServices.SetPrice("SW", 0.5))
    T.ok(driverServices.SetOnline(true))
    T.settle(world)
    T.ok(rider.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(driver.env.MuberDB.incoming[1].price, 0.5, "the decimal price arrives")
    T.ok(driverServices.ReplyToRequest(1, true))
    T.settle(world)

    driver.plainChats = {}
    driver:addMoney(5000) -- 50 silver
    T.settle(world)
    T.eq(#driver.plainChats, 1)
    T.ok(driver.plainChats[1].text:find("0.50g", 1, true), "the amount keeps two decimals: " .. driver.plainChats[1].text)
    T.clean(world)
end)

T.test("paying a booking marks the rider's outgoing request, silently", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    -- Starting purse so both spends below produce a real negative delta.
    local rider = world:addClient("B", { money = 50000 })
    T.settle(world)

    local driverServices = driver.env.Muber.Services
    driverServices.SetOnline(true)
    T.settle(world)
    T.ok(rider.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.ok(driverServices.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(rider.env.MuberDB.outgoing[1].status, "Accepted")

    -- The request note is the only chat the rider sent so far.
    T.eq(#rider.plainChats, 1)

    -- The rider hands over 1g; the outgoing record is marked, no wire traffic,
    -- no whisper of any kind.
    rider:addMoney(-10000)
    T.settle(world)
    T.ok(rider.env.MuberDB.outgoing[1].paidAt, "the rider's booking is marked paid")
    T.eq(#rider.plainChats, 1, "the rider sends no new whisper")
    T.eq(#driver.env.MuberDB.incoming, 1, "the driver's record is untouched by the rider's spend")

    -- An unpaid booking is matched once; a second spend marks nothing.
    rider.env.MuberDB.outgoing[1].paidAt = nil
    rider:addMoney(-10000)
    T.settle(world)
    T.ok(rider.env.MuberDB.outgoing[1].paidAt, "a fresh unpaid booking is marked again")
    T.clean(world)
end)

T.test("driver counters track accepted bookings and confirmed gold", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B", { money = 50000 })
    T.settle(world)

    local driverStats = driver.env.MuberDB.stats.driver
    T.eq(driverStats.portals, 0, "counters start at zero")
    T.eq(driverStats.gold, 0)
    T.eq(driverStats.requestsReceived, 0, "the requests-received counter starts at zero")

    local driverServices = driver.env.Muber.Services
    T.ok(driverServices.SetOnline(true))
    T.settle(world)
    T.ok(rider.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    -- A pending request is not yet an accepted portal, but it did
    -- become an incoming record, so it counts as received.
    T.eq(driverStats.portals, 0, "a pending request does not count")
    T.eq(driverStats.requestsReceived, 1, "an incoming request counts as received")

    T.ok(driverServices.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(driverStats.portals, 1, "an accepted booking counts as a portal")
    T.eq(driverStats.requestsReceived, 1, "accepting does not recount the request")
    T.eq(driverStats.perCity.SW.portals, 1, "the accepted portal counts for its city")
    T.eq(driverStats.gold, 0, "no gold before the payment lands")

    -- The rider pays the advertised 1g; the confirmed-payment path feeds the
    -- driver gold counter (total and per city).
    driver:addMoney(10000)
    T.settle(world)
    T.eq(driverStats.gold, 1, "the confirmed payment adds to earnings")
    T.eq(driverStats.perCity.SW.gold, 1, "the earnings count for the booking's city")

    -- The rider's spend feeds the rider counter on the rider's own client.
    rider:addMoney(-10000)
    T.settle(world)
    local riderStats = rider.env.MuberDB.stats.rider
    T.eq(riderStats.gold, 1, "the rider's spend is confirmed and counted")
    T.clean(world)
end)

T.test("rider counters track requests sent and accepted", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)

    local riderStats = rider.env.MuberDB.stats.rider
    T.eq(riderStats.requests, 0, "counters start at zero")
    T.eq(riderStats.accepted, 0)

    T.ok(driver.env.Muber.Services.SetOnline(true))
    T.settle(world)
    T.ok(rider.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(riderStats.requests, 1, "a sent request counts")
    T.eq(riderStats.perCity.SW.requests, 1, "the request counts for its city")
    T.eq(riderStats.accepted, 0, "a pending request is not accepted yet")

    T.ok(driver.env.Muber.Services.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(riderStats.accepted, 1, "the accepted reply counts")
    T.eq(riderStats.perCity.SW.accepted, 1, "the acceptance counts for its city")

    -- A declined request counts as sent but never as accepted.
    T.ok(rider.env.Muber.Services.RequestPortal("Test A", "IF"))
    T.settle(world)
    T.ok(driver.env.Muber.Services.ReplyToRequest(1, false))
    T.settle(world)
    T.eq(riderStats.requests, 2, "the second request counts as sent")
    T.eq(riderStats.accepted, 1, "the declined request does not count as accepted")
    T.clean(world)
end)

T.test("a sub-gold decimal price round-trips through the beacon", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)

    local driverServices = driver.env.Muber.Services
    T.ok(driverServices.SetPrice("SW", 0.5), "a sub-gold price is accepted")
    T.eq(driver.env.MuberDB.prices.SW, 0.5)
    T.ok(driverServices.SetOnline(true))
    T.settle(world)

    -- The rider parses "SW:0.5" from the beacon summary; the old
    -- integer-only pattern dropped the entry entirely.
    local listing = rider.env.Muber.State.listings.testa
    T.ok(listing, "the rider sees the listing")
    T.eq(listing.prices.SW, 0.5, "the decimal price survives the wire")
    T.ok(listing.prices.IF ~= nil, "the integer prices are untouched")
    T.clean(world)
end)

T.test("booking a portal the driver does not list is refused", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)

    driver.env.Muber.Services.SetOnline(true)
    T.settle(world)

    -- Undercity (11418) is Horde-only; the Alliance driver never lists it.
    local ok = rider.env.Muber.Services.RequestPortal("Test A", "UC")
    T.ok(not ok, "request for an unlisted destination fails")
    T.eq(#rider.env.MuberDB.outgoing, 0)
    -- the refusal speaks the driver vocabulary.
    local found = false
    for _, text in ipairs(world:visibleTexts("B")) do
        if text:find("That Driver does not advertise this destination.", 1, true) then found = true end
    end
    T.ok(found, "the refusal names a driver, not a driver")
    T.clean(world)
end)
