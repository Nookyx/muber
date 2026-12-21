-- Net.VersionCheck
-- MUB-22: outdated-addon warning, FDJ messaging model. Peers on MuberNet
-- exchange a "V" packet carrying their addon version. Only a bare "X.Y" or
-- "X.Y.Z" version participates: a suffixed (beta) version parses as invalid,
-- so such a client neither announces nor warns nor answers, and peers ignore
-- its announcements. The newer side answers an older peer's announcement
-- with a jittered copy of its own version; the older side warns once per peer
-- and version and remembers it for three days, but never replies, so
-- mixed-version pairs cannot ping-pong. The mechanics follow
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

-- Session state: one pending jittered reply per peer, the roster size at
-- login, and the last announcement clock. None of it is persisted; a fresh
-- login re-arms all of it.
local pendingReply = {}
local lastGroupSize = nil
local lastBroadcastAt = nil

local function FactionCode()
    local faction = UtilMod.Faction()
    if faction == "Alliance" then return "A" end
    if faction == "Horde" then return "H" end
    return ""
end

-- FDJ-style parse: only a bare "X.Y" or "X.Y.Z" is a version. Anything else
-- (a prerelease suffix, extra segments, junk) is nil, so a client on a beta
-- build simply does not participate in the exchange until it runs a release
-- version. Capped like FDJ: at most 16 characters, major <= 99, minor and
-- patch <= 999.
local function ParseVersion(value)
    if type(value) ~= "string" or #value > 16 then return nil end
    local a, b, c = value:match("^(%d+)%.(%d+)%.(%d+)$")
    if not a then
        a, b = value:match("^(%d+)%.(%d+)$")
        c = "0"
    end
    if not a then return nil end
    a, b, c = tonumber(a), tonumber(b), tonumber(c)
    if not a or not b or not c or a > 99 or b > 999 or c > 999 then return nil end
    return { a, b, c }
end

-- Element-wise compare of the two parsed triples.
local function IsNewer(peer, mine)
    for index = 1, 3 do
        if peer[index] ~= mine[index] then return peer[index] > mine[index] end
    end
    return false
end

-- The gates every outgoing version packet passes, checked at send time:
-- our own version must be a parseable release version, network presence on,
-- no explicit disconnect, and a faction available for the packet's faction
-- field.
local function SendVersion()
    if not ParseVersion(NS.Version) then return false end
    if not PresenceMod.IsEnabled() then return false end
    if TransportMod.disconnected then return false end
    local faction = FactionCode()
    if faction == "" then return false end
    return TransportMod.SendChannel({ "V", ConstantsMod.ProtocolVersion, faction, tostring(NS.Version) })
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
    -- MUB-22 (beta.8 playtest wording): name the update channel instead of
    -- asking the peer for the version.
    UtilMod.Print("Muber Version " .. tostring(peerVersion) .. " is available (you have "
        .. tostring(NS.Version) .. "). Update on CurseForge.")
end

function VersionCheck.Receive(sender, fields)
    if type(fields) ~= "table" then return end
    local peerVersion = fields[4]
    local peerParts = ParseVersion(peerVersion)
    if not peerParts then return end
    local localParts = ParseVersion(NS.Version)
    if not localParts then return end

    local peerKey = UtilMod.NameKey(sender)
    if not peerKey then return end

    if IsNewer(localParts, peerParts) then
        -- The peer runs an older Muber: answer with our own version so the
        -- outdated side can warn about us. Only the newer side answers; the
        -- older side never replies to a newer peer, so mixed-version pairs
        -- cannot ping-pong. Older peers are never recorded; only newer ones
        -- are worth remembering.
        ScheduleReply(peerKey)
        return
    end

    if not IsNewer(peerParts, localParts) then return end

    -- The peer runs a newer Muber: warn once per peer and version and
    -- remember it for three days. We never answer a newer peer.
    local now = UtilMod.Now()
    local notified = Notify()
    local record = notified and notified[peerKey]
    if record and type(record.at) == "number"
        and now - record.at < ConstantsMod.Network.VersionRememberFor
        and record.version == peerVersion then
        -- Keep-alive: the same newer version heard again. Refresh the
        -- memory, but do not warn a second time.
        record.at = now
        return
    end
    Warn(peerVersion)
    if notified then notified[peerKey] = { version = peerVersion, at = now } end
end

-- The login scan, called 8s after PLAYER_LOGIN: prune expired, corrupt,
-- unparseable, and no-longer-newer records, re-warn peers whose remembered
-- version is still newer, then announce ourselves.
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