-- The instance pause. Inside a dungeon, raid or battleground Muber
-- sends and receives nothing; the client stays joined to MuberNet and the
-- pause is runtime state only. Everything runs through the module boundary.
local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 } -- Portal: SW, IF, DN

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

-- Entering and leaving an instance, modelled the way the client reports it:
-- the instance kind flips, then both zone events fire.
local function enterInstance(world, client, kind)
    client.env.SetInstanceForTests(kind)
    world:queueEvent(client, "ZONE_CHANGED_NEW_AREA")
    world:queueEvent(client, "PLAYER_ENTERING_WORLD")
    T.settle(world)
end

local function leaveInstance(world, client)
    client.env.SetInstanceForTests(nil)
    world:queueEvent(client, "ZONE_CHANGED_NEW_AREA")
    world:queueEvent(client, "PLAYER_ENTERING_WORLD")
    T.settle(world)
end

T.test("pausing inside an instance refuses channel and whisper sends", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local transport = mage.env.Muber.Transport

    enterInstance(world, mage, "pvp")
    T.ok(transport.instancePaused, "the pause flag is set")

    local sentBefore = transport.sent
    local okChannel, reasonChannel = transport.SendChannel({ "H" })
    local okWhisper, reasonWhisper = transport.SendWhisper("Test B", { "G" })
    T.eq(okChannel, false, "the channel send is refused")
    T.eq(reasonChannel, "paused inside an instance", "the channel refusal names the pause")
    T.eq(okWhisper, false, "the whisper send is refused")
    T.eq(reasonWhisper, "paused inside an instance", "the whisper refusal names the pause")
    T.eq(transport.sent, sentBefore, "nothing was transmitted")
    T.eq(transport.QueueLength(), 0, "the outbox stays empty")
    T.clean(world)
end)

T.test("pausing drops the outbox so queued packets cannot leak", function()
    local world = T.newWorld()
    -- Chat-messaging lockdown holds the outbox flush, so packets pile up.
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS, chatMessagingLocked = true })
    T.settle(world)
    local transport = mage.env.Muber.Transport
    T.ok(transport.QueueLength() >= 1, "the join hello is queued while locked")

    transport.SendChannel({ "H" })
    transport.SendWhisper("Test B", { "G" })
    T.ok(transport.QueueLength() >= 2, "packets are queued while locked: " .. transport.QueueLength())

    enterInstance(world, mage, "party")
    T.eq(transport.QueueLength(), 0, "the queue was dropped on pause entry")
    T.clean(world)
end)

T.test("the paused inbox processes no incoming packets", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)

    enterInstance(world, rider, "raid")
    local processed = rider.env.Muber.State.validAddonMessages or 0
    local delivered = #rider.received

    -- The driver goes online; the listing beacon reaches the paused rider's
    -- client but must not be processed into state.
    driver.env.Muber.Services.SetOnline(true)
    T.settle(world)

    T.ok(#rider.received > delivered, "the client still receives the packets")
    T.eq(rider.env.Muber.State.validAddonMessages or 0, processed,
        "the paused inbox processed nothing")
    T.eq(next(rider.env.Muber.State.listings or {}), nil,
        "no listing was recorded while paused")
    T.clean(world)
end)

T.test("the maintenance ticker stays silent while paused", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local peer = world:addClient("B")
    T.settle(world)
    mage.env.Muber.Services.SetOnline(true)
    T.settle(world)
    local transport = mage.env.Muber.Transport

    -- Count only the peer's receipts from the mage: channel messages echo
    -- back to their sender, as the client does, so the raw count also
    -- grows with the peer's own traffic while the pause is active.
    local function heardFromMage()
        local count = 0
        for _, entry in ipairs(peer.received) do
            if entry[4] == mage.playerName then count = count + 1 end
        end
        return count
    end

    enterInstance(world, mage, "pvp")
    local sentBefore = transport.sent
    local heardBefore = heardFromMage()

    -- Past the 60s heartbeat and the first discovery round.
    world:advance(130)

    T.eq(transport.instancePaused, true, "the pause self-heal keeps the flag")
    T.eq(transport.sent, sentBefore, "the paused mage transmitted nothing")
    T.eq(heardFromMage(), heardBefore, "the peer heard nothing from the paused mage")
    T.clean(world)
end)

T.test("leaving the instance resumes traffic and re-lists the driver", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local peer = world:addClient("B")
    T.settle(world)
    mage.env.Muber.Services.SetOnline(true)
    T.settle(world)
    local transport = mage.env.Muber.Transport
    local peerState = peer.env.Muber.State

    enterInstance(world, mage, "party")
    -- The peer's listing of the mage expires while the pause is silent.
    world:advance(200)
    T.eq(peerState.listings and peerState.listings.testa, nil, "the listing expired on the peer")

    local sentBefore = transport.sent
    leaveInstance(world, mage)

    T.eq(transport.instancePaused, false, "the pause cleared")
    T.ok(transport.sent > sentBefore, "the resume announced and re-broadcast")
    T.eq(mage.env.MuberDB.online, true, "the advertising flag was untouched")
    T.ok(peerState.listings and peerState.listings.testa, "the listing is back on the peer")
    T.clean(world)
end)

T.test("a manual disconnect survives the pause resume", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local transport = mage.env.Muber.Transport
    transport.Disconnect()
    T.eq(transport.disconnected, true, "the manual disconnect holds")

    enterInstance(world, mage, "pvp")
    T.ok(transport.instancePaused, "the pause engages while disconnected")
    leaveInstance(world, mage)

    T.eq(transport.instancePaused, false, "the pause cleared")
    T.eq(transport.disconnected, true, "the manual disconnect still holds")
    T.eq(transport.OnNetwork(), false, "no re-join behind the user's back")
    T.clean(world)
end)

T.test("the Find status line shows the paused state with the away dot", function()
    local world = T.newWorld()
    local mage = world:addClient("M", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(mage)

    enterInstance(world, mage, "pvp")
    T.ok(ui.statusText.text:find("Paused - Disabled in Instances", 1, true),
        "the paused status is shown: " .. tostring(ui.statusText.text))
    T.ok(ui.statusText.text:find("ffffff00", 1, true),
        "the paused text uses the waiting yellow: " .. tostring(ui.statusText.text))
    T.eq(ui.statusDot.atlas, "friends-status-away", "the away dot, not the red offline one")
    T.eq(ui.connectButton.text, "Disconnect", "the toggle still mirrors the channel state")

    leaveInstance(world, mage)
    T.ok(ui.statusText.text:find("Connected - ", 1, true),
        "the status returns to connected: " .. tostring(ui.statusText.text))
    T.eq(ui.statusDot.atlas, "friends-status-online", "the online dot returns")
    T.clean(world)
end)

T.test("the pause only engages for known kinds and needs the API", function()
    local world = T.newWorld()
    local mage = world:addClient("A")
    T.settle(world)
    local transport = mage.env.Muber.Transport

    -- An unknown instance kind does not pause: the request covers dungeons,
    -- raids and battlegrounds (party/raid/pvp) only.
    mage.env.SetInstanceForTests("scenario")
    world:queueEvent(mage, "ZONE_CHANGED_NEW_AREA")
    T.settle(world)
    T.eq(transport.instancePaused, false, "unknown kinds do not pause")

    -- Without the IsInInstance API the guard holds: never pause.
    mage.env.SetInstanceForTests(nil)
    mage.env.IsInInstance = nil
    world:queueEvent(mage, "ZONE_CHANGED_NEW_AREA")
    T.settle(world)
    T.eq(transport.instancePaused, false, "no pause without the API")
    T.clean(world)
end)
