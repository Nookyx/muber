-- Core.Mesh.Presence
-- Network participation is deliberately separate from portal-driver status.
-- Any MuberX user can announce presence and relay peer discovery, even without portals.
local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

local Presence = NS.Module("Core.Mesh.Presence", { "Core.Constants", "Core.Util", "Core.Database", "Core.Mesh.Transport" }, { "Core.Mesh.Discovery", "UI.MainFrame" })
NS.Mesh = NS.Mesh or {}
NS.Mesh.Presence = Presence
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local TransportMod = NS.Mod("Core.Mesh.Transport")
local ChannelMod = NS.Mod("Core.Mesh.Channel")

-- H presence heartbeats run on their own cadence, distinct from
-- the D-beacon HeartbeatSeconds (60): presence is a low-frequency
-- liveness ping, beacons carry the service listing.
local PRESENCE_HEARTBEAT_SECONDS = 120
local PRESENCE_HEARTBEAT_JITTER = 20
local GOODBYE_MAX_PEERS = 24
local lastHelloAt = 0
local nextHelloDue = -1000
local lastGoodbyeAt = 0

local function Now()
    return UtilMod.Now()
end

local function BuildHello(active)
    local level = 0
    if type(UnitLevel) == "function" then
        local ok, value = pcall(UnitLevel, "player")
        if ok then level = UtilMod.Num(value, 0, 100) or 0 end
    end
    return {
        "H", ConstantsMod.ProtocolVersion, UtilMod.FactionCode(),
        UtilMod.ZoneName(), UtilMod.PlayerClassToken() or "UNKNOWN",
        tostring(level or 0), active and "1" or "0",
    }
end

function Presence.IsEnabled()
    return MuberXDB and MuberXDB.network and MuberXDB.network.enabled ~= false
end

function Presence.Announce(force, target)
    if not Presence.IsEnabled() then return false, "network presence is disabled" end
    if UtilMod.FactionCode() == "" then return false, "faction is not available" end
    local now = Now()
    if not force and now - lastHelloAt < PRESENCE_HEARTBEAT_SECONDS then return false, "presence heartbeat is still fresh" end

    local fields = BuildHello(true)
    -- The heartbeat clock advances only on an accepted send
    -- (delivery callback), not on enqueue.
    local function markSent()
        lastHelloAt = Now()
    end
    local ok, reason
    if target then
        ok, reason = TransportMod.SendWhisper(target, fields, "presence:" .. string.lower(target), markSent)
    elseif ChannelMod.OnNetwork() then
        ok, reason = TransportMod.SendChannel(fields, "channel:H", markSent)
    else
        ok, reason = false, "not joined to MuberXMesh"
    end
    return ok, reason
end

function Presence.SendGoodbye()
    if not MuberXDB or not MuberXDB.network then return false end
    local fields = { "G", ConstantsMod.ProtocolVersion, UtilMod.FactionCode() }
    local sent = 0
    if ChannelMod.OnNetwork() and TransportMod.SendChannel(fields, "channel:G") then sent = sent + 1 end

    -- Only whisper a goodbye to a contact we heard from recently.
    -- ListPeers is sorted newest seenAt first, so filtering by GoodbyeFresh
    -- keeps the freshest contacts and the cap below never drops a fresh one
    -- in favour of a stale one.
    local now = Now()
    local peers = NS.Mod("Core.Mesh.Discovery").ListPeers(false)
    local targets = {}
    for _, entry in ipairs(peers) do
        if now - (entry.seenAt or 0) <= ConstantsMod.Network.GoodbyeFresh then
            targets[#targets + 1] = entry
        end
    end
    for index = 1, math.min(#targets, GOODBYE_MAX_PEERS) do
        if TransportMod.SendWhisper(targets[index].name, fields, "goodbye:" .. string.lower(targets[index].name)) then
            sent = sent + 1
        end
    end
    lastGoodbyeAt = Now()
    return sent > 0
end

function Presence.SetEnabled(enabled)
    if not MuberXDB or not MuberXDB.network then return false end
    enabled = not not enabled
    if enabled then
        MuberXDB.network.enabled = true
        local ok = Presence.Announce(true)
        return true, ok
    end

    if Presence.IsEnabled() then Presence.SendGoodbye() end
    MuberXDB.network.enabled = false
    return true
end

function Presence.Receive(sender, fields, distribution)
    if fields[3] ~= UtilMod.FactionCode() then return false end
    local active = fields[7] == "1" -- only an explicit "1" is active; a short hello is malformed, not online
    if not active then
        if NS.State and NS.State.presence then NS.State.presence[UtilMod.NameKey(sender)] = nil end
        NS.Mod("Core.Mesh.Discovery").ForgetDirect(sender)
        NS.Mod("UI.MainFrame"):RequestRefresh()
        return true
    end

    local entry = {
        name = sender,
        faction = fields[3],
        zone = fields[4] or "Unknown",
        class = fields[5] or "UNKNOWN",
        level = tonumber(fields[6]) or 0,
        seen = Now(),
        via = distribution,
    }
    NS.State.presence = NS.State.presence or {}
    NS.State.presence[UtilMod.NameKey(sender)] = entry

    -- The event sender is direct evidence of a MuberX client. CHANNEL presence
    -- is direct but not a verified whisper contact; WHISPER contacts are marked
    -- verified by Inbox before this handler runs.
    NS.Mod("Core.Mesh.Discovery").RememberDirect(sender, sender, distribution, "H")
    NS.Mod("UI.MainFrame"):RequestRefresh()
    return true
end

function Presence.ReceiveGoodbye(sender, fields)
    if fields[3] ~= UtilMod.FactionCode() then return false end
    local key = UtilMod.NameKey(sender)
    if NS.State and NS.State.presence then NS.State.presence[key] = nil end
    if NS.State and NS.State.listings then NS.State.listings[key] = nil end
    local discovery = NS.Mod("Core.Mesh.Discovery")
    discovery.ForgetDirect(sender)
    discovery.ForgetDriver(sender)
    NS.Mod("UI.MainFrame"):RequestRefresh()
    return true
end

function Presence.OnChannelJoined()
    Presence.Announce(true)
end

function Presence.Tick()
    if not Presence.IsEnabled() then return end
    if not ChannelMod.OnNetwork() then return end
    -- The jitter is drawn once when the due time is set (below and on
    -- Announce), not re-rolled every tick, so a near-miss cannot
    -- postpone the heartbeat indefinitely.
    if Now() >= nextHelloDue then
        Presence.Announce(true)
        nextHelloDue = Now() + PRESENCE_HEARTBEAT_SECONDS + math.random(0, PRESENCE_HEARTBEAT_JITTER)
    end

    -- Keep only recent observed MuberX clients in the transient presence table.
    if NS.State and NS.State.presence then
        for key, entry in pairs(NS.State.presence) do
            if Now() - (entry.seen or 0) > ConstantsMod.PresenceTTL then NS.State.presence[key] = nil end
        end
    end
end

-- Active listings, the same TTL rule Services.ListingsSorted uses:
-- the driver count the status bubble used to carry, counted here
-- directly so Presence stays independent of the Services module.
local function ActiveListingCount()
    local count, now = 0, Now()
    for _, listing in pairs((NS.State and NS.State.listings) or {}) do
        if now - (listing.seen or 0) <= ConstantsMod.ListingTTLFor(listing) then count = count + 1 end
    end
    return count
end

function Presence.StatusText()
    if not Presence.IsEnabled() then return "presence disabled" end
    local count, now = 0, Now()
    for _, entry in pairs((NS.State and NS.State.presence) or {}) do
        if now - (entry.seen or 0) <= ConstantsMod.PresenceTTL then count = count + 1 end
    end
    return string.format("presence enabled; %d other MuberX client(s) heard recently; %d driver(s)",
        count, ActiveListingCount())
end
