-- Booking exchange: the round-trip, friendly notes, payment
-- confirmations, provider/rider counters and the decimal-price path.
-- Everything runs through the module boundary.
local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 } -- Portal: SW, IF, DN

T.test("online mage is listed for a peer, and a booking round-trips", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)

    -- The mage goes online and advertises.
    local mageServices = mage.env.Muber.Services
    T.ok(mageServices.SetOnline(true))
    T.eq(mage.env.MuberDB.online, true)
    T.settle(world)

    -- The customer hears the D beacon and records a listing.
    local listings = customer.env.Muber.State.listings
    T.ok(listings and listings.testa, "customer saw the mage's listing")
    local listing = listings.testa
    T.eq(listing.name, "Test A")
    T.ok(listing.prices.SW ~= nil, "listing advertises Stormwind")

    -- The customer books Stormwind. MUB-23 removed the tip rider: the
    -- request carries the listing's advertised price (the default here),
    -- and the requester pays it.
    local customerServices = customer.env.Muber.Services
    T.ok(customerServices.RequestPortal("Test A", "SW"))
    T.settle(world)

    -- The mage has a new incoming request.
    local incoming = mage.env.MuberDB.incoming
    T.eq(#incoming, 1)
    T.eq(incoming[1].customer, "Test B")
    T.eq(incoming[1].portalCode, "SW")
    T.eq(incoming[1].price, 1, "the request carries the advertised price")
    T.eq(incoming[1].tip, nil, "the tip rider is gone from the record")
    T.eq(incoming[1].status, "New")

    -- The mage accepts; the customer's outgoing request updates.
    T.ok(mageServices.ReplyToRequest(1, true))
    T.settle(world)

    local outgoing = customer.env.MuberDB.outgoing
    T.eq(#outgoing, 1)
    T.eq(outgoing[1].mage, "Test A")
    T.eq(outgoing[1].status, "Accepted")

    -- MUB-25: the request carried a short friendly plain-chat note to the
    -- mage with the destination and the price the requester pays.
    T.eq(#customer.plainChats, 1, "the requester sent one friendly note")
    T.eq(customer.plainChats[1].chatType, "WHISPER")
    T.eq(customer.plainChats[1].target, "Test A")
    T.ok(customer.plainChats[1].text:find("Stormwind", 1, true), "the note names the destination")
    T.ok(customer.plainChats[1].text:find("1g", 1, true), "the note states the price to pay")

    -- MUB-26: the accept carried a short friendly plain-chat reply to the
    -- requester with the destination and the price.
    T.eq(#mage.plainChats, 1, "the mage sent one friendly reply")
    T.eq(mage.plainChats[1].chatType, "WHISPER")
    T.eq(mage.plainChats[1].target, "Test B")
    T.ok(mage.plainChats[1].text:find("Stormwind", 1, true), "the reply names the destination")
    T.ok(mage.plainChats[1].text:find("1g", 1, true), "the reply states the price")
    T.clean(world)
end)

T.test("MUB-25/26: friendly notes skip while chat messaging is locked", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B", { chatMessagingLocked = true })
    T.settle(world)

    local mageServices = mage.env.Muber.Services
    T.ok(mageServices.SetOnline(true))
    T.settle(world)

    -- Chat messaging is locked: the booking R goes to the outbox (Transport
    -- defers it and retries), while the plain-chat note is skipped outright
    -- instead of being queued.
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(#customer.plainChats, 0, "no plain-chat note while chat is locked")
    T.eq(#customer.env.MuberDB.outgoing, 1, "the booking itself is still recorded")
    T.eq(#mage.env.MuberDB.incoming, 0, "the deferred R has not landed yet")
    T.clean(world)
end)

T.test("MUB-25/26: a missing SendChatMessage global never breaks a request", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    customer.env.SendChatMessage = nil -- pretend the client lacks plain chat
    T.settle(world)

    local mageServices = mage.env.Muber.Services
    T.ok(mageServices.SetOnline(true))
    T.settle(world)

    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(#customer.env.MuberDB.outgoing, 1, "the request still goes out")
    T.eq(#mage.env.MuberDB.incoming, 1, "the mage still receives it")
    T.ok(mageServices.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(customer.env.MuberDB.outgoing[1].status, "Accepted", "the reply still lands")
    T.clean(world)
end)

T.test("MUB-32: a received payment whispers the rider a confirmation", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)

    local mageServices = mage.env.Muber.Services
    mageServices.SetOnline(true)
    T.settle(world)
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.ok(mageServices.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(mage.env.MuberDB.incoming[1].status, "Accepted")

    -- The MUB-26 accept reply is already in the log; start from a clean slate.
    mage.plainChats = {}

    -- The rider pays the advertised 1g (10000 copper); PLAYER_MONEY fires and
    -- the driver's confirmation whisper goes back to the rider.
    mage:addMoney(10000)
    T.settle(world)
    T.eq(#mage.plainChats, 1, "one confirmation whisper")
    T.eq(mage.plainChats[1].chatType, "WHISPER")
    T.eq(mage.plainChats[1].target, "Test B")
    T.ok(mage.plainChats[1].text:find("1g", 1, true), "the amount is stated: " .. mage.plainChats[1].text)
    T.ok(mage.plainChats[1].text:find("Thank you", 1, true), "the rider is thanked")
    T.ok(mage.plainChats[1].text:find("good ride with Muber", 1, true), "the good-ride wish is there")
    T.ok(mage.plainChats[1].text:find("safe travels", 1, true), "the safe-travels wish is there")
    T.ok(mage.env.MuberDB.incoming[1].paidAt, "the booking is marked paid")

    -- A second identical payment matches nothing (paidAt is set): silent, no
    -- duplicate whisper, no duplicate mark.
    mage.plainChats = {}
    mage:addMoney(10000)
    T.settle(world)
    T.eq(#mage.plainChats, 0, "no duplicate confirmation")

    -- Unmatched gold (loot-shaped delta) stays silent: PLAYER_MONEY fires on
    -- every money change, so an unmatched delta must not whisper or print.
    mage:addMoney(500)
    T.settle(world)
    T.eq(#mage.plainChats, 0, "loot gold never whispers")
    T.clean(world)
end)

T.test("MUB-32: a sub-gold payment confirms with two decimals", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)

    local mageServices = mage.env.Muber.Services
    T.ok(mageServices.SetPrice("SW", 0.5))
    T.ok(mageServices.SetOnline(true))
    T.settle(world)
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(mage.env.MuberDB.incoming[1].price, 0.5, "the decimal price arrives")
    T.ok(mageServices.ReplyToRequest(1, true))
    T.settle(world)

    mage.plainChats = {}
    mage:addMoney(5000) -- 50 silver
    T.settle(world)
    T.eq(#mage.plainChats, 1)
    T.ok(mage.plainChats[1].text:find("0.50g", 1, true), "the amount keeps two decimals: " .. mage.plainChats[1].text)
    T.clean(world)
end)

T.test("MUB-32: paying a booking marks the rider's outgoing request, silently", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    -- Starting purse so both spends below produce a real negative delta.
    local customer = world:addClient("B", { money = 50000 })
    T.settle(world)

    local mageServices = mage.env.Muber.Services
    mageServices.SetOnline(true)
    T.settle(world)
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.ok(mageServices.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(customer.env.MuberDB.outgoing[1].status, "Accepted")

    -- The MUB-25 request note is the only chat the rider sent so far.
    T.eq(#customer.plainChats, 1)

    -- The rider hands over 1g; the outgoing record is marked, no wire traffic,
    -- no whisper of any kind.
    customer:addMoney(-10000)
    T.settle(world)
    T.ok(customer.env.MuberDB.outgoing[1].paidAt, "the rider's booking is marked paid")
    T.eq(#customer.plainChats, 1, "the rider sends no new whisper")
    T.eq(#mage.env.MuberDB.incoming, 1, "the driver's record is untouched by the rider's spend")

    -- An unpaid booking is matched once; a second spend marks nothing.
    customer.env.MuberDB.outgoing[1].paidAt = nil
    customer:addMoney(-10000)
    T.settle(world)
    T.ok(customer.env.MuberDB.outgoing[1].paidAt, "a fresh unpaid booking is marked again")
    T.clean(world)
end)

T.test("MUB-33: provider counters track accepted bookings and confirmed gold", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B", { money = 50000 })
    T.settle(world)

    local provider = mage.env.MuberDB.stats.provider
    T.eq(provider.portals, 0, "counters start at zero")
    T.eq(provider.gold, 0)

    local mageServices = mage.env.Muber.Services
    T.ok(mageServices.SetOnline(true))
    T.settle(world)
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    -- A pending request is not yet an accepted portal.
    T.eq(provider.portals, 0, "a pending request does not count")

    T.ok(mageServices.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(provider.portals, 1, "an accepted booking counts as a portal")
    T.eq(provider.perCity.SW.portals, 1, "the accepted portal counts for its city")
    T.eq(provider.gold, 0, "no gold before the payment lands")

    -- The rider pays the advertised 1g; the confirmed-payment path feeds the
    -- provider gold counter (total and per city).
    mage:addMoney(10000)
    T.settle(world)
    T.eq(provider.gold, 1, "the confirmed payment adds to earnings")
    T.eq(provider.perCity.SW.gold, 1, "the earnings count for the booking's city")

    -- The rider's spend feeds the rider counter on the rider's own client.
    customer:addMoney(-10000)
    T.settle(world)
    local rider = customer.env.MuberDB.stats.rider
    T.eq(rider.gold, 1, "the rider's spend is confirmed and counted")
    T.clean(world)
end)

T.test("MUB-33: rider counters track requests sent and accepted", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)

    local rider = customer.env.MuberDB.stats.rider
    T.eq(rider.requests, 0, "counters start at zero")
    T.eq(rider.accepted, 0)

    T.ok(mage.env.Muber.Services.SetOnline(true))
    T.settle(world)
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(rider.requests, 1, "a sent request counts")
    T.eq(rider.perCity.SW.requests, 1, "the request counts for its city")
    T.eq(rider.accepted, 0, "a pending request is not accepted yet")

    T.ok(mage.env.Muber.Services.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(rider.accepted, 1, "the accepted reply counts")
    T.eq(rider.perCity.SW.accepted, 1, "the acceptance counts for its city")

    -- A declined request counts as sent but never as accepted.
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "IF"))
    T.settle(world)
    T.ok(mage.env.Muber.Services.ReplyToRequest(1, false))
    T.settle(world)
    T.eq(rider.requests, 2, "the second request counts as sent")
    T.eq(rider.accepted, 1, "the declined request does not count as accepted")
    T.clean(world)
end)

T.test("MUB-24: a sub-gold decimal price round-trips through the beacon", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)

    local mageServices = mage.env.Muber.Services
    T.ok(mageServices.SetPrice("SW", 0.5), "a sub-gold price is accepted")
    T.eq(mage.env.MuberDB.prices.SW, 0.5)
    T.ok(mageServices.SetOnline(true))
    T.settle(world)

    -- The customer parses "SW:0.5" from the beacon summary; the old
    -- integer-only pattern dropped the entry entirely.
    local listing = customer.env.Muber.State.listings.testa
    T.ok(listing, "the customer sees the listing")
    T.eq(listing.prices.SW, 0.5, "the decimal price survives the wire")
    T.ok(listing.prices.IF ~= nil, "the integer prices are untouched")
    T.clean(world)
end)

T.test("booking a portal the mage does not list is refused", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)

    mage.env.Muber.Services.SetOnline(true)
    T.settle(world)

    -- Undercity (11418) is Horde-only; the Alliance mage never lists it.
    local ok = customer.env.Muber.Services.RequestPortal("Test A", "UC")
    T.ok(not ok, "request for an unlisted destination fails")
    T.eq(#customer.env.MuberDB.outgoing, 0)
    -- MUB-31: the refusal speaks the driver vocabulary.
    local found = false
    for _, text in ipairs(world:visibleTexts("B")) do
        if text:find("That Driver does not advertise this destination.", 1, true) then found = true end
    end
    T.ok(found, "the refusal names a driver, not a mage")
    T.clean(world)
end)
