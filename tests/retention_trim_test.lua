-- Record retention: status-aware trimming, the incoming open
-- queue safety valve, cap notices, and terminal TTL deletion.
-- Trims run on insert, so tests trigger them through a real
-- request and read eviction prints from chatTexts.

local T, H = ...

local function onlinePair(world)
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    driver.env.Muber.Services.SetOnline(true)
    T.settle(world)
    return driver, rider
end

-- Head-insert like the real insert paths, so the first record
-- injected ends up deepest in the list: the oldest.
local function injectIncoming(db, rider, status, extra)
    local request = { rider = rider, portalCode = "SW", price = 1, status = status, created = 0 }
    if extra then for key, value in pairs(extra) do request[key] = value end end
    table.insert(db.incoming, 1, request)
    return request
end

local function injectOutgoing(db, driver, status, extra)
    local request = { driver = driver, whisperAddress = driver, portalCode = "SW", price = 1, status = status, created = 0 }
    if extra then for key, value in pairs(extra) do request[key] = value end end
    table.insert(db.outgoing, 1, request)
    return request
end

local function requestFromRider(world, rider, portalCode)
    rider.env.Muber.Services.RequestPortal("Test A", portalCode or "SW")
    T.settle(world)
end

local function chatHas(client, needle)
    for _, text in ipairs(client.chatTexts or {}) do
        if text:find(needle, 1, true) then return true end
    end
    return false
end

local function countStatus(list, status)
    local count = 0
    for _, request in ipairs(list) do if request.status == status then count = count + 1 end end
    return count
end

T.test("incoming trim caps terminal history at 50 and spares live rides", function()
    local world = T.newWorld()
    local driver, rider = onlinePair(world)
    local oldest = injectIncoming(driver.env.MuberDB, "Oldest Declined", "Declined")
    for index = 1, 50 do injectIncoming(driver.env.MuberDB, "Declined " .. index, "Declined") end
    injectIncoming(driver.env.MuberDB, "Live Rider", "Accepted")
    requestFromRider(world, rider)

    T.eq(countStatus(driver.env.MuberDB.incoming, "Declined"), 50, "terminal history caps at 50")
    local gone = true
    for _, request in ipairs(driver.env.MuberDB.incoming) do
        if request == oldest then gone = false end
    end
    T.ok(gone, "the oldest terminal record is evicted")
    T.eq(countStatus(driver.env.MuberDB.incoming, "Accepted"), 1, "the live ride is exempt")
    T.clean(world)
end)

T.test("unrated completed incoming records do not count toward the history cap", function()
    local world = T.newWorld()
    local driver, rider = onlinePair(world)
    for index = 1, 51 do injectIncoming(driver.env.MuberDB, "Finished " .. index, "Completed") end
    requestFromRider(world, rider)

    T.eq(countStatus(driver.env.MuberDB.incoming, "Completed"), 51,
        "unrated completed rides survive the history cap while their rating is open")
    T.clean(world)
end)

T.test("the incoming safety valve evicts the oldest open record with a named notice", function()
    local world = T.newWorld()
    local driver, rider = onlinePair(world)
    injectIncoming(driver.env.MuberDB, "Oldest Rider", "New")
    for index = 1, 99 do injectIncoming(driver.env.MuberDB, "Rider " .. index, "New") end
    requestFromRider(world, rider)

    local openCount = 0
    for _, request in ipairs(driver.env.MuberDB.incoming) do
        if request.status == "New" then openCount = openCount + 1 end
    end
    T.eq(openCount, 100, "the open queue caps at 100")
    T.ok(chatHas(driver, "Oldest Rider"), "the eviction notice names the oldest rider")
    T.ok(chatHas(driver, "100 most recent open requests"), "the notice states the cap")
    T.clean(world)
end)

T.test("incoming open threshold notice fires once and re-arms below the threshold", function()
    local world = T.newWorld()
    local driver, rider = onlinePair(world)
    for index = 1, 89 do injectIncoming(driver.env.MuberDB, "Rider " .. index, "New") end
    requestFromRider(world, rider, "SW")
    T.ok(chatHas(driver, "90 of 100"), "the threshold notice fires at 90 open requests")
    local notices = 0
    for _, text in ipairs(driver.chatTexts) do
        if text:find("90 of 100", 1, true) then notices = notices + 1 end
    end
    requestFromRider(world, rider, "IF")
    local noticesAfter = 0
    for _, text in ipairs(driver.chatTexts) do
        if text:find("90 of 100", 1, true) then noticesAfter = noticesAfter + 1 end
    end
    T.eq(noticesAfter, notices, "the latch keeps the notice one-time while above the threshold")

    world:advance(16) -- past the per-sender request throttle
    driver.env.MuberDB.incoming = {}
    rider.env.MuberDB.outgoing = {} -- clear the phase-one Pendings so the duplicate guard allows re-sends
    requestFromRider(world, rider, "IF")
    for index = 1, 89 do injectIncoming(driver.env.MuberDB, "Rider " .. index, "New") end
    requestFromRider(world, rider, "SW")
    local noticesRearmed = 0
    for _, text in ipairs(driver.chatTexts) do
        if text:find("90 of 100", 1, true) then noticesRearmed = noticesRearmed + 1 end
    end
    T.eq(noticesRearmed, notices + 1, "the notice re-arms after the count falls below the threshold")
    T.clean(world)
end)

T.test("outgoing threshold notice fires at 45 still-open requests", function()
    local world = T.newWorld()
    local driver, rider = onlinePair(world)
    for index = 1, 44 do injectOutgoing(rider.env.MuberDB, "Test A", "Pending") end
    requestFromRider(world, rider, "IF") -- distinct portal, so the duplicate guard allows the insert

    T.ok(chatHas(rider, "45 of 50"), "the outgoing threshold notice fires at 45 open requests")
    T.clean(world)
end)

T.test("outgoing trim evicts dead records before live ones", function()
    local world = T.newWorld()
    local driver, rider = onlinePair(world)
    local live = injectOutgoing(rider.env.MuberDB, "Test A", "Accepted")
    for index = 1, 49 do injectOutgoing(rider.env.MuberDB, "Test A", "Declined") end
    requestFromRider(world, rider)

    T.eq(countStatus(rider.env.MuberDB.outgoing, "Declined"), 48,
        "one dead record makes room instead of the live ride")
    local present = false
    for _, request in ipairs(rider.env.MuberDB.outgoing) do
        if request == live then present = true end
    end
    T.ok(present, "the live accepted ride survives")
    T.clean(world)
end)

T.test("outgoing trim evicts an unrated completed ride before a live one and says why", function()
    local world = T.newWorld()
    local driver, rider = onlinePair(world)
    local live = injectOutgoing(rider.env.MuberDB, "Test A", "Accepted")
    for index = 1, 49 do injectOutgoing(rider.env.MuberDB, "Test A", "Completed") end
    requestFromRider(world, rider)

    T.eq(countStatus(rider.env.MuberDB.outgoing, "Completed"), 48, "the oldest unrated completed ride goes")
    T.ok(chatHas(rider, "this ride will stay unrated."), "the eviction notice names the lost rating")
    local present = false
    for _, request in ipairs(rider.env.MuberDB.outgoing) do
        if request == live then present = true end
    end
    T.ok(present, "the live ride survives")
    T.clean(world)
end)

T.test("outgoing trim evicts a still-waiting request last, with a named notice", function()
    local world = T.newWorld()
    local driver, rider = onlinePair(world)
    injectOutgoing(rider.env.MuberDB, "Test A", "Pending")
    for index = 1, 49 do injectOutgoing(rider.env.MuberDB, "Test A", "Pending") end
    requestFromRider(world, rider, "IF") -- distinct portal, so the duplicate guard allows the insert

    T.eq(#rider.env.MuberDB.outgoing, 50, "the outgoing history caps at 50")
    T.ok(chatHas(rider, "The oldest open request"), "the eviction notice names the lost request")
    T.clean(world)
end)

T.test("terminal TTL deletes settled records but never Completed ones", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local now = client.env.Muber.Util.Now()
    injectIncoming(client.env.MuberDB, "Settled Rider", "Declined", { created = 0, updated = now - 301 })
    injectIncoming(client.env.MuberDB, "Fresh Rider", "Cancelled", { created = 0, updated = now - 10 })
    injectIncoming(client.env.MuberDB, "Finished Rider", "Completed", { created = 0, updated = now - 9999 })
    injectOutgoing(client.env.MuberDB, "Test A", "Expired", { created = 0, updated = now - 301 })

    client.env.Muber.Services.ExpireStaleRequests()

    T.eq(#client.env.MuberDB.incoming, 2, "the stale Declined record is deleted, fresh and Completed survive")
    T.eq(client.env.MuberDB.incoming[1].status, "Completed", "the completed record is never TTL-deleted")
    T.eq(#client.env.MuberDB.outgoing, 0, "the stale outgoing Expired record is deleted")
    T.clean(world)
end)

T.test("a flipped Expired record is deleted by the next TTL pass", function()
    local world = T.newWorld()
    local driver, rider = onlinePair(world)
    requestFromRider(world, rider)
    world:advance(301)
    driver.env.Muber.Services.ExpireStaleRequests()
    T.eq(driver.env.MuberDB.incoming[1].status, "Expired", "the stale request flips to Expired first")
    world:advance(301)
    driver.env.Muber.Services.ExpireStaleRequests()
    T.eq(#driver.env.MuberDB.incoming, 0, "a further TTL pass deletes the Expired record")
    T.clean(world)
end)

T.test("/muber debug reports request list sizes and session evictions", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    injectIncoming(client.env.MuberDB, "Rider One", "New")
    injectOutgoing(client.env.MuberDB, "Test A", "Pending")
    client.env.SlashCmdList.MUBER("debug")

    T.ok(chatHas(client, "Request lists: incoming 1"), "the debug report shows the incoming size")
    T.ok(chatHas(client, "outgoing 1"), "the debug report shows the outgoing size")
    T.ok(chatHas(client, "Request evictions this session"), "the debug report shows session evictions")
    T.clean(world)
end)
