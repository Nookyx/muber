-- Core.Mesh.Inbox
-- Validates routes and dispatches incoming MuberX packets. As in Wuber, only
-- D/X/Q/H/G/V are channel kinds; K, booking messages and the reviews
-- (S and T) are whisper-only.
local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

local Inbox = NS.Module("Core.Mesh.Inbox", { "Core.Util", "Core.Protocol", "Core.Mesh.Presence", "Core.Mesh.Discovery", "Core.Mesh.Beacons", "Services.PortalServices", "Core.Mesh.VersionCheck" })
NS.Mesh = NS.Mesh or {}
NS.Mesh.Inbox = Inbox
local UtilMod = NS.Mod("Core.Util")
local ProtocolMod = NS.Mod("Core.Protocol")
local PresenceMod = NS.Mod("Core.Mesh.Presence")
local DiscoveryMod = NS.Mod("Core.Mesh.Discovery")
local BeaconsMod = NS.Mod("Core.Mesh.Beacons")
local ServicesMod = NS.Mod("Services.PortalServices")
local VersionCheckMod = NS.Mod("Core.Mesh.VersionCheck")
local TransportMod = NS.Mod("Core.Mesh.Transport")
local ChannelMod = NS.Mod("Core.Mesh.Channel")
local ConstantsMod = NS.Mod("Core.Constants")
local ProtocolModVersion = ConstantsMod.ProtocolVersion

local CHANNEL_KINDS = { D = true, X = true, Q = true, H = true, G = true, V = true }
local VALID_KINDS = {
    D = true, X = true, Q = true, H = true, G = true,
    K = true, R = true, A = true, N = true, C = true, E = true, V = true, S = true, T = true,
}

local function IsSameFactionPacket(kind, fields, sender)
    local faction = UtilMod.FactionCode()
    if faction == "" then return false end
    if kind == "R" then return fields[5] == faction end
    -- The review packets are {S, ver, rating, faction} and
    -- {T, ver, rating, faction}, so the faction code rides in
    -- field 4 (field 3 is the rating itself).
    if kind == "S" or kind == "T" then return fields[4] == faction end
    if kind == "A" or kind == "N" then
        return ServicesMod.HasPendingOutgoing(sender, fields[3])
    end
    -- A cancel only matches a live booking the sender can withdraw:
    -- a New incoming request (sender is the rider) or an Accepted
    -- outgoing ride (sender is the driver).
    if kind == "C" then
        return ServicesMod.HasCancellableBooking(sender, fields[3])
    end
    -- A completion only matches a live Accepted outgoing ride whose
    -- driver is the sender.
    if kind == "E" then
        return ServicesMod.HasCompletableBooking(sender, fields[3])
    end
    return fields[3] == faction
end

local function RecordSelfEcho(distribution)
    if not NS.State then return end
    local stats = NS.State.selfEchoStats
    if type(stats) ~= "table" then
        stats = { total = 0, byRoute = { CHANNEL = 0, WHISPER = 0 }, lastAt = 0 }
        NS.State.selfEchoStats = stats
    end
    stats.total = (stats.total or 0) + 1
    stats.byRoute = stats.byRoute or { CHANNEL = 0, WHISPER = 0 }
    stats.byRoute[distribution] = (stats.byRoute[distribution] or 0) + 1
    stats.lastAt = UtilMod.Now()
end

local function RecordIncoming(sender, distribution, kind)
    if not NS.State then return end
    local stats = NS.State.incomingStats
    if type(stats) ~= "table" then
        stats = { total = 0, byRoute = { CHANNEL = 0, WHISPER = 0 }, bySender = {}, last = nil }
        NS.State.incomingStats = stats
    end
    stats.total = (stats.total or 0) + 1
    stats.byRoute = stats.byRoute or { CHANNEL = 0, WHISPER = 0 }
    stats.byRoute[distribution] = (stats.byRoute[distribution] or 0) + 1
    stats.bySender = stats.bySender or {}
    local key = UtilMod.NameKey(sender) or string.lower(sender)
    local entry = stats.bySender[key] or { name = sender, total = 0, CHANNEL = 0, WHISPER = 0 }
    entry.name = sender
    entry.total = (entry.total or 0) + 1
    entry[distribution] = (entry[distribution] or 0) + 1
    entry.lastAt = UtilMod.Now()
    entry.lastKind = kind
    stats.bySender[key] = entry
    stats.last = { name = sender, route = distribution, kind = kind, at = entry.lastAt }

    -- Keep diagnostics bounded even if a busy channel sends many packets.
    local count, oldestKey, oldestAt = 0, nil, nil
    for senderKey, senderEntry in pairs(stats.bySender) do
        count = count + 1
        local at = senderEntry.lastAt or 0
        if not oldestAt or at < oldestAt then oldestKey, oldestAt = senderKey, at end
    end
    if count > 40 and oldestKey and oldestKey ~= key then stats.bySender[oldestKey] = nil end
end

function Inbox.OnAddonMessage(prefix, message, distribution, sender, target, zoneChannelID, localID, channelName)
    -- The instance pause drops every incoming packet before it is
    -- validated, counted or dispatched; the client stays joined, so the
    -- game still delivers, but nothing is processed into state.
    if TransportMod.instancePaused then return end
    if prefix ~= ConstantsMod.AddonMessagePrefix then return end
    sender = UtilMod.Str(sender, 80)
    if not sender then return end
    if distribution ~= "CHANNEL" and distribution ~= "WHISPER" then return end

    -- Same pattern as Wuber Net.Inbox: resolve the sender's canonical player key,
    -- compare it with our local player key, record a channel echo, and return before
    -- decoding or counting it as remote traffic. The aliases cover Forever's
    -- UnitName / UnitFullName split (e.g. "Tinks" + "Ashbourne" vs "Tinks Ashbourne").
    if UtilMod.IsPlayerName(sender) or UtilMod.NameKey(sender) == UtilMod.PlayerKey() then
        RecordSelfEcho(distribution)
        return
    end

    local fields = ProtocolMod.Unpack(message)
    if not fields then return end
    -- Only the current protocol version is understood; a peer on a
    -- different version may mean something else by these packets.
    if fields[2] ~= ProtocolModVersion then return end
    local kind = fields[1]
    if not VALID_KINDS[kind] then return end
    if not IsSameFactionPacket(kind, fields, sender) then return end

    if distribution == "CHANNEL" then
        if not ChannelMod.IsOurChannelEvent(target, localID, channelName) then return end
        if not CHANNEL_KINDS[kind] then return end
        NS.State.channelOthersAt = UtilMod.Now()
    end
    if NS.State then NS.State.validAddonMessages = (NS.State.validAddonMessages or 0) + 1 end
    RecordIncoming(sender, distribution, kind)

    if distribution == "WHISPER" then
        -- Only the CHAT_MSG_ADDON sender is used as the contact identity.
        DiscoveryMod.OnWhisperContact(sender)
    elseif kind ~= "G" then
        -- Every valid event sender is direct evidence of a MuberX client.
        -- It is not a verified whisper contact unless the route is WHISPER.
        DiscoveryMod.RememberDirect(sender, sender, "CHANNEL", kind)
    end

    if kind == "H" then
        PresenceMod.Receive(sender, fields, distribution)
    elseif kind == "G" then
        PresenceMod.ReceiveGoodbye(sender, fields)
        -- The sender is leaving; stop beaconing it as a rider too.
        BeaconsMod.ForgetRider(sender)
    elseif kind == "V" then
        -- Version exchange; the faction check above already ran on
        -- field 3, so a V packet that reaches here is same-faction traffic.
        VersionCheckMod.Receive(sender, fields)
    elseif kind == "D" then
        ServicesMod.ReceiveBeacon(sender, fields, distribution)
    elseif kind == "X" then
        ServicesMod.ReceiveOffline(sender, fields, distribution)
    elseif kind == "Q" then
        BeaconsMod.HeardQuery(sender, fields, distribution)
    elseif kind == "K" and distribution == "WHISPER" then
        DiscoveryMod.ReceiveGossip(sender, fields)
    elseif (kind == "R" or kind == "A" or kind == "N" or kind == "C" or kind == "E") and distribution == "WHISPER" then
        ServicesMod.HandleBookingMessage(sender, fields)
    elseif kind == "S" and distribution == "WHISPER" then
        -- A rider's rating for the driver who drove them. The faction
        -- check above already ran on field 4, so this is same-faction traffic.
        ServicesMod.HandleReview(sender, fields)
    elseif kind == "T" and distribution == "WHISPER" then
        -- A driver's rating for the rider they drove. The faction
        -- check above already ran on field 4, so this is same-faction traffic.
        ServicesMod.HandleRiderReview(sender, fields)
    end
end
