-- Two-client network scenario: discovery, listing and a full booking exchange,
-- plus the whisper not-found path. Everything runs through the module boundary.
local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 } -- Portal: SW, IF, DN

T.test("clients join MuberNet automatically", function()
    local world = T.newWorld()
    local mage = world:addClient("A")
    local peer = world:addClient("B")
    T.settle(world)

    for _, client in ipairs({ mage, peer }) do
        T.eq(#client.channelList, 3, "three channels joined")
        T.eq(client.channelList[3][2], "MuberNet")
        -- The hidden channel is distinct from Wuber's.
        T.eq(client.env.Muber.NetworkChannel, "MuberNet")
        T.eq(client.env.Muber.AddonMessagePrefix, "MUBER")
    end
    T.clean(world)
end)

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

T.test("MUB-34: the beacon carries refreshment offers and they land on the listing", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)

    T.ok(mage.env.Muber.Services.SetOnline(true))
    T.settle(world)
    local Beacons = mage.env.Muber.Net.Beacons
    local beacon = Beacons.BuildBeacon()
    T.eq(#beacon, 8, "nothing rides before the refreshments are configured")

    -- The My Portals checkboxes are the only writers of the offer state; the
    -- service setter broadcasts the new beacon, so the customer hears it the
    -- same way the in-game toggle does.
    local mageServices = mage.env.Muber.Services
    T.ok(mageServices.SetRefreshment("food", true))
    T.ok(mageServices.SetRefreshment("drink", true))
    T.ok(mageServices.SetRefreshmentPrice("drink", "2"))
    T.settle(world)
    beacon = Beacons.BuildBeacon()
    T.eq(beacon[9], "0", "checked food with an empty price rides as free")
    T.eq(beacon[10], "2", "the drink price rides as a string")

    local listing = customer.env.Muber.State.listings.testa
    T.ok(listing, "the customer has the listing")
    T.eq(listing.food, "0", "the free food offer lands on the listing")
    T.eq(listing.drink, "2", "the priced drink offer lands on the listing")

    -- Unchecking an offer hides it from the wire.
    T.ok(mageServices.SetRefreshment("food", false))
    T.settle(world)
    listing = customer.env.Muber.State.listings.testa
    T.eq(listing.food, nil, "an unchecked food offer disappears from the listing")
    T.eq(listing.drink, "2", "the drink offer is unaffected")
    T.clean(world)
end)

T.test("MUB-36: the beacon carries the driver note and it lands on the listing", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)

    T.ok(mage.env.Muber.Services.SetOnline(true))
    T.settle(world)
    local Beacons = mage.env.Muber.Net.Beacons
    local beacon = Beacons.BuildBeacon()
    T.eq(#beacon, 8, "nothing rides before the note is set")

    local mageServices = mage.env.Muber.Services
    T.ok(mageServices.SetNote("Back alley teleports"))
    T.settle(world)
    beacon = Beacons.BuildBeacon()
    T.eq(#beacon, 11, "the note rides with placeholder refreshment fields")
    T.eq(beacon[9], "", "the refreshment slot rides empty with only a note")
    T.eq(beacon[10], "", "the drink slot rides empty with only a note")
    T.eq(beacon[11], "Back alley teleports", "the note rides as field 11")

    local listing = customer.env.Muber.State.listings.testa
    T.ok(listing, "the customer has the listing")
    T.eq(listing.note, "Back alley teleports", "the note lands on the listing")

    -- Note plus real refreshment offers: all three tail slots ride.
    T.ok(mageServices.SetRefreshment("drink", true))
    T.ok(mageServices.SetRefreshmentPrice("drink", "2"))
    T.settle(world)
    beacon = Beacons.BuildBeacon()
    T.eq(#beacon, 11, "note and offers ride together")
    T.eq(beacon[10], "2", "the drink price keeps its slot")
    T.eq(beacon[11], "Back alley teleports", "the note keeps its slot")
    listing = customer.env.Muber.State.listings.testa
    T.eq(listing.food, nil, "no food offer is invented")
    T.eq(listing.drink, "2", "the drink offer still lands")
    T.eq(listing.note, "Back alley teleports", "the note still lands")

    -- Clearing the note (and the offers) shrinks the beacon back to 8.
    T.ok(mageServices.SetNote(""))
    T.ok(mageServices.SetRefreshment("drink", false))
    T.settle(world)
    beacon = Beacons.BuildBeacon()
    T.eq(#beacon, 8, "a cleared note rides nothing")
    listing = customer.env.Muber.State.listings.testa
    T.eq(listing.note, nil, "a cleared note disappears from the listing")
    T.clean(world)
end)

T.test("MUB-36: the note sanitizes at the service boundary and packs within the cap", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    world:addClient("B")
    T.settle(world)

    local mageServices = mage.env.Muber.Services
    T.ok(mageServices.SetNote("  back\talley   teleports  "))
    T.eq(mage.env.MuberDB.note, "back alley teleports",
        "tabs and repeated spaces collapse, the ends trim")

    local longNote = string.rep("x", 80)
    T.ok(mageServices.SetNote(longNote))
    T.eq(#mage.env.MuberDB.note, 64, "the note caps at 64 characters")

    T.ok(mageServices.SetOnline(true))
    T.settle(world)
    local beacon = mage.env.Muber.Net.Beacons.BuildBeacon()
    local packed = mage.env.Muber.Protocol.Pack(beacon)
    T.ok(packed, "a max-length note still packs within the 250-byte cap")
    T.ok(#packed <= 250, "the packed beacon stays inside the addon-message limit")
    T.clean(world)
end)

T.test("MUB-34: a refreshment request lands on the booking and counts on both sides", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)

    local mageServices = mage.env.Muber.Services
    local customerServices = customer.env.Muber.Services
    T.ok(mageServices.SetOnline(true))
    T.settle(world)

    T.ok(customerServices.RequestPortal("Test A", "SW", "FD"), "a refreshment request is accepted")
    T.settle(world)
    T.eq(customer.env.MuberDB.outgoing[1].refreshments, "FD", "the outgoing record carries the request")
    T.eq(customer.env.MuberDB.stats.rider.refreshmentsRequested, 1, "the rider's counter bumps on send")
    T.eq(mage.env.MuberDB.stats.provider.refreshments, 0, "the driver's counter waits for acceptance")

    T.ok(mageServices.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(mage.env.MuberDB.stats.provider.refreshments, 1, "accepting a refreshment booking counts it")

    -- A plain request still counts as a portal.
    T.ok(customerServices.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(customer.env.MuberDB.outgoing[1].refreshments, nil, "a plain request has no refreshment flag")
    T.eq(customer.env.MuberDB.stats.rider.refreshmentsRequested, 1, "a plain request does not bump refreshments")
    T.ok(mageServices.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(mage.env.MuberDB.stats.provider.portals, 2, "a plain accepted booking still counts as a portal")
    T.eq(mage.env.MuberDB.stats.provider.refreshments, 1, "a plain booking does not count as a refreshment")
    T.clean(world)
end)

T.test("MUB-35: a rider's rating lands after an accepted ride and counts once", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)

    local mageServices = mage.env.Muber.Services
    local customerServices = customer.env.Muber.Services
    T.ok(mageServices.SetOnline(true))
    T.settle(world)

    T.ok(customerServices.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.ok(mageServices.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(customer.env.MuberDB.outgoing[1].status, "Accepted")

    -- The rating rides as a whisper-only S packet; the driver folds it into
    -- the MUB-33 stats (global count and points only, no per-city row).
    T.ok(customerServices.SendReview(4), "the rating sends after acceptance")
    T.settle(world)
    T.eq(mage.env.MuberDB.stats.provider.reviewsReceived, 1, "the driver's review count bumps")
    T.eq(mage.env.MuberDB.stats.provider.reviewPoints, 4, "the rating points bump")

    -- Both sides mark the ride reviewed: the rider cannot send twice, and a
    -- duplicate packet cannot double-count on the driver.
    T.eq(customer.env.MuberDB.outgoing[1].reviewed, true)
    T.eq(customer.env.MuberDB.outgoing[1].rating, 4)
    T.eq(mage.env.MuberDB.incoming[1].reviewed, true)
    T.eq(mage.env.MuberDB.incoming[1].rating, 4)

    T.eq(customerServices.SendReview(5), false, "a second rating for the same ride is refused")
    T.settle(world)
    T.eq(mage.env.MuberDB.stats.provider.reviewsReceived, 1, "one ride counts one review")
    T.eq(mage.env.MuberDB.stats.provider.reviewPoints, 4)
    T.clean(world)
end)

T.test("MUB-35: an invalid or premature rating is refused", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)

    T.ok(mage.env.Muber.Services.SetOnline(true))
    T.settle(world)
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)

    -- Still pending: there is no accepted ride to rate yet.
    T.eq(customer.env.Muber.Services.SendReview(4), false)

    -- Accepted, but an out-of-range or malformed rating never rides.
    T.ok(mage.env.Muber.Services.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(customer.env.Muber.Services.SendReview(0), false)
    T.eq(customer.env.Muber.Services.SendReview(6), false)
    T.eq(customer.env.Muber.Services.SendReview(2.5), false)
    T.eq(customer.env.Muber.Services.SendReview("abc"), false)
    T.eq(customer.env.MuberDB.outgoing[1].reviewed, nil, "a refused rating leaves the ride unreviewed")
    T.eq(mage.env.MuberDB.stats.provider.reviewsReceived, 0)
    T.clean(world)
end)

T.test("MUB-35: a rating from a rider with no matching ride is counted but not attributed", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    world:addClient("B")
    local stranger = world:addClient("C")
    T.settle(world)

    T.ok(mage.env.Muber.Services.SetOnline(true))
    T.settle(world)

    -- C hand-crafts an S packet as if a rider with no recorded ride rated the
    -- driver. The packet is same-faction traffic: Inbox counts it, but the
    -- driver has no accepted ride from C to attribute it to (DECISIONS.md).
    local Util = stranger.env.Muber.Util
    local Protocol = stranger.env.Muber.Protocol
    local wire = Protocol.Encode("S", "3", Util.FactionCode(), Util.RealmName() or "")
    stranger.env.C_ChatInfo_SendAddonMessage("MUBER", wire, "WHISPER", "Test A")
    world:flushPendingDeliveries()

    T.eq(mage.env.MuberDB.stats.provider.reviewsReceived, 0, "an unmatched rating is not attributed")
    T.eq(mage.env.MuberDB.stats.provider.reviewPoints, 0)
    -- The same-faction S packet is delivered to the driver's inbox and simply
    -- not attributed. That the faction check reads field 4 (the faction code)
    -- rather than field 3 (the rating) is proven by the rating-lands test above
    -- (a field-3 check would reject the rating there) and by the cross-faction
    -- test below. Gossip (K) traffic can arrive after the S, so this must not
    -- assert on incomingStats ordering.
    local delivered = false
    for _, received in ipairs(mage.received) do
        if received[3] == "WHISPER" and received[2]:match("^S~") then delivered = true; break end
    end
    T.ok(delivered, "the same-faction S packet was delivered to the driver")
    T.clean(world)
end)

T.test("MUB-35: a cross-faction rating packet never reaches the driver", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local horde = world:addClient("H", { faction = "Horde" })
    T.settle(world)

    T.ok(mage.env.Muber.Services.SetOnline(true))
    T.settle(world)

    local Util = horde.env.Muber.Util
    local Protocol = horde.env.Muber.Protocol
    local wire = Protocol.Encode("S", "5", Util.FactionCode(), Util.RealmName() or "")
    horde.env.C_ChatInfo_SendAddonMessage("MUBER", wire, "WHISPER", "Test A")
    world:flushPendingDeliveries()

    T.eq(mage.env.MuberDB.stats.provider.reviewsReceived, 0)
    T.eq(mage.env.Muber.State.incomingStats.bySender.testh, nil,
        "the cross-faction packet was rejected before it was counted")
    T.clean(world)
end)

T.test("whisper to an unknown player records a not-found back-off", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    local Transport = client.env.Muber.Transport
    local ok = Transport.SendWhisper("Ghost Peer", { "Q", "1", "A", "" }, "test:notfound")
    T.ok(ok, "whisper was queued")
    T.settle(world)

    local db = client.env.MuberDB
    local entry = db.network.offline.ghostpeer
    T.ok(entry, "not-found peer recorded in the offline table")
    T.eq(entry.reason, "NOT_FOUND")
    T.ok(client.env.Muber.State.offlineEvents >= 1, "offline event counted")
    T.clean(world)
end)

T.test("the not-found line for a Muber whisper is hidden from chat", function()
    -- The suppression filter must be registered on the client and the
    -- client-generated line must never reach chat text, while the back-off
    -- bookkeeping still runs through the addon's own handler.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    local systemFilters = 0
    for _, entry in ipairs(client.messageFilters) do
        if entry.event == "CHAT_MSG_SYSTEM" then systemFilters = systemFilters + 1 end
    end
    T.eq(systemFilters, 1, "one CHAT_MSG_SYSTEM filter registered")

    local ok = client.env.Muber.Transport.SendWhisper("Ghost Peer", { "Q", "1", "A", "" }, "test:hidden")
    T.ok(ok, "whisper queued")
    T.settle(world)

    T.ok(client.env.MuberDB.network.offline.ghostpeer, "not-found back-off recorded")
    for _, text in ipairs(world:visibleTexts("Solo")) do
        T.ok(not text:find("No player named", 1, true), "not-found line suppressed: " .. text)
    end
    T.clean(world)
end)

T.test("MUB-1: a Muber not-found is suppressed and backs off on one clock", function()
    -- Root cause of MUB-1 (repeated visible "No player named '<name>'" lines
    -- since the initial commit): Transport stamped whisper attempts with
    -- GetTime() (seconds since boot) while Discovery correlated with time()
    -- (Unix epoch), ~1.8e9 apart, so every window comparison read stale and no
    -- line was ever hidden or backed off. Widening WhisperNotFoundWindow
    -- could not fix a clock-origin mismatch. The harness now models the
    -- two clock origins (time() = GetTime() + a fixed epoch offset), so this test
    -- and the not-found suite fail if the stamp and the reader diverge again.
    -- One whisper to an offline name must both hide the line and record the
    -- NOT_FOUND back-off through the real correlation path.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    local ok = client.env.Muber.Transport.SendWhisper("Ghost Peer", { "Q", "1", "A", "" }, "test:clock")
    T.ok(ok, "whisper queued")
    T.settle(world)

    local entry = client.env.MuberDB.network.offline.ghostpeer
    T.ok(entry, "not-found peer recorded in the offline table")
    T.eq(entry.reason, "NOT_FOUND")
    for _, text in ipairs(world:visibleTexts("Solo")) do
        T.ok(not text:find("No player named", 1, true), "Muber not-found line suppressed: " .. text)
    end
    T.clean(world)
end)

T.test("a not-found line without a Muber whisper stays visible", function()
    -- Suppression is exact-match only: ordinary not-found messages (from the
    -- player's own whispers) must not be hidden.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    client:systemText("No player named 'Random Person' is currently playing.")
    T.settle(world)

    local found = false
    for _, text in ipairs(world:visibleTexts("Solo")) do
        if text:find("No player named 'Random Person'", 1, true) then found = true end
    end
    T.ok(found, "unrelated not-found line visible")
    T.clean(world)
end)

T.test("a secret not-found line after a Muber whisper is counted as suspected", function()
    -- The engine-level investigation (canaccessvalue gate in Blizzard's
    -- ChatFrameFilters ApplyFilter wrapper) says a secret-argument line can
    -- never be suppressed addon-side, so MarkOffline never runs and the peer
    -- keeps being re-probed. This test pins the diagnostics for that
    -- behavior: the suspected counter increments, the line stays visible (no
    -- filter can see it), and the peer is NOT marked offline.
    local world = T.newWorld()
    local client = world:addClient("Solo", { secretNotFound = true })
    T.settle(world)

    local ok = client.env.Muber.Transport.SendWhisper("Ghost Peer", { "Q", "1", "A", "" }, "test:secret")
    T.ok(ok, "whisper queued")
    T.settle(world)

    T.eq(client.env.Muber.State.secretNotFoundSuspected, 1, "suspected not-found counted")
    T.ok((client.env.Muber.State.secretSystemMessages or 0) >= 1, "secret line counted")
    T.ok(not client.env.MuberDB.network.offline.ghostpeer, "peer NOT marked offline (line unreadable)")
    local found = false
    for _, text in ipairs(world:visibleTexts("Solo")) do
        if text:find("No player named 'Ghost Peer'", 1, true) then found = true end
    end
    T.ok(found, "secret line visible: filters cannot suppress it")
    T.clean(world)
end)

T.test("a secret system line without a recent Muber whisper is not suspected", function()
    -- The counter must stay zero for secret lines that are not correlated
    -- with a Muber whisper window, so /muber debug can tell suspected
    -- not-found responses apart from unrelated secret lines.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    client:systemSecretText("Some other system message.")
    T.settle(world)

    T.eq(client.env.Muber.State.secretSystemMessages, 1, "secret line counted")
    T.ok(not client.env.Muber.State.secretNotFoundSuspected, "no suspicion without a whisper")
    T.clean(world)
end)

T.test("beta.9: a readable not-found line with no recent whisper is counted and recorded", function()
    -- These diagnostics capture what CHAT_MSG_SYSTEM actually delivers: every
    -- line counted, and the last few recorded with their issecretvalue verdict
    -- and, when plain, a short excerpt. A not-found-shaped line that matches
    -- no recent whisper is counted separately, which pins the failure between
    -- wording and whisper window.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    client:systemText("No player named 'Random Person' is currently playing.")
    T.settle(world)

    local state = client.env.Muber.State
    T.eq(state.systemMessagesSeen, 1, "delivered system line counted")
    T.eq(state.notFoundPatternUnmatched, 1, "not-found-shaped line without a whisper counted")
    local log = state.systemLineLog
    T.eq(type(log), "table", "ring buffer created")
    T.eq(#log, 1, "one line recorded")
    T.eq(log[1].verdict, "plain", "readable line verdict recorded")
    T.ok(log[1].text:find("No player named 'Random Person'", 1, true),
        "readable excerpt recorded: " .. tostring(log[1].text))
    T.clean(world)
end)

T.test("beta.9: a secret line is recorded as secret without storing its value", function()
    -- Secret-values rule: never store a secret. The ring buffer keeps the
    -- issecretvalue verdict and a literal marker, never the value itself.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    client:systemSecretText("No player named 'Ghost Peer' is currently playing.")
    T.settle(world)

    local state = client.env.Muber.State
    T.eq(state.systemMessagesSeen, 1, "delivered system line counted")
    T.eq(state.secretSystemMessages, 1, "secret line counted")
    local log = state.systemLineLog
    T.eq(#log, 1, "one line recorded")
    T.eq(log[1].verdict, "secret", "secret verdict recorded")
    T.eq(log[1].text, "<secret>", "secret value never stored, only the verdict")
    T.clean(world)
end)

T.test("beta.9: the system-line ring buffer keeps only the last 12 lines", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    for index = 1, 15 do
        client:systemText("System line number " .. index .. ".")
    end
    T.settle(world)

    local state = client.env.Muber.State
    local log = state.systemLineLog
    T.eq(#log, 12, "ring buffer capped at 12")
    T.eq(log[1].text, "System line number 4.", "oldest lines dropped first")
    T.eq(log[12].text, "System line number 15.", "newest line kept")
    T.eq(state.systemMessagesSeen, 15, "every line still counted")
    T.clean(world)
end)

T.test("beta.9: the secret-lines report prints the totals and the ring buffer", function()
    -- /muber debug and /muber nettest both call ReportSecretLines; the report
    -- must show the new totals and the recorded lines, or the playtest cannot
    -- use it to identify what the client delivers.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    client:systemSecretText("No player named 'Ghost Peer' is currently playing.")
    T.settle(world)

    client.env.Muber.Net.Diagnostics.ReportSecretLines()

    local foundTotal, foundVerdict = false, false
    for _, text in ipairs(world:visibleTexts("Solo")) do
        if text:find("System chat lines delivered to Muber: 1", 1, true) then foundTotal = true end
        if text:find("[secret] <secret>", 1, true) then foundVerdict = true end
    end
    T.ok(foundTotal, "total delivered count printed")
    T.ok(foundVerdict, "ring buffer line printed")
    T.clean(world)
end)

T.test("beta.10: a not-found line with Unicode curly quotes is correlated and hidden", function()
    -- Beta.9 field data: the lines arrive plain, carry the exact
    -- "No player named ..." prefix, yet every single line failed correlation.
    -- The remaining systematic suspect is the quote characters: the extractor
    -- only accepted ASCII ' or ", while a modern client can wrap the name in
    -- UTF-8 curly quotes. The tolerant extractor must correlate the line,
    -- record the back-off and hide it from chat.
    local world = T.newWorld()
    local client = world:addClient("Solo", { notFoundQuotes = "unicode" })
    T.settle(world)

    local ok = client.env.Muber.Transport.SendWhisper("Ghost Peer", { "Q", "1", "A", "" }, "test:unicode")
    T.ok(ok, "whisper queued")
    T.settle(world)

    T.ok(client.env.MuberDB.network.offline.ghostpeer, "not-found back-off recorded")
    for _, text in ipairs(world:visibleTexts("Solo")) do
        T.ok(not text:find("No player named", 1, true), "curly-quote line suppressed: " .. text)
    end
    T.clean(world)
end)

T.test("beta.10: a not-found response arriving after the old 20s window still correlates", function()
    -- The whisper correlation window was 20s; a slow response (or a busy chat
    -- pipeline) could expire the entry before the line arrives, leaving the
    -- line visible and the peer re-probed. The window is now wider: a response
    -- 30s old must still correlate, mark the peer offline and be hidden.
    local world = T.newWorld()
    local client = world:addClient("Solo", { notFoundDelay = 30 })
    T.settle(world)

    local ok = client.env.Muber.Transport.SendWhisper("Ghost Peer", { "Q", "1", "A", "" }, "test:late")
    T.ok(ok, "whisper queued")
    world:advance(35)
    T.settle(world)

    T.ok(client.env.MuberDB.network.offline.ghostpeer, "late not-found still marks the peer offline")
    for _, text in ipairs(world:visibleTexts("Solo")) do
        T.ok(not text:find("Ghost Peer", 1, true), "late not-found line suppressed: " .. text)
    end
    T.clean(world)
end)

T.test("beta.10: mismatch diagnostics separate a bad name read from a missing whisper", function()
    -- When a not-found-shaped line still matches nothing, /muber debug must
    -- say why: the extractor could not read a name (wording or quote
    -- characters we do not know), or the whisper table held no entry for the
    -- name at all (evicted, never sent, or the line had no probe behind it).
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    client:systemText("No player named 'Random Person' is currently playing.")
    client:systemText("No player named 'Random Person' is not online right now.")
    T.settle(world)

    local state = client.env.Muber.State
    T.eq(state.notFoundPatternUnmatched, 2, "both lines counted as unmatched")
    T.eq(state.notFoundWhisperMissing, 1, "readable name with no whisper entry counted")
    T.eq(state.notFoundExtractFailed, 1, "unreadable wording counted")
    T.clean(world)
end)

T.test("beta.10: a response older than the window stays visible and counts as stale", function()
    -- The window bounds correlation on purpose: a response that arrives after
    -- it must not be hidden (it may belong to someone else's whisper), and the
    -- diagnostics must call the whisper entry stale rather than missing. The
    -- window is 60s, so the pin sits just beyond it at 70s.
    local world = T.newWorld()
    local client = world:addClient("Solo", { notFoundDelay = 70 })
    T.settle(world)

    local ok = client.env.Muber.Transport.SendWhisper("Ghost Peer", { "Q", "1", "A", "" }, "test:stale")
    T.ok(ok, "whisper queued")
    world:advance(75)
    T.settle(world)

    local state = client.env.Muber.State
    T.eq(state.notFoundWhisperStale, 1, "stale whisper entry counted")
    local found = false
    for _, text in ipairs(world:visibleTexts("Solo")) do
        if text:find("Ghost Peer", 1, true) then found = true end
    end
    T.ok(found, "response older than the window stays visible")
    T.ok(not client.env.MuberDB.network.offline.ghostpeer, "peer NOT marked offline from a stale entry")
    T.clean(world)
end)

T.test("a silent trusted peer is taken offline instead of re-probed every round", function()
    -- MUB-1 option B (beta.7): on Forever the not-found line can arrive as an
    -- unreadable secret value, so the reactive MarkOffline path never runs and
    -- a trusted peer that never answers is re-probed every round. The round
    -- must bound this addon-side: at most one probe per silent episode, then
    -- the peer goes offline with reason SILENT.
    local world = T.newWorld()
    local client = world:addClient("Alara", { secretNotFound = true })
    T.settle(world)

    local Discovery = client.env.Muber.Net.Discovery
    -- A directly heard peer that never answers; its not-found lines arrive
    -- secret (secretNotFound), so only the round-level bound can stop it.
    T.ok(Discovery.RememberDirect("Silent Peer", "Silent Peer", "WHISPER", "H"), "peer seeded")

    local function probesTo(name)
        local count = 0
        for _, sent in ipairs(client.sent) do
            if sent[3] == "WHISPER" and sent[4] == name then count = count + 1 end
        end
        return count
    end

    -- Round 1: the peer gets its single probe.
    world:advance(10)
    Discovery.WhisperRound("full", true)
    T.settle(world)
    T.eq(probesTo("Silent Peer"), 1, "one probe sent")
    T.ok(client.env.MuberDB.network.direct.silentpeer, "peer still active after one probe")
    T.ok(not client.env.MuberDB.network.offline.silentpeer, "no offline record yet")

    -- Round 2 after the gap: the bound fires instead of a second probe.
    world:advance(20)
    Discovery.WhisperRound("full", true)
    T.settle(world)
    T.eq(probesTo("Silent Peer"), 1, "no second probe for a silent peer")
    local offline = client.env.MuberDB.network.offline.silentpeer
    T.ok(offline, "silent peer marked offline")
    T.eq(offline.reason, "SILENT")
    T.ok(not offline.rejectedUntil, "one probe keeps the short cooldown only")
    T.ok(not client.env.MuberDB.network.direct.silentpeer, "peer removed from the direct table")

    -- Round 3: the peer is gone from every table; nothing to probe.
    world:advance(20)
    Discovery.WhisperRound("full", true)
    T.settle(world)
    T.eq(probesTo("Silent Peer"), 1, "no further probes in later rounds")

    -- The visible storm is bounded: at most one not-found line per silent
    -- episode (the first line may still be visible; that residue is parked).
    local lines = 0
    for _, text in ipairs(world:visibleTexts("Alara")) do
        if text:find("No player named 'Silent Peer'", 1, true) then lines = lines + 1 end
    end
    T.eq(lines, 1, "one visible not-found line for the whole episode")
    T.clean(world)
end)

T.test("inbound traffic re-establishes a silent peer with a fresh probe budget", function()
    -- The SILENT bound must not be permanent: inbound traffic (RememberPeer /
    -- RememberDirect) lifts the offline record, and a rediscovered peer earns
    -- one more probe before the bound fires again.
    local world = T.newWorld()
    local client = world:addClient("Alara", { secretNotFound = true })
    T.settle(world)

    local Discovery = client.env.Muber.Net.Discovery
    T.ok(Discovery.RememberDirect("Silent Peer", "Silent Peer", "WHISPER", "H"), "peer seeded")

    local function probesTo(name)
        local count = 0
        for _, sent in ipairs(client.sent) do
            if sent[3] == "WHISPER" and sent[4] == name then count = count + 1 end
        end
        return count
    end

    -- First episode: one probe, then the bound takes the peer offline.
    world:advance(10)
    Discovery.WhisperRound("full", true)
    T.settle(world)
    T.eq(probesTo("Silent Peer"), 1, "first episode probe")
    world:advance(20)
    Discovery.WhisperRound("full", true)
    T.settle(world)
    T.ok(client.env.MuberDB.network.offline.silentpeer, "peer offline after the silent episode")

    -- The peer comes back through the verified-contact path.
    T.ok(Discovery.RememberPeer("Silent Peer", "Silent Peer", "WHISPER"), "peer re-established")
    T.ok(not client.env.MuberDB.network.offline.silentpeer, "offline record lifted by inbound traffic")
    T.ok(client.env.MuberDB.network.peers.silentpeer, "peer restored as a verified contact")

    -- Fresh budget: the next round probes it once more.
    world:advance(20)
    Discovery.WhisperRound("full", true)
    T.settle(world)
    T.eq(probesTo("Silent Peer"), 2, "re-established peer gets one fresh probe")

    -- And the bound fires again after that single probe.
    world:advance(20)
    Discovery.WhisperRound("full", true)
    T.settle(world)
    T.eq(probesTo("Silent Peer"), 2, "the bound applies again to the re-established peer")
    T.eq(client.env.MuberDB.network.offline.silentpeer.reason, "SILENT")
    T.clean(world)
end)

T.test("/muber debug prints the secret not-found counters", function()
    -- The two secret counters must print inside the /muber debug branch, not
    -- only in the Network self-test report.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    client:systemSecretText("Some unreadable system line.")
    T.settle(world)
    T.ok((client.env.Muber.State.secretSystemMessages or 0) >= 1, "secret line counted")

    client.env.SlashCmdList.MUBER("debug")
    local secretSeen, suspected = false, false
    for _, text in ipairs(world:visibleTexts("Solo")) do
        if text:find("Unreadable (secret) system chat lines seen:", 1, true) then
            secretSeen = true
            T.ok(not text:find(": 0", 1, true), "counter prints its value, not zero")
        end
        if text:find("suspected not-found", 1, true) then suspected = true end
    end
    T.ok(secretSeen, "secret line counter printed by /muber debug")
    T.ok(suspected, "suspected not-found counter printed by /muber debug")
    T.clean(world)
end)

T.test("InstallFilters retries from the maintenance ticker after a failure", function()
    -- Hardening: a failed install (API missing or throwing) is counted and
    -- retried by the 5s maintenance ticker instead of being marked done.
    local world = T.newWorld()
    local client = world:addClient("Flaky", { chatFiltersThrow = true })
    T.settle(world)

    local Transport = client.env.Muber.Transport
    T.eq(Transport.filtersInstalled, false, "not installed while the API throws")
    T.ok(Transport.filterInstallAttempts >= 1, "install attempted")
    T.ok(Transport.filterInstallFailures >= 1, "failure counted")

    -- Repair the API the way a late UI load would, then let the ticker retry.
    client.env.ChatFrame_AddMessageEventFilter = function(event, fn)
        for _, entry in ipairs(client.messageFilters) do
            if entry.event == event and entry.fn == fn then return end
        end
        client.messageFilters[#client.messageFilters + 1] = { event = event, fn = fn }
    end
    world:advance(6)
    T.eq(Transport.filtersInstalled, true, "installed on the retry tick")
    T.clean(world)
end)

T.test("InstallFilters survives a client without the filter API", function()
    local world = T.newWorld()
    local client = world:addClient("Ancient", { noChatFilters = true })
    T.settle(world)

    local Transport = client.env.Muber.Transport
    T.eq(Transport.filtersInstalled, false, "not installed without the API")
    T.ok(Transport.filterInstallFailures >= 1, "missing API counted as a failure")
    T.clean(world)
end)

T.test("offline beacon removes the listing", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)

    mage.env.Muber.Services.SetOnline(true)
    T.settle(world)
    T.ok(customer.env.Muber.State.listings.testa, "listing present before offline")

    -- Going offline broadcasts X and clears the local online flag.
    mage.env.Muber.Services.SetOnline(false)
    T.settle(world)

    T.eq(mage.env.MuberDB.online, false)
    T.eq(customer.env.Muber.State.listings.testa, nil)
    T.clean(world)
end)

T.test("MUB-3 B1: stale legacy and helper candidates are not probed", function()
    -- The beta.9 storm: 49 stale candidates, most logged out long before the
    -- probe, re-whispered every retry gap. A candidate is only probe-eligible
    -- while its latest suggestion is fresh: 30 min for LEGACY, 2 h for
    -- HELPER/SEED. Trusted contacts and directly heard peers keep their
    -- existing bounds and stay probe-eligible regardless of age.
    local world = T.newWorld()
    local client = world:addClient("Gate")
    T.settle(world)

    local Discovery = client.env.Muber.Net.Discovery
    local Util = client.env.Muber.Util
    local candidates = client.env.MuberDB.network.candidates

    T.ok(Discovery.Discover("Old Timer", "LEGACY", "Someone"), "legacy candidate seeded")
    T.ok(Discovery.Discover("Old Helper", "HELPER", "Someone"), "helper candidate seeded")
    T.ok(Discovery.Discover("Fresh Face", "LEGACY", "Someone"), "fresh legacy candidate seeded")
    T.ok(Discovery.RememberPeer("Trusted Pal", "Trusted Pal", "WHISPER"), "trusted contact seeded")

    local now = world.time
    candidates[Util.NameKey("Old Timer")].suggestedAt = now - 4000 -- past ProbeFreshLegacy (1800)
    candidates[Util.NameKey("Old Helper")].suggestedAt = now - 8000 -- past ProbeFreshHelper (7200)
    client.env.MuberDB.network.peers[Util.NameKey("Trusted Pal")].seenAt = now - 5000

    world:advance(10)
    Discovery.WhisperRound("full", true)
    T.settle(world)

    local function probesTo(name)
        local count = 0
        for _, sent in ipairs(client.sent) do
            if sent[3] == "WHISPER" and sent[4] == name then count = count + 1 end
        end
        return count
    end
    T.eq(probesTo("Fresh Face"), 1, "a fresh legacy candidate is probed")
    T.eq(probesTo("Old Timer"), 0, "a stale legacy candidate is not probed")
    T.eq(probesTo("Old Helper"), 0, "a stale helper candidate is not probed")
    T.eq(probesTo("Trusted Pal"), 1, "a trusted contact is probed regardless of age")
    T.clean(world)
end)

T.test("MUB-3 B2: consecutive not-found bounces escalate the back-off and inbound resets it", function()
    -- Wuber's OFFLINE_FOR / OFFLINE_FOUNDER / OFFLINE_AGAIN, mirrored: the
    -- first not-found bounce cools down for OfflineCooldown (300 s), a second
    -- consecutive bounce for 1800 s, a third or later for 3600 s. Any inbound
    -- traffic from the name resets the count.
    local world = T.newWorld()
    local client = world:addClient("Backoff")
    T.settle(world)
    -- The forced probe gap (15 s) is measured from epoch zero for a new
    -- record, so the clock must be past it before the first probe.
    world:advance(10)

    local Discovery = client.env.Muber.Net.Discovery
    local db = client.env.MuberDB.network
    local function offlineEntry() return db.offline.ghostpeer end
    local function bounceCount() return db.bounces and db.bounces.ghostpeer and db.bounces.ghostpeer.n or 0 end
    -- MarkOffline stamps untilAt on Discovery's epoch clock (UtilMod.Now(),
    -- time()), the same clock its readers use. Assert against that clock, not
    -- the harness boot clock (world.time / GetTime); the two differ by the
    -- fixed epoch offset the harness now models (MUB-1).
    local function epochNow() return client.env.time() end

    -- Bounce 1: probe, the harness's not-found response correlates, and the
    -- peer goes offline for the flat cooldown.
    T.ok(Discovery.Discover("Ghost Peer", "LEGACY", "Someone"), "candidate seeded")
    T.ok(Discovery.Probe("Ghost Peer", true), "probe sent")
    T.settle(world)
    T.ok(offlineEntry(), "first not-found marks the peer offline")
    T.eq(bounceCount(), 1, "first bounce counted")
    T.ok(offlineEntry().untilAt > epochNow() + 250 and offlineEntry().untilAt < epochNow() + 350,
        "first bounce cools down for 300 s")

    -- Bounce 2 after the cooldown: the escalation applies.
    world:advance(310)
    T.ok(Discovery.Discover("Ghost Peer", "LEGACY", "Someone"), "rediscovered after the cooldown")
    T.ok(Discovery.Probe("Ghost Peer", true), "re-probed")
    T.settle(world)
    T.eq(bounceCount(), 2, "second consecutive bounce counted")
    T.ok(offlineEntry().untilAt > epochNow() + 1500 and offlineEntry().untilAt < epochNow() + 2100,
        "second bounce cools down for 1800 s")

    -- Bounce 3: the longest cooldown.
    world:advance(1810)
    T.ok(Discovery.Discover("Ghost Peer", "LEGACY", "Someone"), "rediscovered again")
    T.ok(Discovery.Probe("Ghost Peer", true), "probed again")
    T.settle(world)
    T.eq(bounceCount(), 3, "third bounce counted")
    T.ok(offlineEntry().untilAt > epochNow() + 3300 and offlineEntry().untilAt < epochNow() + 3900,
        "third bounce cools down for 3600 s")

    -- Inbound traffic resets the count: the next not-found is a first bounce.
    T.ok(Discovery.RememberDirect("Ghost Peer", "Ghost Peer", "WHISPER", "H"), "inbound traffic")
    T.eq(bounceCount(), 0, "bounce count reset by inbound traffic")
    T.ok(Discovery.Probe("Ghost Peer", true), "probed after inbound")
    T.settle(world)
    T.eq(bounceCount(), 1, "post-reset not-found counted as a first bounce")
    T.ok(offlineEntry().untilAt > epochNow() + 250 and offlineEntry().untilAt < epochNow() + 350,
        "post-reset cooldown is flat again")
    T.clean(world)
end)

T.test("MUB-3 B3: unmatched not-found lines during active probing pause the rounds and warn", function()
    -- Every defense in the correlation path can fail silently; the
    -- calibration layer makes a broken mechanism loud: three
    -- not-found-shaped lines that match no recent whisper while probes
    -- are flowing trip the suspect flag, automatic rounds pause for
    -- NotFoundSuspectPause, a warning prints, and rounds resume afterwards.
    -- A forced scan (the player's own /muber scan) still answers during the
    -- pause.
    local world = T.newWorld()
    local client = world:addClient("Calib")
    T.settle(world)

    local Discovery = client.env.Muber.Net.Discovery
    local State = client.env.Muber.State

    local function whispersTo(name)
        local count = 0
        for _, sent in ipairs(client.sent) do
            if sent[3] == "WHISPER" and sent[4] == name then count = count + 1 end
        end
        return count
    end

    T.ok(Discovery.Discover("Probe Bait", "LEGACY", "Someone"), "candidate seeded")
    world:advance(10)
    T.ok(Discovery.Probe("Probe Bait", true), "probe sent, the flow window is open")
    T.settle(world)

    -- Two unmatched lines: counted, but below the threshold.
    client:systemText("No player named 'Stranger One' is currently playing.")
    client:systemText("No player named 'Stranger Two' is currently playing.")
    T.settle(world)
    T.eq(State.notFoundSuspectStreak, 2, "unmatched flow lines counted")
    T.ok((State.notFoundSuspectUntil or 0) == 0, "no pause below the threshold")

    -- The third line trips the flag.
    client:systemText("No player named 'Stranger Three' is currently playing.")
    T.settle(world)
    T.ok((State.notFoundSuspectUntil or 0) > world.time, "suspect pause armed")
    T.eq(State.notFoundSuspectStreak, 0, "streak resets after tripping")
    local warned = false
    for _, text in ipairs(world:visibleTexts("Calib")) do
        if text:find("suspect", 1, true) then warned = true end
    end
    T.ok(warned, "warning printed when the flag trips")

    -- The debug report shows the calibration state while the pause is armed.
    client.env.Muber.Net.Diagnostics.ReportSecretLines()
    local paused = false
    for _, text in ipairs(world:visibleTexts("Calib")) do
        if text:find("automatic rounds paused", 1, true) then paused = true end
    end
    T.ok(paused, "debug report shows the suspect pause")

    -- Automatic rounds are paused while suspect. Advance past the round gap
    -- so a zero selection can only come from the pause, and let the
    -- maintenance ticker run its own paused rounds in between.
    T.ok(Discovery.Discover("Fresh Face", "LEGACY", "Someone"), "second candidate seeded")
    world:advance(60)
    T.eq(Discovery.WhisperRound("full", false), 0, "a paused round selects nothing")
    T.eq(whispersTo("Fresh Face"), 0, "paused maintenance rounds send no probe")

    -- A forced scan still answers during the pause.
    Discovery.WhisperRound("full", true)
    T.settle(world)
    T.eq(whispersTo("Fresh Face"), 1, "a forced scan probes during the pause")

    -- After the pause expires, automatic rounds resume on their own.
    T.ok(Discovery.Discover("Late Bait", "LEGACY", "Someone"), "third candidate seeded")
    world:advance(320)
    T.ok(whispersTo("Late Bait") >= 1, "automatic rounds resume after the pause")
    T.clean(world)
end)

T.test("MUB-3 B3: a not-found line with no probe behind it never trips the suspect flag", function()
    -- The player's own whisper to a stranger produces the same line with no
    -- Muber probe behind it. Those lines stay visible (the beta.10 decision)
    -- and must not trip the calibration flag: without a recent probe the
    -- streak does not build.
    local world = T.newWorld()
    local client = world:addClient("Own")
    T.settle(world)

    local State = client.env.Muber.State
    for index = 1, 5 do
        client:systemText("No player named 'Someone Else " .. index .. "' is currently playing.")
    end
    T.settle(world)
    T.eq(State.notFoundPatternUnmatched, 5, "all five lines counted as unmatched")
    T.eq(State.notFoundSuspectStreak, 0, "no streak without a probe behind the lines")
    T.ok((State.notFoundSuspectUntil or 0) == 0, "no suspect pause from user-caused lines")
    T.clean(world)
end)

T.test("MUB-4: beacon whispers to a gone rider stop after one not-found", function()
    -- A rider that logged out must not keep receiving beacon whispers for the
    -- whole RiderKeep window: its first not-found line takes the name offline,
    -- and SendToRiders must then skip and drop the rider. Before the fix the
    -- module-local riders table was invisible to MarkOffline, so the heartbeat
    -- re-whispered the gone name every ~65 s (about 5 whispers in 300 s), each
    -- one provoking another not-found line.
    local world = T.newWorld()
    local provider = world:addClient("Beacon", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    T.ok(provider.env.Muber.Services.SetOnline(true))
    T.settle(world)

    -- "Gone Rider" is not a client in the world, so the harness answers every
    -- whisper to it with a not-found line: the response the fix keys on.
    local Beacons = provider.env.Muber.Net.Beacons
    Beacons.HeardQuery("Gone Rider", { "Q", "1", "A", "" }, "WHISPER")
    T.settle(world)

    -- Pack format is "K~V~..."; count D beacon whispers only. The H presence
    -- reply to the query is not a beacon and stays out of this count.
    local function beaconsTo(name)
        local count = 0
        for _, sent in ipairs(provider.sent) do
            if sent[3] == "WHISPER" and sent[4] == name and sent[2]:sub(1, 2) == "D~" then
                count = count + 1
            end
        end
        return count
    end
    T.eq(beaconsTo("Gone Rider"), 1, "the query reply beacon went out once")
    T.ok(provider.env.MuberDB.network.offline.gonerider, "the not-found line took the rider offline")

    -- The heartbeats fit several rounds in 300 s. Before the fix each one
    -- re-whispered the gone rider; after the fix the offline record suppresses
    -- all of them and the rider is dropped from the table.
    world:advance(300)
    T.eq(beaconsTo("Gone Rider"), 1, "no beacon whisper while the rider is offline")
    T.ok(not provider.env.Muber.State.riders.gonerider, "the gone rider was dropped from the rider table")
    T.clean(world)
end)

T.test("MUB-4: a rider's goodbye removes it from the rider table", function()
    -- A rider that sends its goodbye is telling every provider it is leaving.
    -- The provider must forget it as a rider, not only as a contact: before
    -- the fix only Presence.ReceiveGoodbye ran and the module-local riders
    -- table kept the name until RiderKeep expired, beaconing a client that
    -- had already left.
    local world = T.newWorld()
    local provider = world:addClient("Beacon", { spells = ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("Rider")
    T.settle(world)
    T.ok(provider.env.Muber.Services.SetOnline(true))
    T.settle(world)

    -- The rider queries the provider by whisper; the provider records it.
    T.ok(rider.env.Muber.Net.Beacons.SendWhisperQuery("Test Beacon"))
    T.settle(world)
    T.ok(provider.env.Muber.State.riders.testrider, "the querying client is recorded as a rider")

    -- The rider turns presence off; its goodbye must also forget the rider.
    T.ok(rider.env.Muber.Net.Presence.SetEnabled(false))
    T.settle(world)
    T.ok(not provider.env.Muber.State.riders.testrider, "the goodbye forgot the rider")
    T.clean(world)
end)

T.test("MUB-5: goodbye whispers skip contacts not heard from recently", function()
    -- /muber disconnect once whispered a goodbye to every saved contact
    -- filtered only by the 14-day PeerTTL, so a contact saved in an earlier
    -- session and not heard from since login earned a not-found line. A
    -- contact gets a goodbye whisper only when it whispered us within
    -- GoodbyeFresh (1800 s).
    local world = T.newWorld()
    local client = world:addClient("Leaver")
    T.settle(world)

    local Discovery = client.env.Muber.Net.Discovery
    local Presence = client.env.Muber.Net.Presence
    local Util = client.env.Muber.Util
    local peers = client.env.MuberDB.network.peers

    T.ok(Discovery.RememberPeer("Fresh Pal", "Fresh Pal", "WHISPER"), "fresh contact seeded")
    T.ok(Discovery.RememberPeer("Stale Pal", "Stale Pal", "WHISPER"), "stale contact seeded")

    -- Age the stale contact 4000 s, past GoodbyeFresh (1800 s), on the epoch
    -- clock the freshness reader uses (UtilMod.Now() = time()), not the boot
    -- clock, so the age is exact and the assertion pins the real boundary.
    peers[Util.NameKey("Stale Pal")].seenAt = client.env.time() - 4000

    T.ok(Presence.SetEnabled(false))
    T.settle(world)

    -- Pack format is "K~V~..."; count G goodbye whispers only. The channel G
    -- (when the client is on MuberNet) is CHANNEL distribution and stays out.
    local function goodbyesTo(name)
        local count = 0
        for _, sent in ipairs(client.sent) do
            if sent[3] == "WHISPER" and sent[4] == name and sent[2]:sub(1, 2) == "G~" then
                count = count + 1
            end
        end
        return count
    end
    T.eq(goodbyesTo("Fresh Pal"), 1, "the fresh contact gets the goodbye")
    T.eq(goodbyesTo("Stale Pal"), 0, "the stale contact is not whispered")
    T.clean(world)
end)
T.test("MUB-21: disconnect leaves MuberNet and /muber on rejoins", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    T.ok(client.env.Muber.Transport.OnNetwork(), "the client starts on MuberNet")

    client.env.Muber.Services.Disconnect()
    T.ok(not client.env.Muber.Transport.OnNetwork(), "disconnect leaves MuberNet")
    T.eq(#client.channelList, 2, "the MuberNet channel entry is removed")

    -- The 5s maintenance ticker must not silently re-join while disconnected.
    T.settle(world)
    T.ok(not client.env.Muber.Transport.OnNetwork(), "the ticker does not re-join while disconnected")

    -- /muber on re-joins through the normal join path.
    client.env.SlashCmdList.MUBER("on")
    T.settle(world)
    T.ok(client.env.Muber.Transport.OnNetwork(), "/muber on re-joins MuberNet")
    T.clean(world)
end)
