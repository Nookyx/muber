-- /35/36: Muber Eats offers and requests, the driver note and the
-- rider rating, from beacon to listing to stats. Everything runs
-- through the module boundary.
local T, H = ...


T.test("the beacon carries Muber Eats offers and they land on the listing", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)

    T.ok(driver.env.MuberX.Services.SetOnline(true))
    T.settle(world)
    local Beacons = driver.env.MuberX.Mesh.Beacons
    local beacon = Beacons.BuildBeacon()
    T.eq(#beacon, 7, "nothing rides before the muberxXEats are configured")

    -- The Offer Rides checkboxes are the only writers of the offer state; the
    -- service setter broadcasts the new beacon, so the rider hears it the
    -- same way the in-game toggle does.
    local driverServices = driver.env.MuberX.Services
    T.ok(driverServices.SetMuberXEats("food", true))
    T.ok(driverServices.SetMuberXEats("water", true))
    T.ok(driverServices.SetMuberXEatsPrice("water", "2"))
    T.settle(world)
    beacon = Beacons.BuildBeacon()
    T.eq(beacon[8], "1", "checked food with an empty price rides the eats default")
    T.eq(beacon[9], "2", "the water price rides as a string")

    local listing = rider.env.MuberX.State.listings.testa
    T.ok(listing, "the rider has the listing")
    T.eq(listing.food, "1", "the food offer rides the eats default")
    T.eq(listing.water, "2", "the priced water offer lands on the listing")

    -- Unchecking an offer hides it from the wire.
    T.ok(driverServices.SetMuberXEats("food", false))
    T.settle(world)
    listing = rider.env.MuberX.State.listings.testa
    T.eq(listing.food, nil, "an unchecked food offer disappears from the listing")
    T.eq(listing.water, "2", "the water offer is unaffected")
    T.clean(world)
end)

T.test("the beacon carries the driver note and it lands on the listing", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)

    T.ok(driver.env.MuberX.Services.SetOnline(true))
    T.settle(world)
    local Beacons = driver.env.MuberX.Mesh.Beacons
    local beacon = Beacons.BuildBeacon()
    T.eq(#beacon, 7, "nothing rides before the note is set")

    local driverServices = driver.env.MuberX.Services
    T.ok(driverServices.SetNote("Back alley teleports"))
    T.settle(world)
    beacon = Beacons.BuildBeacon()
    T.eq(#beacon, 10, "the note rides with placeholder Muber Eats fields")
    T.eq(beacon[8], "", "the Muber Eats slot rides empty with only a note")
    T.eq(beacon[9], "", "the water slot rides empty with only a note")
    T.eq(beacon[10], "Back alley teleports", "the note rides as field 10")

    local listing = rider.env.MuberX.State.listings.testa
    T.ok(listing, "the rider has the listing")
    T.eq(listing.note, "Back alley teleports", "the note lands on the listing")

    -- Note plus real Muber Eats offers: all three tail slots ride.
    T.ok(driverServices.SetMuberXEats("water", true))
    T.ok(driverServices.SetMuberXEatsPrice("water", "2"))
    T.settle(world)
    beacon = Beacons.BuildBeacon()
    T.eq(#beacon, 10, "note and offers ride together")
    T.eq(beacon[9], "2", "the water price keeps its slot")
    T.eq(beacon[10], "Back alley teleports", "the note keeps its slot")
    listing = rider.env.MuberX.State.listings.testa
    T.eq(listing.food, nil, "no food offer is invented")
    T.eq(listing.water, "2", "the water offer still lands")
    T.eq(listing.note, "Back alley teleports", "the note still lands")

    -- Clearing the note (and the offers) shrinks the beacon back to 7.
    T.ok(driverServices.SetNote(""))
    T.ok(driverServices.SetMuberXEats("water", false))
    T.settle(world)
    beacon = Beacons.BuildBeacon()
    T.eq(#beacon, 7, "a cleared note rides nothing")
    listing = rider.env.MuberX.State.listings.testa
    T.eq(listing.note, nil, "a cleared note disappears from the listing")
    T.clean(world)
end)

T.test("the note sanitizes at the service boundary and packs within the cap", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    world:addClient("B")
    T.settle(world)

    local driverServices = driver.env.MuberX.Services
    T.ok(driverServices.SetNote(" back\talley teleports "))
    T.eq(driver.env.MuberXDB.note, "back alley teleports",
        "tabs and repeated spaces collapse, the ends trim")

    local longNote = string.rep("x", 80)
    T.ok(driverServices.SetNote(longNote))
    T.eq(#driver.env.MuberXDB.note, 48, "the note caps at 48 characters")

    T.ok(driverServices.SetOnline(true))
    T.settle(world)
    local beacon = driver.env.MuberX.Mesh.Beacons.BuildBeacon()
    local packed = driver.env.MuberX.Protocol.Pack(beacon)
    T.ok(packed, "a max-length note still packs within the 250-byte cap")
    T.ok(#packed <= 250, "the packed beacon stays inside the addon-message limit")
    T.clean(world)
end)

T.test("the friendly whispers state the total price including Muber Eats", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    local driverServices = driver.env.MuberX.Services
    T.ok(driverServices.SetOnline(true))
    driverServices.SetMuberXEats("food", true)
    driverServices.SetMuberXEats("water", true)
    driverServices.SetMuberXEatsPrice("food", "2")
    driverServices.SetMuberXEatsPrice("water", "1")
    T.settle(world)
    -- Portal default 1g + food 2g + water 1g = 4g total.
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW", "FW"))
    T.settle(world)
    T.eq(#rider.plainChats, 1, "the requester sent one friendly note")
    T.ok(rider.plainChats[1].text:find("4g", 1, true), "the request whisper states the total, not just the portal price")
    T.ok(driverServices.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(#driver.plainChats, 1, "the driver sent one friendly reply")
    T.ok(driver.plainChats[1].text:find("4g", 1, true), "the accept whisper states the total")
    T.clean(world)
end)

T.test("a Muber Eats request lands on the booking and counts on both sides", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)

    local driverServices = driver.env.MuberX.Services
    local customerServices = rider.env.MuberX.Services
    T.ok(driverServices.SetOnline(true))
    T.settle(world)

    T.ok(customerServices.RequestPortal("Test A", "SW", "FW"), "a Muber Eats request is accepted")
    T.settle(world)
    T.eq(rider.env.MuberXDB.outgoing[1].muberxXEats, "FW", "the outgoing record carries the request")
    T.eq(rider.env.MuberXDB.stats.rider.muberxXEatsRequested, 1, "the rider's counter bumps on send")
    T.eq(driver.env.MuberXDB.stats.driver.muberxXEats, 0, "the driver's counter waits for acceptance")

    T.ok(driverServices.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(driver.env.MuberXDB.stats.driver.muberxXEats, 1, "accepting a Muber Eats booking counts it")

    -- A plain request still counts as a portal.
    T.ok(customerServices.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(rider.env.MuberXDB.outgoing[1].muberxXEats, nil, "a plain request has no Muber Eats flag")
    T.eq(rider.env.MuberXDB.stats.rider.muberxXEatsRequested, 1, "a plain request does not bump muberxXEats")
    T.ok(driverServices.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(driver.env.MuberXDB.stats.driver.portals, 2, "a plain accepted booking still counts as a portal")
    T.eq(driver.env.MuberXDB.stats.driver.muberxXEats, 1, "a plain booking does not count as a Muber Eats")
    T.clean(world)
end)

T.test("a rider's rating lands after an accepted ride and counts once", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)

    local driverServices = driver.env.MuberX.Services
    local customerServices = rider.env.MuberX.Services
    T.ok(driverServices.SetOnline(true))
    T.settle(world)

    T.ok(customerServices.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.ok(driverServices.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Accepted")

    -- The rating rides as a whisper-only S packet; the driver folds it into
    -- the stats (global count and points only, no per-city row).
    T.ok(customerServices.SendReview(4), "the rating sends after acceptance")
    T.settle(world)
    T.eq(driver.env.MuberXDB.stats.driver.reviewsReceived, 1, "the driver's review count bumps")
    T.eq(driver.env.MuberXDB.stats.driver.reviewPoints, 4, "the rating points bump")

    -- The rider's own rating marks reviewed, and the driver's record
    -- carries the inbound rating separately: the rider cannot send
    -- twice, and a duplicate packet cannot double-count on the driver.
    T.eq(rider.env.MuberXDB.outgoing[1].reviewed, true)
    T.eq(rider.env.MuberXDB.outgoing[1].rating, 4)
    T.eq(driver.env.MuberXDB.incoming[1].ratedByRider, true)
    T.eq(driver.env.MuberXDB.incoming[1].receivedRating, 4)

    T.eq(customerServices.SendReview(5), false, "a second rating for the same ride is refused")
    T.settle(world)
    T.eq(driver.env.MuberXDB.stats.driver.reviewsReceived, 1, "one ride counts one review")
    T.eq(driver.env.MuberXDB.stats.driver.reviewPoints, 4)
    T.clean(world)
end)

T.test("an invalid or premature rating is refused", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)

    T.ok(driver.env.MuberX.Services.SetOnline(true))
    T.settle(world)
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"))
    T.settle(world)

    -- Still pending: there is no accepted ride to rate yet.
    T.eq(rider.env.MuberX.Services.SendReview(4), false)

    -- Accepted, but an out-of-range or malformed rating never rides.
    T.ok(driver.env.MuberX.Services.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(rider.env.MuberX.Services.SendReview(0), false)
    T.eq(rider.env.MuberX.Services.SendReview(6), false)
    T.eq(rider.env.MuberX.Services.SendReview(2.5), false)
    T.eq(rider.env.MuberX.Services.SendReview("abc"), false)
    T.eq(rider.env.MuberXDB.outgoing[1].reviewed, nil, "a refused rating leaves the ride unreviewed")
    T.eq(driver.env.MuberXDB.stats.driver.reviewsReceived, 0)
    T.clean(world)
end)

T.test("a rating from a rider with no matching ride is counted but not attributed", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    world:addClient("B")
    local stranger = world:addClient("C")
    T.settle(world)

    T.ok(driver.env.MuberX.Services.SetOnline(true))
    T.settle(world)

    -- C hand-crafts an S packet as if a rider with no recorded ride rated the
    -- driver. The packet is same-faction traffic: Inbox counts it, but the
    -- driver has no accepted ride from C to attribute it to (DECISIONS.md).
    local Util = stranger.env.MuberX.Util
    local Protocol = stranger.env.MuberX.Protocol
    local wire = Protocol.Pack({ "S", "1", "3", Util.FactionCode() })
    stranger.env.C_ChatInfo_SendAddonMessage("MUBERX", wire, "WHISPER", "Test A")
    world:flushPendingDeliveries()

    T.eq(driver.env.MuberXDB.stats.driver.reviewsReceived, 0, "an unmatched rating is not attributed")
    T.eq(driver.env.MuberXDB.stats.driver.reviewPoints, 0)
    -- The same-faction S packet is delivered to the driver's inbox and simply
    -- not attributed. That the faction check reads field 4 (the faction code)
    -- rather than field 3 (the rating) is proven by the rating-lands test above
    -- (a field-3 check would reject the rating there) and by the cross-faction
    -- test below. Gossip (K) traffic can arrive after the S, so this must not
    -- assert on incomingStats ordering.
    local delivered = false
    for _, received in ipairs(driver.received) do
        if received[3] == "WHISPER" and received[2]:match("^S~") then delivered = true; break end
    end
    T.ok(delivered, "the same-faction S packet was delivered to the driver")
    T.clean(world)
end)

T.test("a cross-faction rating packet never reaches the driver", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local horde = world:addClient("H", { faction = "Horde" })
    T.settle(world)

    T.ok(driver.env.MuberX.Services.SetOnline(true))
    T.settle(world)

    local Util = horde.env.MuberX.Util
    local Protocol = horde.env.MuberX.Protocol
    local wire = Protocol.Pack({ "S", "1", "5", Util.FactionCode() })
    horde.env.C_ChatInfo_SendAddonMessage("MUBERX", wire, "WHISPER", "Test A")
    world:flushPendingDeliveries()

    T.eq(driver.env.MuberXDB.stats.driver.reviewsReceived, 0)
    T.eq(driver.env.MuberX.State.incomingStats.bySender.testh, nil,
        "the cross-faction packet was rejected before it was counted")
    T.clean(world)
end)

T.test("the beacon carries the driver's average rating as field 11", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)

    T.ok(driver.env.MuberX.Services.SetOnline(true))
    T.settle(world)
    local Beacons = driver.env.MuberX.Mesh.Beacons
    local beacon = Beacons.BuildBeacon()
    T.eq(#beacon, 7, "no rating rides before the first review")

    -- Fold a rating locally, the way HandleReview does: two reviews,
    -- seven points, an average of 3.5.
    driver.env.MuberXDB.stats.driver.reviewsReceived = 2
    driver.env.MuberXDB.stats.driver.reviewPoints = 7
    T.ok(driver.env.MuberX.Services.BroadcastListing(true))
    T.settle(world)
    beacon = Beacons.BuildBeacon()
    T.eq(#beacon, 12, "the rating rides alone with placeholder tail slots")
    T.eq(beacon[8], "", "the food slot rides empty with only a rating")
    T.eq(beacon[9], "", "the water slot rides empty with only a rating")
    T.eq(beacon[10], "", "the note slot rides empty with only a rating")
    T.eq(beacon[11], "3.5", "the average rides as one decimal")
    T.eq(beacon[12], "2", "the review count rides as field 12")

    local listing = rider.env.MuberX.State.listings.testa
    T.ok(listing, "the rider has the listing")
    T.eq(listing.rating, 3.5, "the rating lands on the listing as a number")

    -- The packed beacon stays inside the cap with the full tail.
    local packed = driver.env.MuberX.Protocol.Pack(beacon)
    T.ok(packed and #packed <= 250, "the rating tail packs within the cap")
    T.clean(world)
end)
