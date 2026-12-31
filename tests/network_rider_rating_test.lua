-- Rating riders: the driver-to-rider T packet, the rider's
-- average and count riding on R, and the rider stats counters.
-- Everything runs through the module boundary.
local T, H = ...

local function bookAcceptedRide(world, driver, rider)
    driver.env.MuberX.Services.SetOnline(true)
    T.settle(world)
    rider.env.MuberX.Services.RequestPortal("Test A", "SW")
    T.settle(world)
    driver.env.MuberX.Services.ReplyToRequest(1, true)
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].status, "Accepted")
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Accepted")
end

T.test("a driver rates an accepted rider and the rider folds the rating into rider stats", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    bookAcceptedRide(world, driver, rider)

    T.ok(driver.env.MuberX.Services.SendRiderReview(driver.env.MuberXDB.incoming[1], 5))
    T.settle(world)

    T.eq(driver.env.MuberXDB.incoming[1].reviewed, true, "the driver's record is marked reviewed")
    T.eq(driver.env.MuberXDB.incoming[1].rating, nil, "the request-time average is not clobbered by the rating given")
    T.eq(driver.env.MuberXDB.incoming[1].givenRating, 5, "the rating just given is stored separately")
    T.eq(rider.env.MuberXDB.outgoing[1].ratedByDriver, true, "the rider's record carries the driver's rating separately")
    T.eq(rider.env.MuberXDB.stats.rider.reviewsReceived, 1, "the rider counted the review")
    T.eq(rider.env.MuberXDB.stats.rider.reviewPoints, 5, "the rider banked the points")
    T.clean(world)
end)

T.test("rider rating is row-bound: rating the older record leaves the newer one untouched", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    world:addClient("B")
    world:addClient("C")
    T.settle(world)
    driver.env.MuberXDB.incoming = {
        { rider = "Test B", portalCode = "SW", price = 1, status = "Accepted", created = 0 },
        { rider = "Test C", portalCode = "IF", price = 2, status = "Accepted", created = 0 },
    }

    T.ok(driver.env.MuberX.Services.SendRiderReview(driver.env.MuberXDB.incoming[2], 4))
    T.settle(world)

    T.eq(driver.env.MuberXDB.incoming[2].reviewed, true, "the clicked record is reviewed")
    T.eq(driver.env.MuberXDB.incoming[1].reviewed, nil, "the newer record is untouched")
    T.clean(world)
end)

T.test("a duplicate T packet does not double-count", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    bookAcceptedRide(world, driver, rider)
    driver.env.MuberX.Services.SendRiderReview(driver.env.MuberXDB.incoming[1], 5)
    T.settle(world)
    T.eq(rider.env.MuberXDB.stats.rider.reviewsReceived, 1)

    local Util = driver.env.MuberX.Util
    local Protocol = driver.env.MuberX.Protocol
    local version = driver.env.MuberX.Constants.ProtocolVersion
    local wire = Protocol.Pack({ "T", version, "5", Util.FactionCode() })
    driver.env.C_ChatInfo_SendAddonMessage("MUBERX", wire, "WHISPER", "Test B")
    world:flushPendingDeliveries()

    T.eq(rider.env.MuberXDB.stats.rider.reviewsReceived, 1, "no double count")
    T.eq(rider.env.MuberXDB.stats.rider.reviewPoints, 5)
    T.clean(world)
end)

T.test("a T packet for a still-pending outgoing request is dropped", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    driver.env.MuberX.Services.SetOnline(true)
    T.settle(world)
    rider.env.MuberX.Services.RequestPortal("Test A", "SW")
    T.settle(world)
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Pending")

    local Util = driver.env.MuberX.Util
    local Protocol = driver.env.MuberX.Protocol
    local version = driver.env.MuberX.Constants.ProtocolVersion
    local wire = Protocol.Pack({ "T", version, "5", Util.FactionCode() })
    driver.env.C_ChatInfo_SendAddonMessage("MUBERX", wire, "WHISPER", "Test B")
    world:flushPendingDeliveries()

    T.eq(rider.env.MuberXDB.stats.rider.reviewsReceived, 0, "a pending ride takes no rating")
    T.eq(rider.env.MuberXDB.outgoing[1].reviewed, nil)
    T.clean(world)
end)

T.test("a T packet on the channel is dropped", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    bookAcceptedRide(world, driver, rider)

    local Util = driver.env.MuberX.Util
    local Protocol = driver.env.MuberX.Protocol
    local version = driver.env.MuberX.Constants.ProtocolVersion
    local wire = Protocol.Pack({ "T", version, "5", Util.FactionCode() })
    driver.env.C_ChatInfo_SendAddonMessage("MUBERX", wire, "CHANNEL", "MuberXMesh")
    world:flushPendingDeliveries()

    local delivered = false
    for _, received in ipairs(rider.received) do
        if received[3] == "CHANNEL" and received[2]:match("^T~") then delivered = true; break end
    end
    T.ok(delivered, "the channel packet reached the rider's inbox")
    T.eq(rider.env.MuberXDB.stats.rider.reviewsReceived, 0, "channel ratings are not dispatched")
    T.clean(world)
end)

T.test("a cross-faction T packet never reaches the rider", function()
    local world = T.newWorld()
    local rider = world:addClient("B")
    local horde = world:addClient("H", { faction = "Horde" })
    T.settle(world)
    rider.env.MuberXDB.outgoing = {
        { driver = "Test H", whisperAddress = "Test H", portalCode = "ORG", price = 1,
          status = "Accepted", created = 0 },
    }

    local Util = horde.env.MuberX.Util
    local Protocol = horde.env.MuberX.Protocol
    local version = horde.env.MuberX.Constants.ProtocolVersion
    local wire = Protocol.Pack({ "T", version, "5", Util.FactionCode() })
    horde.env.C_ChatInfo_SendAddonMessage("MUBERX", wire, "WHISPER", "Test B")
    world:flushPendingDeliveries()

    T.eq(rider.env.MuberXDB.stats.rider.reviewsReceived, 0, "cross-faction ratings are not attributed")
    T.clean(world)
end)

T.test("a rated rider's request carries fields 9 and 10, placeholders without eats", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    driver.env.MuberX.Services.SetOnline(true)
    T.settle(world)
    rider.env.MuberXDB.stats.rider.reviewsReceived = 2
    rider.env.MuberXDB.stats.rider.reviewPoints = 9

    rider.env.MuberX.Services.RequestPortal("Test A", "SW")
    T.settle(world)

    local wire
    for _, sent in ipairs(rider.sent) do
        if sent[1] == "MUBERX" and sent[2]:match("^R~") then wire = sent[2]; break end
    end
    T.ok(wire, "the request went out")
    local fields = {}
    for field in (wire .. "~"):gmatch("(.-)~") do fields[#fields + 1] = field end
    T.eq(fields[6], "", "field 6 rides as an empty placeholder without eats")
    T.eq(fields[7], "", "field 7 rides as an empty placeholder")
    T.eq(fields[8], "", "field 8 rides as an empty placeholder")
    T.eq(fields[9], "4.5", "field 9 is the rider average")
    T.eq(fields[10], "2", "field 10 is the rider review count")

    T.eq(driver.env.MuberXDB.incoming[1].rating, "4.5", "the driver stores the average")
    T.eq(driver.env.MuberXDB.incoming[1].ratingCount, 2, "the driver stores the count")
    T.clean(world)
end)

T.test("an unrated rider's request carries no rating fields", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    driver.env.MuberX.Services.SetOnline(true)
    T.settle(world)

    rider.env.MuberX.Services.RequestPortal("Test A", "SW")
    T.settle(world)

    local wire
    for _, sent in ipairs(rider.sent) do
        if sent[1] == "MUBERX" and sent[2]:match("^R~") then wire = sent[2]; break end
    end
    local fields = {}
    for field in (wire .. "~"):gmatch("(.-)~") do fields[#fields + 1] = field end
    T.eq(fields[9], nil, "no field 9 without reviews")
    T.eq(driver.env.MuberXDB.incoming[1].rating, nil, "no rating stored")
    T.eq(driver.env.MuberXDB.incoming[1].ratingCount, nil, "no count stored")
    T.clean(world)
end)

T.test("a malformed rating on R is not stored", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    driver.env.MuberX.Services.SetOnline(true)
    T.settle(world)

    local Util = rider.env.MuberX.Util
    local Protocol = rider.env.MuberX.Protocol
    local version = rider.env.MuberX.Constants.ProtocolVersion
    local wire = Protocol.Pack({ "R", version, "SW", "1", Util.FactionCode(), "", "", "", "999", "2" })
    rider.env.C_ChatInfo_SendAddonMessage("MUBERX", wire, "WHISPER", "Test A")
    world:flushPendingDeliveries()

    T.eq(#driver.env.MuberXDB.incoming, 1, "the request still lands")
    T.eq(driver.env.MuberXDB.incoming[1].rating, nil, "an out-of-range average is not stored")
    T.eq(driver.env.MuberXDB.incoming[1].ratingCount, nil, "its count is not stored either")
    T.clean(world)
end)

T.test("a driver rating the rider does not block the rider rating the driver", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    bookAcceptedRide(world, driver, rider)

    T.ok(driver.env.MuberX.Services.SendRiderReview(driver.env.MuberXDB.incoming[1], 5))
    T.settle(world)
    T.eq(rider.env.MuberXDB.outgoing[1].ratedByDriver, true, "the rider record carries the driver's rating separately")
    T.eq(rider.env.MuberXDB.outgoing[1].reviewed, nil, "the rider has not rated the driver yet")

    T.ok(rider.env.MuberX.Services.SendReview(4), "the rider can still rate the driver")
    T.settle(world)
    T.eq(driver.env.MuberXDB.stats.driver.reviewsReceived, 1, "the driver's review count bumps")
    T.eq(driver.env.MuberXDB.stats.driver.reviewPoints, 4, "the rating points bump")
    T.eq(rider.env.MuberXDB.outgoing[1].reviewed, true, "the rider's own rating marks reviewed")
    T.eq(driver.env.MuberXDB.incoming[1].ratedByRider, true, "the driver record carries the rider's rating separately")
    T.clean(world)
end)

T.test("a rider rating the driver does not block the driver rating the rider", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    bookAcceptedRide(world, driver, rider)

    T.ok(rider.env.MuberX.Services.SendReview(4), "the rider rates the driver")
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].ratedByRider, true, "the driver record carries the rider's rating separately")
    T.eq(driver.env.MuberXDB.incoming[1].reviewed, nil, "the driver has not rated the rider yet")

    T.ok(driver.env.MuberX.Services.SendRiderReview(driver.env.MuberXDB.incoming[1], 5),
        "the driver can still rate the rider")
    T.settle(world)
    T.eq(rider.env.MuberXDB.stats.rider.reviewsReceived, 1, "the rider counted the review")
    T.eq(rider.env.MuberXDB.stats.rider.reviewPoints, 5, "the rider banked the points")
    T.eq(driver.env.MuberXDB.incoming[1].reviewed, true, "the driver's own rating marks reviewed")
    T.clean(world)
end)
