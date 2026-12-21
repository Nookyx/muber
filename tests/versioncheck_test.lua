-- MUB-22: outdated-addon version warning, FDJ messaging model. Peers on
-- MuberNet exchange the "V" packet kind. Only a bare "X.Y" or "X.Y.Z"
-- version participates: a suffixed (beta) version sends nothing, warns about
-- nothing, and is ignored in peers. The newer side answers an older peer's
-- announcement with a jittered copy of its own version; the older side never
-- replies, so mixed-version pairs cannot ping-pong. The older side warns once
-- per peer and version and remembers it for three days. Everything runs
-- through the module boundary.
local T = ...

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
        if text:find(" is available (you have ", 1, true) then out[#out + 1] = text end
    end
    return out
end

T.test("MUB-22: a suffixed own version sends nothing and warns about nothing", function()
    local world = T.newWorld()
    local client = world:addClient("Beta")
    client.env.Muber.Version = "9.9.9-beta.1"
    T.settle(world)

    -- The login scan and every broadcast are gated: a beta client does not
    -- participate in the version exchange at all.
    T.eq(#VersionPackets(client), 0, "a beta client never announces itself")
    T.ok(not client.env.Muber.Net.VersionCheck.Broadcast(), "a direct broadcast is refused")

    -- Heard packets from both a newer and an older peer change nothing.
    local vc = client.env.Muber.Net.VersionCheck
    vc.Receive("Test New", { "V", "1", "A", "99.0.0" })
    vc.Receive("Test Old", { "V", "1", "A", "0.0.1" })
    T.settle(world)
    T.eq(#Warnings(client), 0, "a beta client warns about nothing")
    T.eq(next(client.env.MuberDB.versionNotified), nil, "no peer is recorded")
    T.eq(#VersionPackets(client), 0, "a beta client never replies")
    T.clean(world)
end)

T.test("MUB-22: a peer on a suffixed version is ignored", function()
    local world = T.newWorld()
    local client = world:addClient("Pure")
    client.env.Muber.Version = "1.0.0"
    T.settle(world)

    local count = #VersionPackets(client)
    client.env.Muber.Net.VersionCheck.Receive("Test Beta", { "V", "1", "A", "2.0.0-beta.1" })
    T.settle(world)
    T.eq(#Warnings(client), 0, "a suffixed peer version warns nothing")
    T.eq(next(client.env.MuberDB.versionNotified), nil, "a suffixed peer is not recorded")
    T.eq(#VersionPackets(client), count, "a suffixed peer draws no reply")
    T.clean(world)
end)

T.test("MUB-22: only the newer peer answers, the older side never replies", function()
    local world = T.newWorld()
    local old = world:addClient("Old")
    old.env.Muber.Version = "1.0.0"
    T.settle(world)

    local fresh = world:addClient("New")
    fresh.env.Muber.Version = "2.0.0"
    T.settle(world)

    -- The outdated client hears the newer login broadcast and warns once.
    local warns = Warnings(old)
    T.eq(#warns, 1, "the outdated client is warned exactly once")
    T.ok(warns[1]:find("2.0.0", 1, true), "the warning names the newer version")
    T.ok(warns[1]:find("1.0.0", 1, true), "the warning names the local version")
    -- MUB-22 beta.8 playtest wording: the line points at CurseForge instead
    -- of asking the peer for the version.
    T.ok(warns[1]:find("Muber Version 2.0.0 is available (you have 1.0.0). Update on CurseForge.", 1, true),
        "the warning carries the CurseForge wording verbatim: " .. warns[1])
    T.ok(old.env.MuberDB.versionNotified["testnew"], "the newer peer is recorded")

    -- The outdated client never answers the newer peer: it sent only its
    -- login broadcast.
    T.eq(#VersionPackets(old), 1, "the older client does not reply")

    -- A re-broadcast past the throttle: the newer peer hears the older
    -- version and answers with a jittered reply of its own.
    world:advance(11)
    T.ok(old.env.Muber.Net.VersionCheck.Broadcast(), "the re-broadcast is due")
    T.settle(world)

    T.eq(#VersionPackets(fresh), 2, "the newer peer answered with its own version")
    T.eq(#VersionPackets(old), 2, "the older client only re-broadcast, it never answered")
    T.eq(#Warnings(old), 1, "the reply refreshes the memory instead of warning twice")
    T.clean(world)
end)

T.test("MUB-22: same-version peers stay fully silent", function()
    local world = T.newWorld()
    local a = world:addClient("Same1")
    a.env.Muber.Version = "1.0.0"
    local b = world:addClient("Same2")
    b.env.Muber.Version = "1.0.0"
    T.settle(world)

    T.eq(#Warnings(a), 0, "no warning on the same version")
    T.eq(#Warnings(b), 0, "no warning on the same version")
    T.eq(#VersionPackets(a), 1, "the login broadcast happened and drew no reply")
    T.eq(#VersionPackets(b), 1, "the login broadcast happened and drew no reply")
    T.eq(next(a.env.MuberDB.versionNotified), nil, "no peer is recorded")
    T.eq(next(b.env.MuberDB.versionNotified), nil, "no peer is recorded")
    T.clean(world)
end)

T.test("MUB-22: warn-once per peer and version, expired memory re-warns, a changed version re-warns, an older peer draws a reply", function()
    local world = T.newWorld()
    local client = world:addClient("Mid")
    client.env.Muber.Version = "1.0.0"
    T.settle(world)

    local vc = client.env.Muber.Net.VersionCheck
    local util = client.env.Muber.Util
    local db = client.env.MuberDB
    local rememberFor = 3 * 24 * 60 * 60

    -- Hearing the newer peer's version warns once and records it.
    vc.Receive("Test New", { "V", "1", "A", "2.0.0" })
    T.eq(#Warnings(client), 1, "the outdated client is warned")
    local record = db.versionNotified["testnew"]
    T.ok(record and record.version == "2.0.0", "the peer version is recorded")

    -- Hearing the same fresh version again only refreshes the memory.
    vc.Receive("Test New", { "V", "1", "A", "2.0.0" })
    T.eq(#Warnings(client), 1, "the same version does not warn twice")

    -- A memory older than the 3-day window re-warns on the next hearing.
    -- The harness clock only moves with world:advance, so nudge it before
    -- the re-warn or the refreshed timestamp would not be strictly later.
    local before = db.versionNotified["testnew"].at
    db.versionNotified["testnew"].at = util.Now() - rememberFor - 60
    world:advance(1)
    vc.Receive("Test New", { "V", "1", "A", "2.0.0" })
    T.eq(#Warnings(client), 2, "the expired memory re-warns")
    T.ok(db.versionNotified["testnew"].at > before, "the re-warn refreshes the memory")

    -- A different, newer version re-warns and replaces the record.
    vc.Receive("Test New", { "V", "1", "A", "3.0.0" })
    T.eq(#Warnings(client), 3, "a changed version re-warns")
    T.eq(db.versionNotified["testnew"].version, "3.0.0", "the record follows the peer")

    -- An older peer draws no warning and no record, but a jittered reply
    -- with our own version.
    local count = #VersionPackets(client)
    vc.Receive("Test Slowpoke", { "V", "1", "A", "0.0.1" })
    T.settle(world)
    T.eq(#Warnings(client), 3, "an older version does not warn")
    T.eq(db.versionNotified["testslowpoke"], nil, "an older peer is not recorded")
    T.eq(#VersionPackets(client), count + 1, "the older peer draws one reply")
    T.clean(world)
end)

T.test("MUB-22: the login scan re-warns known newer peers and prunes stale records", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    client.env.Muber.Version = "1.0.0"
    T.settle(world)

    local vc = client.env.Muber.Net.VersionCheck
    local util = client.env.Muber.Util
    local db = client.env.MuberDB
    local now = util.Now()
    local rememberFor = 3 * 24 * 60 * 60

    db.versionNotified["testfresh"] = { version = "2.0.0", at = now - 3600 }
    db.versionNotified["testexpired"] = { version = "2.0.0", at = now - rememberFor - 60 }
    db.versionNotified["teststale"] = { version = "0.0.1", at = now - 60 }
    db.versionNotified["testsuffix"] = { version = "2.0.0-beta.1", at = now - 60 }
    db.versionNotified["testcorrupt"] = "not a table"

    -- Past the login broadcast throttle so the scan's own broadcast is due.
    world:advance(11)
    vc.OnLogin()

    local warns = Warnings(client)
    T.eq(#warns, 1, "only the fresh known-newer peer re-warns")
    T.ok(warns[1]:find("2.0.0", 1, true), "the login warning names the newer version")
    T.ok(db.versionNotified["testfresh"], "the fresh record survives the scan")
    T.eq(db.versionNotified["testexpired"], nil, "the expired record is pruned")
    T.eq(db.versionNotified["teststale"], nil, "the no-longer-newer record is pruned")
    T.eq(db.versionNotified["testsuffix"], nil, "the unparseable record is pruned")
    T.eq(db.versionNotified["testcorrupt"], nil, "the corrupt record is pruned")
    T.ok(#VersionPackets(client) >= 2, "the scan broadcasts after pruning")
    T.clean(world)
end)

T.test("MUB-22: the login scan runs 8 seconds after PLAYER_LOGIN", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    client.env.Muber.Version = "1.0.0"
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
    client.env.Muber.Version = "1.0.0"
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
    off.env.Muber.Version = "1.0.0"
    T.settle(world)
    T.eq(#VersionPackets(off), 0, "network disabled sends no version packet")
    T.ok(not off.env.Muber.Net.VersionCheck.Broadcast(), "a direct broadcast is refused while disabled")

    local on = world:addClient("On")
    on.env.Muber.Version = "1.0.0"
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