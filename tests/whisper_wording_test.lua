-- Plain-chat whisper wording: request and accept agreement notes,
-- decline and cancel sends, and payment matching on the agreed
-- total. Exact-match assertions through the module boundary.

local T, H = ...

local function setup(world, portalPrice, eatsFlag, foodText, waterText)
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    local driverServices = driver.env.MuberX.Services
    local riderServices = rider.env.MuberX.Services
    T.ok(driverServices.SetOnline(true))
    if portalPrice ~= nil then T.ok(driverServices.SetPrice("SW", portalPrice)) end
    if eatsFlag and eatsFlag:find("F", 1, true) then
        T.ok(driverServices.SetMuberXEats("food", true))
        if foodText ~= nil then T.ok(driverServices.SetMuberXEatsPrice("food", foodText)) end
    end
    if eatsFlag and eatsFlag:find("W", 1, true) then
        T.ok(driverServices.SetMuberXEats("water", true))
        if waterText ~= nil then T.ok(driverServices.SetMuberXEatsPrice("water", waterText)) end
    end
    T.settle(world)
    return driver, rider, driverServices, riderServices
end

local function bookAndAccept(world, portalPrice, eatsFlag, foodText, waterText)
    local driver, rider, driverServices, riderServices =
        setup(world, portalPrice, eatsFlag, foodText, waterText)
    T.ok(riderServices.RequestPortal("Test A", "SW", eatsFlag))
    T.settle(world)
    T.ok(driverServices.ReplyToRequest(1, true))
    T.settle(world)
    return driver, rider
end

local function checkPair(driver, rider, expectedRequest, expectedAccept)
    T.eq(#rider.plainChats, 1, "one request note")
    T.eq(rider.plainChats[1].chatType, "WHISPER")
    T.eq(rider.plainChats[1].target, "Test A")
    T.eq(rider.plainChats[1].text, expectedRequest, "request wording")
    T.eq(#driver.plainChats, 1, "one accept reply")
    T.eq(driver.plainChats[1].chatType, "WHISPER")
    T.eq(driver.plainChats[1].target, "Test B")
    T.eq(driver.plainChats[1].text, expectedAccept, "accept wording")
end

local function wordingCase(name, portalPrice, eatsFlag, foodText, waterText, expectedRequest, expectedAccept)
    T.test(name, function()
        local world = T.newWorld()
        local driver, rider = bookAndAccept(world, portalPrice, eatsFlag, foodText, waterText)
        checkPair(driver, rider, expectedRequest, expectedAccept)
        T.clean(world)
    end)
end

wordingCase("paid portal, no eats",
    1, nil, nil, nil,
    "Hey, a MuberX ride to Stormwind, please? 1g.",
    "Hey, your MuberX ride to Stormwind is confirmed, 1g. Join my party, and I will get you there.")

wordingCase("paid portal, food and water paid",
    1, "FW", "2", "1",
    "Hey, a MuberX ride to Stormwind, plus food and water, please? 4g.",
    "Hey, your MuberX ride to Stormwind is confirmed, plus food and water, 4g. Join my party, and I will get you there.")

wordingCase("free portal, no eats",
    0, nil, nil, nil,
    "Hey, a free MuberX ride to Stormwind, please?",
    "Hey, your free MuberX ride to Stormwind is confirmed. Join my party, and I will get you there.")

wordingCase("paid portal, eats free",
    1, "FW", "0", "0",
    "Hey, a MuberX ride to Stormwind, plus free food and water. 1g for the portal.",
    "Hey, your MuberX ride to Stormwind is confirmed, plus free food and water, 1g. Join my party, and I will get you there.")

wordingCase("everything free",
    0, "FW", "0", "0",
    "Hey, a MuberX ride to Stormwind, plus food and water. All free, thank you <3",
    "Hey, your MuberX ride to Stormwind is confirmed, plus food and water, all free. Join my party, and I will get you there.")

wordingCase("food only, paid",
    1, "F", "2", nil,
    "Hey, a MuberX ride to Stormwind, plus food, please? 3g.",
    "Hey, your MuberX ride to Stormwind is confirmed, plus food, 3g. Join my party, and I will get you there.")

wordingCase("water only, paid",
    1, "W", nil, "1",
    "Hey, a MuberX ride to Stormwind, plus water, please? 2g.",
    "Hey, your MuberX ride to Stormwind is confirmed, plus water, 2g. Join my party, and I will get you there.")

wordingCase("food only, free, portal paid",
    1, "F", "0", nil,
    "Hey, a MuberX ride to Stormwind, plus free food. 1g for the portal.",
    "Hey, your MuberX ride to Stormwind is confirmed, plus free food, 1g. Join my party, and I will get you there.")

wordingCase("food only, free, portal free",
    0, "F", "0", nil,
    "Hey, a MuberX ride to Stormwind, plus food. All free, thank you <3",
    "Hey, your MuberX ride to Stormwind is confirmed, plus food, all free. Join my party, and I will get you there.")

wordingCase("free portal, food and water paid",
    0, "FW", "2", "1",
    "Hey, a MuberX ride to Stormwind, free portal, plus food and water, please? 3g.",
    "Hey, your MuberX ride to Stormwind is confirmed, free portal, plus food and water, 3g. Join my party, and I will get you there.")

wordingCase("paid portal, food free, water paid",
    1, "FW", "0", "1",
    "Hey, a MuberX ride to Stormwind, plus water, and free food. 2g.",
    "Hey, your MuberX ride to Stormwind is confirmed, plus water, and free food, 2g. Join my party, and I will get you there.")

wordingCase("paid portal, food paid, water free",
    1, "FW", "2", "0",
    "Hey, a MuberX ride to Stormwind, plus food, and free water. 3g.",
    "Hey, your MuberX ride to Stormwind is confirmed, plus food, and free water, 3g. Join my party, and I will get you there.")

wordingCase("free portal, food free, water paid",
    0, "FW", "0", "1",
    "Hey, a MuberX ride to Stormwind, free portal, plus water, and free food. 1g.",
    "Hey, your MuberX ride to Stormwind is confirmed, free portal, plus water, and free food, 1g. Join my party, and I will get you there.")

wordingCase("fractional portal price",
    0.5, nil, nil, nil,
    "Hey, a MuberX ride to Stormwind, please? 0.50g.",
    "Hey, your MuberX ride to Stormwind is confirmed, 0.50g. Join my party, and I will get you there.")

local function setupPending(world)
    local driver, rider, driverServices, riderServices = setup(world, 1, nil, nil, nil)
    T.ok(riderServices.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].status, "New")
    return driver, rider, driverServices
end

local function declineCase(name, code, expected)
    T.test(name, function()
        local world = T.newWorld()
        local driver, rider, driverServices = setupPending(world)
        T.ok(driverServices.ReplyToRequest(1, false, code))
        T.settle(world)
        T.eq(driver.env.MuberXDB.incoming[1].status, "Declined")
        T.eq(#driver.plainChats, 1, "one decline whisper")
        T.eq(driver.plainChats[1].chatType, "WHISPER")
        T.eq(driver.plainChats[1].target, "Test B")
        T.eq(driver.plainChats[1].text, expected, "decline wording")
        T.clean(world)
    end)
end

declineCase("decline Busy", "Busy", "Sorry, I'm busy right now, so Stormwind isn't possible.")
declineCase("decline Wrong zone", "Wrong zone", "Sorry, wrong zone for Stormwind right now.")
declineCase("decline No runes", "No runes", "Sorry, out of Runes of Portals right now.")
declineCase("decline Changed mind", "Changed mind", "Sorry, I changed my mind on Stormwind.")
declineCase("decline Other", "Other", "Sorry, I can't take that one right now.")

T.test("an unknown decline code whispers the Other text", function()
    local world = T.newWorld()
    local driver, _, driverServices = setupPending(world)
    T.ok(driverServices.ReplyToRequest(1, false, "Made up"))
    T.settle(world)
    T.eq(#driver.plainChats, 1)
    T.eq(driver.plainChats[1].text, "Sorry, I can't take that one right now.")
    T.clean(world)
end)

T.test("a hard-failed decline sends no whisper and leaves the request New", function()
    local world = T.newWorld()
    local driver, _, driverServices = setupPending(world)
    driver.env.SetSendResultForTests(9)
    T.ok(driverServices.ReplyToRequest(1, false, "Busy"))
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].status, "New")
    T.eq(#driver.plainChats, 0, "no whisper without delivery")
    driver.env.SetSendResultForTests(0)
    T.clean(world)
end)

T.test("a decline skips the whisper while chat messaging is locked", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    local driverServices = driver.env.MuberX.Services
    T.ok(driverServices.SetOnline(true))
    T.settle(world)
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    driver.env.SetChatMessagingLockedForTests(true)
    T.ok(driverServices.ReplyToRequest(1, false, "Busy"))
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].status, "New", "the packet defers while chat is locked")
    T.eq(#driver.plainChats, 0, "no whisper while chat is locked")
    driver.env.SetChatMessagingLockedForTests(false)
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].status, "Declined", "the decline lands once the lock clears")
    T.eq(#driver.plainChats, 1, "the whisper follows the delivered packet")
    T.clean(world)
end)

T.test("rider cancel whispers the driver", function()
    local world = T.newWorld()
    local driver, rider, _, riderServices = setup(world, 1, nil, nil, nil)
    T.ok(riderServices.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.ok(riderServices.CancelOutgoingRequest("Test A", "SW"))
    T.settle(world)
    T.eq(#rider.plainChats, 2, "request note plus cancel")
    T.eq(rider.plainChats[2].chatType, "WHISPER")
    T.eq(rider.plainChats[2].target, "Test A")
    T.eq(rider.plainChats[2].text, "Sorry, I need to cancel my Stormwind request.")
    T.eq(driver.env.MuberXDB.incoming[1].status, "Cancelled")
    T.clean(world)
end)

T.test("driver cancel whispers the rider", function()
    local world = T.newWorld()
    local driver, _, driverServices, riderServices = setup(world, 1, nil, nil, nil)
    T.ok(riderServices.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.ok(driverServices.ReplyToRequest(1, true))
    T.settle(world)
    T.ok(driverServices.CancelIncomingRide(1))
    T.settle(world)
    T.eq(#driver.plainChats, 2, "accept reply plus cancel")
    T.eq(driver.plainChats[2].chatType, "WHISPER")
    T.eq(driver.plainChats[2].target, "Test B")
    T.eq(driver.plainChats[2].text, "Sorry, I need to cancel the Stormwind portal. Apologies, and thanks for understanding.")
    T.eq(driver.env.MuberXDB.incoming[1].status, "Cancelled")
    T.clean(world)
end)

T.test("a hard-failed cancel sends no whisper", function()
    local world = T.newWorld()
    local _, rider, _, riderServices = setup(world, 1, nil, nil, nil)
    T.ok(riderServices.RequestPortal("Test A", "SW"))
    T.settle(world)
    rider.env.SetSendResultForTests(9)
    T.ok(riderServices.CancelOutgoingRequest("Test A", "SW"))
    T.settle(world)
    T.eq(#rider.plainChats, 1, "only the request note, no cancel whisper")
    T.eq(rider.env.MuberXDB.outgoing[1].status, "Pending")
    rider.env.SetSendResultForTests(0)
    T.clean(world)
end)

local function seedIncoming(client, records)
    client.env.MuberXDB.incoming = records
    client.env.MuberX.Services.WatchMoneyReset()
end

T.test("payment matches the agreed total, not the portal price alone", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS, money = 100000 })
    T.settle(world)
    seedIncoming(driver, {
        { rider = "Rider One", portalCode = "SW", price = 1, status = "Accepted", muberxXEats = "FW", acceptedTotal = 4 },
    })
    driver:addMoney(40000)
    T.settle(world)
    T.ok(driver.env.MuberXDB.incoming[1].paidAt, "the 4g agreed total confirms")
    T.eq(#driver.plainChats, 1)
    T.eq(driver.plainChats[1].target, "Rider One")
    T.eq(driver.plainChats[1].text, "Hey, got your 4g for Stormwind. Thank you <3 Enjoy your MuberX ride and safe travels!")
    T.clean(world)
end)

T.test("paying only the portal price does not confirm an eats booking", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS, money = 100000 })
    T.settle(world)
    seedIncoming(driver, {
        { rider = "Rider One", portalCode = "SW", price = 1, status = "Accepted", muberxXEats = "FW", acceptedTotal = 4 },
    })
    driver:addMoney(10000)
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].paidAt, nil, "1g is outside the band around the 4g total")
    T.eq(#driver.plainChats, 0)
    T.clean(world)
end)

T.test("a free portal with paid eats confirms on the eats total", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS, money = 100000 })
    T.settle(world)
    seedIncoming(driver, {
        { rider = "Rider One", portalCode = "SW", price = 0, status = "Accepted", muberxXEats = "FW", acceptedTotal = 3 },
    })
    driver:addMoney(30000)
    T.settle(world)
    T.ok(driver.env.MuberXDB.incoming[1].paidAt, "the 3g eats total confirms a free portal")
    T.eq(#driver.plainChats, 1)
    T.eq(driver.plainChats[1].text, "Hey, got your 3g for Stormwind. Thank you <3 Enjoy your MuberX ride and safe travels!")
    T.clean(world)
end)

T.test("a partial payment inside the band whispers the actual amount", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS, money = 100000 })
    T.settle(world)
    seedIncoming(driver, {
        { rider = "Rider One", portalCode = "SW", price = 1, status = "Accepted", muberxXEats = "FW", acceptedTotal = 4 },
    })
    driver:addMoney(20000)
    T.settle(world)
    T.ok(driver.env.MuberXDB.incoming[1].paidAt, "2g is 0.5x the 4g total")
    T.eq(#driver.plainChats, 1)
    T.eq(driver.plainChats[1].text, "Hey, got your 2g for Stormwind. Thank you <3 Enjoy your MuberX ride and safe travels!")
    T.clean(world)
end)

T.test("payment falls back to quoted eats prices when no snapshot exists", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS, money = 100000 })
    T.settle(world)
    seedIncoming(driver, {
        { rider = "Rider One", portalCode = "SW", price = 1, status = "Accepted", muberxXEats = "FW", quotedEatsPrices = { food = 2, water = 1 } },
    })
    driver:addMoney(40000)
    T.settle(world)
    T.ok(driver.env.MuberXDB.incoming[1].paidAt, "the quoted total confirms without a snapshot")
    T.clean(world)
end)

T.test("the rider side marks payment on the agreed total", function()
    local world = T.newWorld()
    local rider = world:addClient("B", { money = 100000 })
    T.settle(world)
    rider.env.MuberXDB.outgoing = {
        { driver = "Test A", whisperAddress = "Test A", portalCode = "SW", price = 1, status = "Accepted", muberxXEats = "FW", quotedEatsPrices = { food = 2, water = 1 } },
    }
    rider.env.MuberX.Services.WatchMoneyReset()
    rider:addMoney(-10000)
    T.settle(world)
    T.eq(rider.env.MuberXDB.outgoing[1].paidAt, nil, "the portal price alone does not mark the eats booking")
    rider:addMoney(-40000)
    T.settle(world)
    T.ok(rider.env.MuberXDB.outgoing[1].paidAt, "the agreed total marks the booking")
    T.eq(#rider.plainChats, 0, "the rider side still sends nothing")
    T.clean(world)
end)

T.test("a missing rider quote for a booked kind contributes zero", function()
    local world = T.newWorld()
    local rider = world:addClient("B", { money = 100000 })
    T.settle(world)
    rider.env.MuberXDB.outgoing = {
        { driver = "Test A", whisperAddress = "Test A", portalCode = "SW", price = 1, status = "Accepted", muberxXEats = "FW", quotedEatsPrices = { food = 2 } },
    }
    rider.env.MuberX.Services.WatchMoneyReset()
    rider:addMoney(-30000)
    T.settle(world)
    T.ok(rider.env.MuberXDB.outgoing[1].paidAt, "1g portal plus 2g quoted food, missing water is zero")
    T.clean(world)
end)

T.test("the rune-hold expiry decline whispers on delivery", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    driver.itemCounts[17032] = 5
    T.ok(driver.env.MuberX.Services.SetOnline(true))
    T.settle(world)
    driver.itemCounts[17032] = 0
    world:queueEvent(driver, "BAG_UPDATE")
    T.settle(world)
    T.ok(driver.env.MuberX.Services.RunePaused(), "the driver is paused at zero")
    rider.env.MuberX.State.listings.testa = {
        name = "Test A", zone = "Stormwind City", seen = rider.env.MuberX.Util.Now(),
        prices = { SW = 1 }, whisperAddress = "Test A",
    }
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].status, "New")
    world:advance(91)
    driver.env.MuberX.Services.ExpireStaleRequests()
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].status, "Declined")
    T.eq(#driver.plainChats, 1, "one expiry decline whisper")
    T.eq(driver.plainChats[1].target, "Test B")
    T.eq(driver.plainChats[1].text, "Sorry, out of Runes of Portals right now.")
    T.clean(world)
end)

T.test("a hard-failed expiry decline sends no whisper", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    driver.itemCounts[17032] = 5
    T.ok(driver.env.MuberX.Services.SetOnline(true))
    T.settle(world)
    driver.itemCounts[17032] = 0
    world:queueEvent(driver, "BAG_UPDATE")
    T.settle(world)
    rider.env.MuberX.State.listings.testa = {
        name = "Test A", zone = "Stormwind City", seen = rider.env.MuberX.Util.Now(),
        prices = { SW = 1 }, whisperAddress = "Test A",
    }
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    driver.env.SetSendResultForTests(9)
    world:advance(91)
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].status, "Declined", "the record flip stays on sent, as today")
    T.eq(#driver.plainChats, 0, "no whisper without delivery")
    driver.env.SetSendResultForTests(0)
    T.clean(world)
end)
