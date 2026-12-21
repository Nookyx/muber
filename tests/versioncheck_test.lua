-- MUB-22: outdated-addon version warning. Two peers on MuberNet exchange the
-- new "V" packet kind; an outdated client is warned once per peer+version, a
-- newer client answers with a jittered reply, and the login scan re-warns
-- from the 3-day per-peer memory. Everything runs through the module boundary.
local T = ...

-- The version string the harness loads is NS.Version; derive the comparison
-- versions from it so a release bump never silently invalidates these tests.
local function DeriveVersions(client)
    local newest = client.env.Muber.Version
    local older = newest:match("^(%d+%.%d+%.%d+)") or "0.0.1"
    local major = tonumber(newest:match("^(%d+)")) or 0
    local newer = (major + 1) .. ".0.0"
    return newest, older, newer
end

local function VersionPackets(client)
    local out = {}
    for _, sent in ipairs(client.sent) do
        if sent[1] == "MUBER" and sent[2]:sub(1, 2) == "V~" then out[#out + 1] = sent end
    end
    return out
end

local function Warnings(client)
    local out = {}
    for _, text in ipairs(client.chatTexts) do
        if text:find("newer than your v", 1, true) then out[#out + 1] = text end
    end
    return out
end

T.test("MUB-22: same-version peers exchange V packets and stay silent", function()
    local world = T.newWorld()
    local a = world:addClient("Same1")
    local b = world:addClient("Same2")
    T.settle(world)

    T.eq(#Warnings(a), 0, "no warning on the same version")
    T.eq(#Warnings(b), 0, "no warning on the same version")
    T.ok(#VersionPackets(a) >= 1, "the login broadcast happened")
    T.ok(#VersionPackets(b) >= 1, "the login broadcast happened")
    T.eq(next(a.env.MuberDB.versionNotified), nil, "no peer is recorded")
    T.eq(next(b.env.MuberDB.versionNotified), nil, "no peer is recorded")
    T.clean(world)
end)

T.test("MUB-22: an outdated client is warned once and the newer peer's reply lands", function()
    local world = T.newWorld()
    -- The outdated client logs in first and broadcasts before the newer one
    -- joins MuberNet, so the newer client only hears it after a re-broadcast.
    local old = world:addClient("Old")
    local newest, older = DeriveVersions(old)
    old.env.Muber.Version = older
    T.settle(world)
    T.eq(#Warnings(old), 0, "nothing to warn about yet")

    local fresh = world:addClient("New")
    T.settle(world)

    -- The outdated client hears the newer login broadcast: one warning, one record.
    local warns = Warnings(old)
    T.eq(#warns, 1, "the outdated client is warned exactly once")
    T.ok(warns[1]:find(newest, 1, true), "the warning names the newer version")
    T.ok(warns[1]:find(older, 1, true), "the warning names the local version")
    local record = old.env.MuberDB.versionNotified["testnew"]
    T.ok(record and record.version == newest, "the newer peer is recorded")
    T.ok(type(record.at) == "number", "the record carries an epoch timestamp")

    -- Re-broadcast past the 10s throttle; the newer peer hears it and answers
    -- with a jittered reply that lands on the outdated client.
    world:advance(11)
    T.ok(old.env.Muber.Net.VersionCheck.Broadcast(), "the re-broadcast is due")
    T.settle(world)

    T.ok(#VersionPackets(fresh) >= 2, "the newer peer answered with its own version")
    T.eq(#Warnings(old), 1, "the reply refreshes the memory instead of warning twice")
    T.clean(world)
end)

T.test("MUB-22: warn-once per peer and version, expired memory re-warns, a changed version re-warns", function()
    local world = T.newWorld()
    local old = world:addClient("Old")
    local newest, older, newer = DeriveVersions(old)
    old.env.Muber.Version = older
    T.settle(world)

    local vc = old.env.Muber.Net.VersionCheck
    local util = old.env.Muber.Util
    local db = old.env.MuberDB
    local rememberFor = 3 * 24 * 60 * 60

    -- Hearing the newer peer's version warns once and records it.
    vc.Receive("Test New", { "V", "1", "A", newest })
    T.eq(#Warnings(old), 1, "the outdated client is warned")
    local record = db.versionNotified["testnew"]
    T.ok(record and record.version == newest, "the peer version is recorded")

    -- Hearing the same fresh version again only refreshes the memory.
    vc.Receive("Test New", { "V", "1", "A", newest })
    T.eq(#Warnings(old), 1, "the same version does not warn twice")

    -- A memory older than the 3-day window re-warns on the next hearing.
    -- The harness clock only moves with world:advance, so nudge it before
    -- the re-warn or the refreshed timestamp would not be strictly later.
    local before = db.versionNotified["testnew"].at
    db.versionNotified["testnew"].at = util.Now() - rememberFor - 60
    world:advance(1)
    vc.Receive("Test New", { "V", "1", "A", newest })
    T.eq(#Warnings(old), 2, "the expired memory re-warns")
    T.ok(db.versionNotified["testnew"].at > before, "the re-warn refreshes the memory")

    -- A different, newer version re-warns and replaces the record.
    vc.Receive("Test New", { "V", "1", "A", newer })
    T.eq(#Warnings(old), 3, "a changed version re-warns")
    T.eq(db.versionNotified["testnew"].version, newer, "the record follows the peer")

    -- An older peer version does not warn (it schedules a reply instead).
    vc.Receive("Test Slowpoke", { "V", "1", "A", "0.0.1" })
    T.eq(#Warnings(old), 3, "an older version does not warn")
    T.eq(db.versionNotified["testslowpoke"], nil, "an older peer is not recorded")
    T.clean(world)
end)

T.test("MUB-22: the login scan re-warns known newer peers and prunes stale records", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    local newest, older = DeriveVersions(client)
    client.env.Muber.Version = older
    T.settle(world)

    local vc = client.env.Muber.Net.VersionCheck
    local util = client.env.Muber.Util
    local db = client.env.MuberDB
    local now = util.Now()
    local rememberFor = 3 * 24 * 60 * 60

    db.versionNotified["testfresh"] = { version = newest, at = now - 3600 }
    db.versionNotified["testexpired"] = { version = newest, at = now - rememberFor - 60 }
    db.versionNotified["teststale"] = { version = "0.0.1", at = now - 60 }
    db.versionNotified["testcorrupt"] = "not a table"

    -- Past the login broadcast throttle so the scan's own broadcast is due.
    world:advance(11)
    vc.OnLogin()

    local warns = Warnings(client)
    T.eq(#warns, 1, "only the fresh known-newer peer re-warns")
    T.ok(warns[1]:find(newest, 1, true), "the login warning names the newer version")
    T.ok(db.versionNotified["testfresh"], "the fresh record survives the scan")
    T.eq(db.versionNotified["testexpired"], nil, "the expired record is pruned")
    T.eq(db.versionNotified["teststale"], nil, "the no-longer-newer record is pruned")
    T.eq(db.versionNotified["testcorrupt"], nil, "the corrupt record is pruned")
    T.ok(#VersionPackets(client) >= 2, "the scan broadcasts after pruning")
    T.clean(world)
end)

T.test("MUB-22: the login scan runs 8 seconds after PLAYER_LOGIN", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    -- addClient queues the init events but does not run them; advance past the
    -- login events, then to just before the 8s scan deadline.
    world:advance(7)
    T.eq(#VersionPackets(client), 0, "no version packet before the 8s scan")
    world:advance(2)
    T.ok(#VersionPackets(client) >= 1, "the version packet lands after the 8s scan")
    T.clean(world)
end)

T.test("MUB-22: roster growth broadcasts the version, a shrink does not", function()
    local world = T.newWorld()
    local size = 1
    local client = world:addClient("Solo")
    client.env.GetNumGroupMembers = function() return size end
    T.settle(world)

    local count = #VersionPackets(client)
    T.ok(count >= 1, "the login broadcast happened")

    -- A growth past the throttle broadcasts.
    world:advance(11)
    size = 2
    world:queueEvent(client, "GROUP_ROSTER_UPDATE")
    world:advance(0.5)
    T.eq(#VersionPackets(client), count + 1, "roster growth broadcasts")

    -- A repeat at the same size and a shrink do not.
    world:queueEvent(client, "GROUP_ROSTER_UPDATE")
    size = 1
    world:queueEvent(client, "GROUP_ROSTER_UPDATE")
    world:advance(0.5)
    T.eq(#VersionPackets(client), count + 1, "a shrink does not broadcast")

    -- Growing again past the throttle broadcasts.
    world:advance(11)
    size = 3
    world:queueEvent(client, "GROUP_ROSTER_UPDATE")
    world:advance(0.5)
    T.eq(#VersionPackets(client), count + 2, "the next growth broadcasts")
    T.clean(world)
end)

T.test("MUB-22: network disabled and /muber disconnect gate version broadcasts", function()
    local world = T.newWorld()
    local off = world:addClient("Off", { db = { network = { enabled = false } } })
    T.settle(world)
    T.eq(#VersionPackets(off), 0, "network disabled sends no version packet")
    T.ok(not off.env.Muber.Net.VersionCheck.Broadcast(), "a direct broadcast is refused while disabled")

    local on = world:addClient("On")
    T.settle(world)
    T.ok(#VersionPackets(on) >= 1, "the enabled client broadcasts at login")

    -- MUB-21: disconnect must keep the version traffic off the channel too.
    on.env.Muber.Services.Disconnect()
    local count = #VersionPackets(on)
    world:advance(11)
    T.ok(not on.env.Muber.Net.VersionCheck.Broadcast(), "a direct broadcast is refused while disconnected")
    T.eq(#VersionPackets(on), count, "no version packet while disconnected")

    -- /muber on re-joins and the broadcasts resume.
    on.env.SlashCmdList.MUBER("on")
    world:advance(11)
    T.ok(on.env.Muber.Net.VersionCheck.Broadcast(), "the broadcast is due after reconnect")
    world:advance(0.5)
    T.ok(#VersionPackets(on) >= count + 1, "broadcasts resume after reconnect")
    T.clean(world)
end)