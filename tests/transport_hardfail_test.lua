-- W-04: hard-fail window, TargetOffline exemption, priority-aware
-- cantSend drop, and probeAt set on send attempt only.

local T = ...

local function sendWhisper(client, kind)
    return client.env.MuberX.Transport.SendWhisper("Test B", { kind, "1", "SW" }, "test:" .. kind .. ":" .. tostring(math.random()))
end

T.test("W-04: three unhandled failures inside 60 seconds trip listen-only", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    T.eq(client.env.MuberX.Transport.hardFails, 0, "healthy login traffic leaves no failures")
    client.env.SetSendResultForTests(9)
    sendWhisper(client, "H")
    sendWhisper(client, "H")
    T.ok(not client.env.MuberX.Transport.cantSend, "two failures do not trip")
    sendWhisper(client, "H")
    T.ok(client.env.MuberX.Transport.cantSend, "three failures trip listen-only")
    T.eq(client.env.MuberX.Transport.hardFails, 3, "window count is three")
    T.clean(world)
end)

T.test("W-04: result 12 (TargetOffline) never counts as a hard failure", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { sendResult = 12 })
    T.settle(world)
    for _ = 1, 5 do sendWhisper(client, "R") end
    T.ok(not client.env.MuberX.Transport.cantSend, "TargetOffline is a route result, not an account failure")
    T.eq(client.env.MuberX.Transport.hardFails, 0, "no hard failures recorded")
    T.clean(world)
end)

T.test("W-04: on cantSend the flush drops only priority 3 background traffic", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local transport = client.env.MuberX.Transport
    -- Trip listen-only, then simulate the probe coming due.
    client.env.SetSendResultForTests(9)
    sendWhisper(client, "H")
    sendWhisper(client, "H")
    sendWhisper(client, "H")
    T.ok(transport.cantSend, "listen-only tripped")
    transport.probeAt = 0
    -- Hold the outbox with chat messaging locked, queueing a booking
    -- (priority 1), a presence packet (priority 2) and background
    -- channel traffic (priority 3) behind it.
    client.env.SetChatMessagingLockedForTests(true)
    T.ok(transport.SendWhisper("Test B", { "R", "1", "SW" }, "test:booking"), "booking queued")
    T.ok(transport.SendWhisper("Test B", { "H", "1" }, "test:hello"), "hello queued")
    T.ok(transport.SendChannel({ "Q", "1" }, "test:query"), "background queued")
    client.env.SetChatMessagingLockedForTests(false)
    local before = #client.sent
    world:advance(2) -- refill tokens; the flush scheduled while locked fires here
    T.eq(transport.QueueLength(), 1, "one priority 2 item survives the cantSend flush")
    -- The survivor transmits on a healthy send.
    client.env.SetSendResultForTests(0)
    transport.FlushQueue()
    T.ok(#client.sent > before, "the surviving hello transmits")
    T.clean(world)
end)
