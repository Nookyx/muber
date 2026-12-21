-- Net.VersionCheck
-- MUB-22: outdated-addon warning. Peers on MuberNet exchange a "V" packet
-- carrying their addon version. A client that hears a strictly newer version
-- warns once per peer and version, remembers that peer for three days, and
-- answers with a jittered copy of its own version. The mechanics follow
-- ForeverDungeonJournal's VersionCheck: broadcast 8s after login, broadcast
-- again when the group roster grows, a 10s send throttle, 1-5s jittered
-- replies, and a 3-day per-peer memory. Old clients drop the unknown kind
-- silently, so the wire stays compatible for one release cycle.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local VersionCheck = NS.Module("Core.Net.VersionCheck", { "Core.Constants", "Core.Util", "Core.Net.Transport", "Core.Net.Presence" })
NS.Net = NS.Net or {}
NS.Net.VersionCheck = VersionCheck
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local TransportMod = NS.Mod("Core.Net.Transport")
local PresenceMod = NS.Mod("Core.Net.Presence")

-- Session state: one pending jittered reply per peer, the peers already
-- answered this session (the older-peer reply dampener), the roster size at
-- login, and the last announcement clock. None of it is persisted; a fresh
-- login re-arms all of it.
local pendingReply = {}
local answeredPeers = {}
local lastGroupSize = nil
local lastBroadcastAt = nil

local function FactionCode()
    local faction = UtilMod.Faction()
    if faction == "Alliance" then return "A" end
    if faction == "Horde" then return "H" end
    return ""
end

-- Every numeric run in the version string, element-wise ("0.13.0-beta.7"
-- becomes {0, 13, 0, 7}). Capped at 8 elements; nil when no digits exist.
local function ParseVersion(value)
    if type(value) ~= "string" then return nil end
    local parts = {}
    for number in value:gmatch("%d+") do
        parts[#parts + 1] = tonumber(number)
        if #parts >= 8 then break end
    end
    if #parts == 0 then return nil end
    return parts
end

-- Element-wise zero-padded compare. This orders "0.13.0-beta.6" below
-- "0.13.0" for free: a release carries no trailing beta element.
local function IsNewer(peer, mine)
    local count = #peer > #mine and #peer or #mine
    for index = 1, count do
        local theirs = peer[index] or 0
        local ours = mine[index] or 0
        if theirs ~= ours then return theirs > ours end
    end
    return false
end

-- The gates every outgoing version packet passes, checked at send time:
-- network presence on, no explicit disconnect, and a faction available for
-- the packet's faction field.
local function SendVersion()
    if not PresenceMod.IsEnabled() then return false end
    if TransportMod.disconnected then return false end
    local faction = FactionCode()
    if faction == "" then return false end
    return TransportMod.SendChannel({ "V", ConstantsMod.ProtocolVersion, faction, tostring(NS.Version or "?") })
end

-- Announce our own version, throttled. The clock is the epoch one (Util.Now)
-- like every other persisted timestamp; the MUB-1 lesson is that the boot
-- clock and the epoch clock must never be mixed.
function VersionCheck.Broadcast()
    local now = UtilMod.Now()
    if lastBroadcastAt and now - lastBroadcastAt < ConstantsMod.Network.VersionSendThrottle then
        return false
    end
    if not SendVersion() then return false end
    lastBroadcastAt = now
    return true
end

-- One jittered reply per peer at a time. The reply is a plain version
-- broadcast (not a whisper: trial accounts cannot whisper, and the packet is
-- not secret), bypassing the announcement throttle because it is an answer,
-- not a broadcast. The gates are re-checked when the reply fires: the
-- network may be disabled or disconnected while it is pending.
local function ScheduleReply(peerKey)
    if not peerKey or pendingReply[peerKey] then return end
    pendingReply[peerKey] = true
    local network = ConstantsMod.Network
    local delay = network.VersionReplyMin + math.random() * (network.VersionReplyMax - network.VersionReplyMin)
    UtilMod.After(delay, function()
        pendingReply[peerKey] = nil
        SendVersion()
    end, "version reply")
end

local function Notify()
    if type(MuberDB) ~= "table" then return nil end
    if type(MuberDB.versionNotified) ~= "table" then return nil end
    return MuberDB.versionNotified
end

local function Warn(peerVersion)
    UtilMod.Print("MUBER " .. tostring(peerVersion) .. " is newer than your v" .. tostring(NS.Version)
        .. ". Ask them for the latest version.")
end

function VersionCheck.Receive(sender, fields)
    if type(fields) ~= "table" then return end
    local peerVersion = fields[4]
    local peerParts = ParseVersion(peerVersion)
    if not peerParts then return end
    local localParts = ParseVersion(NS.Version)
    if not localParts then return end

    local peerKey = UtilMod.NameKey(sender)
    local now = UtilMod.Now()

    if IsNewer(peerParts, localParts) then
        -- The peer runs a newer Muber: warn once per peer and version,
        -- record it for three days, and answer with our own version.
        if not peerKey then return end
        local notified = Notify()
        local record = notified and notified[peerKey]
        if record and type(record.at) == "number"
            and now - record.at < ConstantsMod.Network.VersionRememberFor
            and record.version == peerVersion then
            -- Keep-alive: the same newer version heard again. Refresh the
            -- memory, but do not warn or answer a second time.
            record.at = now
            return
        end
        Warn(peerVersion)
        if notified then notified[peerKey] = { version = peerVersion, at = now } end
        ScheduleReply(peerKey)
        return
    end

    -- Not newer. Equal versions stay silent. An older peer gets one answer
    -- with our own version per session: without the dampener, two clients on
    -- different versions would answer each other's replies forever. Older
    -- peers are never recorded; only newer ones are worth remembering.
    if not peerKey or answeredPeers[peerKey] then return end
    answeredPeers[peerKey] = true
    ScheduleReply(peerKey)
end

-- The login scan, called 8s after PLAYER_LOGIN: prune expired, corrupt, and
-- no-longer-newer records, re-warn peers whose remembered version is still
-- newer, then announce ourselves.
function VersionCheck.OnLogin()
    local notified = Notify()
    if notified then
        local now = UtilMod.Now()
        local localParts = ParseVersion(NS.Version)
        for peerKey, record in pairs(notified) do
            if type(record) ~= "table" or type(record.version) ~= "string" or type(record.at) ~= "number" then
                notified[peerKey] = nil
            elseif now - record.at >= ConstantsMod.Network.VersionRememberFor then
                notified[peerKey] = nil
            else
                local recordParts = ParseVersion(record.version)
                if recordParts and localParts and IsNewer(recordParts, localParts) then
                    Warn(record.version)
                else
                    notified[peerKey] = nil
                end
            end
        end
    end
    VersionCheck.Broadcast()
end

-- Baseline the roster size at login so the first GROUP_ROSTER_UPDATE does
-- not read as growth.
function VersionCheck.OnPlayerLogin()
    if type(GetNumGroupMembers) ~= "function" then return end
    local ok, size = pcall(GetNumGroupMembers)
    if ok and type(size) == "number" then lastGroupSize = size end
end

-- GROUP_ROSTER_UPDATE: a growing group means new (possibly outdated) players
-- just arrived, so announce the version again. A shrink or an unchanged size
-- does nothing.
function VersionCheck.OnRosterUpdate()
    if type(GetNumGroupMembers) ~= "function" then return end
    local ok, size = pcall(GetNumGroupMembers)
    if not ok or type(size) ~= "number" then return end
    if lastGroupSize and size > lastGroupSize then
        VersionCheck.Broadcast()
    end
    lastGroupSize = size
end