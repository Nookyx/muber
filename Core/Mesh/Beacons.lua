-- Core.Mesh.Beacons
-- MuberX adaptation of Wuber's D/X/Q beacon behaviour. Driver data is sourced
-- only from the driver's own D beacon; Q is a discovery ping, X withdraws it.
local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

local Beacons = NS.Module("Core.Mesh.Beacons", { "Core.Constants", "Core.Util", "Core.Protocol", "Core.Mesh.Transport", "Core.Mesh.Presence", "Core.Mesh.Discovery", "Services.PortalServices" }, { "UI.MainFrame" })
NS.Mesh = NS.Mesh or {}
NS.Mesh.Beacons = Beacons
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local ProtocolMod = NS.Mod("Core.Protocol")
local TransportMod = NS.Mod("Core.Mesh.Transport")
local ChannelMod = NS.Mod("Core.Mesh.Channel")
local PresenceMod = NS.Mod("Core.Mesh.Presence")
local DiscoveryMod = NS.Mod("Core.Mesh.Discovery")
local ServicesMod = NS.Mod("Services.PortalServices")
local ProtocolModVersion = ConstantsMod.ProtocolVersion

local riderKeep = ConstantsMod.Network.RiderKeep
local queryQuiet = ConstantsMod.Network.QueryQuiet
local riders = {}
local lastChannelQueryAt = -1000
local lastQueryReplyAt = {}
local lastBeaconAt = 0
local nextBeaconDue = -1000
local lastBeaconSignature
local lastOfflineAt = 0
-- Rotating cursor over the sorted rider list: without it the
-- first 24 names alphabetically get every heartbeat and the
-- rest get none. The cursor advances past the last served
-- rider and wraps, so every rider is served in turn.
local riderCursor = 0

local function Now()
    return UtilMod.Now()
end

local function IsOnlineDriver()
    return MuberXDB and MuberXDB.online and UtilMod.IsMage() and #ServicesMod.EnabledPortals() > 0
        and not ServicesMod.RunePaused()
end

local function ChannelFlag()
    local at = NS.State and NS.State.channelOthersAt
    return (at and Now() - at < ConstantsMod.Network.ChannelFlagFresh and ChannelMod.OnNetwork()) and "1" or "0"
end

-- The wire price for one offered Muber Eats, through the one
-- effective-price reader: an own price rides verbatim so the raw text
-- the driver typed reaches the rider unchanged; an empty box rides
-- the eats default price.
local function MuberXEatsWirePrice(priceKey)
    if not MuberXDB then return "0" end
    local price = ServicesMod.EatsPrice(priceKey == "foodPrice" and "food" or "water")
    if type(price) == "number" then return UtilMod.FormatGold(price) end
    if type(price) == "string" and price ~= "" then return price end
    return "0"
end

-- The driver's average rating as a wire string (one decimal, e.g. "4.3"),
-- folded from the local review counters. nil with no reviews yet: the field
-- simply does not ride, and a rider on an older beacon hides the rating in
-- the Favorites rows instead of guessing one.
local function RatingWire()
    local stats = MuberXDB and MuberXDB.stats
    local driver = stats and stats.driver
    local reviews = driver and tonumber(driver.reviewsReceived) or 0
    if reviews <= 0 then return nil end
    local points = tonumber(driver.reviewPoints) or 0
    return string.format("%.1f", points / reviews)
end

function Beacons.BuildBeacon()
    local summary = ServicesMod.PortalSummary()
    if summary == "" then return nil end
    local fields = {
        "D", ProtocolModVersion, UtilMod.FactionCode(), NS.Version,
        ChannelFlag(), UtilMod.ZoneName(), summary,
    }
    -- The additive Muber Eats tail. Field 8 is food, field 9
    -- water: "" when the driver offers nothing, "0" when offered free,
    -- else the driver's price string. Both fields ride together once
    -- either offer stands, so the tail shape stays stable; with neither
    -- offered the beacon keeps exactly seven fields.
    --
    -- Field 10 is the single global driver note ("" never rides:
    -- empty means no note). When the note rides without Muber Eats offers,
    -- fields 8/9 ride as "" placeholders so the tail slots stay contiguous
    -- (no nil holes before field 10); with nothing configured at all the
    -- beacon stays at seven fields, exactly as before.
    local offerFood = MuberXDB and MuberXDB.offerFood
    local offerWater = MuberXDB and MuberXDB.offerWater
    local note = MuberXDB and MuberXDB.note
    if type(note) ~= "string" or note == "" then note = nil end
    if offerFood or offerWater then
        fields[8] = offerFood and MuberXEatsWirePrice("foodPrice") or ""
        fields[9] = offerWater and MuberXEatsWirePrice("waterPrice") or ""
    elseif note then
        fields[8] = ""
        fields[9] = ""
    end
    if note then fields[10] = note end
    -- Field 11 is the driver's average rating ("" never rides: no reviews
    -- means the field is simply absent). When it rides without the offers or
    -- note, the earlier tail slots ride as "" placeholders so the tail stays
    -- contiguous (no nil holes before field 11).
    local rating = RatingWire()
    if rating then
        if not fields[8] then fields[8] = "" end
        if not fields[9] then fields[9] = "" end
        if not fields[10] then fields[10] = "" end
        fields[11] = rating
        -- Field 12 is the review count behind the average (additive:
        -- older clients ignore it, and a beacon without it renders the
        -- bare average as before).
        fields[12] = tostring(tonumber(MuberXDB.stats.driver.reviewsReceived) or 0)
    end
    return fields
end

local function SendToRiders(fields, maxCount, onDone)
    local now, sent = Now(), 0
    local names = {}
    for key, entry in pairs(riders) do
        if now - (entry.at or 0) > riderKeep then
            riders[key] = nil
        elseif DiscoveryMod.IsOffline(entry.name) then
            -- The rider is in an offline cooldown (its not-found line
            -- took it there). Drop it: the record expires on its own, but the
            -- rider has no reason to survive it, and the heartbeat must stop
            -- whispering a name that cannot answer.
            riders[key] = nil
        else
            names[#names + 1] = entry.name
        end
    end
    table.sort(names)
    local limit = math.min(#names, maxCount or 24)
    for served = 1, limit do
        local index = ((riderCursor + served - 1) % #names) + 1
        local name = names[index]
        if TransportMod.SendWhisper(name, fields, "whisper:" .. string.lower(name) .. ":" .. fields[1], onDone) then
            sent = sent + 1
        end
    end
    if #names > 0 then riderCursor = (riderCursor + limit) % #names end
    return sent
end

function Beacons.SendBeacon(force, channelOnly)
    if not IsOnlineDriver() then return false, "driver is offline" end
    local fields = Beacons.BuildBeacon()
    if not fields then return false, "no enabled portals" end
    local signature = table.concat(fields, "|")
    local changed = signature ~= lastBeaconSignature
    local now = Now()
    if not force and not changed and now - lastBeaconAt < NS.HeartbeatSeconds then return false, "beacon is still fresh" end
    if not force and changed and now - lastBeaconAt < 5 then return false, "beacon change is being coalesced" end

    -- Freshness advances only when a send is actually accepted by
    -- the client (delivery callback), never on enqueue: a refused
    -- beacon must stay stale so the next tick retries it.
    local function markFresh()
        lastBeaconSignature = signature
        lastBeaconAt = Now()
    end
    -- Decide rider delivery before the channel send: its delivery
    -- callback refreshes lastBeaconAt synchronously, which would
    -- otherwise make this check see a just-freshened beacon.
    local whisperDue = changed or now - lastBeaconAt >= NS.HeartbeatSeconds
    local channelOK = TransportMod.SendChannel(fields, "channel:D", markFresh)
    local whisperCount = 0
    if not channelOnly and whisperDue then
        whisperCount = SendToRiders(fields, 24, markFresh)
    end
    nextBeaconDue = Now() + NS.HeartbeatSeconds + math.random(0, NS.BeaconJitterSeconds)
    NS.Mod("UI.MainFrame"):RequestRefresh()
    return channelOK or whisperCount > 0, nil
end

-- X reason codes ride as additive field 4: RUNES when the rune
-- guard paused advertising, OFF when the driver stopped offering.
-- Unknown or absent reasons keep the 3-field packet, so old and new
-- clients interoperate without a protocol version bump.
local OFFLINE_REASONS = { RUNES = true, OFF = true }

function Beacons.SendOffline(reason)
    if TransportMod and TransportMod.CancelQueuedPrefix then TransportMod.CancelQueuedPrefix("channel:D") end
    local fields = { "X", ProtocolModVersion, UtilMod.FactionCode() }
    if type(reason) == "string" and OFFLINE_REASONS[reason] then fields[4] = reason end
    local channelOK = TransportMod.SendChannel(fields, "channel:X")
    local whisperCount = SendToRiders(fields, 24)
    lastBeaconSignature = nil
    lastOfflineAt = Now()
    return channelOK or whisperCount > 0
end

function Beacons.PingChannel(force)
    if not ChannelMod.OnNetwork() then return false end
    local now = Now()
    if not force and now - lastChannelQueryAt < ConstantsMod.Network.QueryQuiet then return false end
    lastChannelQueryAt = now
    local fields = { "Q", ProtocolModVersion, UtilMod.FactionCode() }
    return TransportMod.SendChannel(fields, "channel:Q")
end

function Beacons.HeardQuery(sender, fields, distribution)
    if fields[3] ~= UtilMod.FactionCode() then return end
    local now = Now()
    if distribution == "WHISPER" then
        local key = UtilMod.NameKey(sender) or string.lower(sender)
        riders[key] = { name = sender, address = sender, at = now }
        NS.State.riders = riders
        local last = lastQueryReplyAt[key] or -1000
        if now - last < queryQuiet then return end
        lastQueryReplyAt[key] = now
        local delay = 0.5 + math.random() * 2.5
        UtilMod.After(delay, function()
            -- Every MuberX client can confirm network presence. Only actual portal
            -- drivers additionally send a D service listing.
            if PresenceMod then PresenceMod.Announce(true, sender) end
            if IsOnlineDriver() then
                local beacon = Beacons.BuildBeacon()
                if beacon then TransportMod.SendWhisper(sender, beacon, "replyD:" .. key) end
            end
        end, "whisper query response")
        return
    end

    if distribution == "CHANNEL" and PresenceMod.IsEnabled() and
        now - (lastQueryReplyAt.channel or -1000) >= queryQuiet then
        lastQueryReplyAt.channel = now
        local delay = 0.5 + math.random() * 2.5
        UtilMod.After(delay, function()
            -- Every client answers a channel query with H. Only a Mage with an
            -- enabled, learned portal additionally answers with a D driver beacon.
            if PresenceMod.IsEnabled() then PresenceMod.Announce(true) end
            if IsOnlineDriver() then Beacons.SendBeacon(true, true) end
        end, "channel query response")
    end
end

-- A sender that says goodbye is leaving; forget it as a rider so no
-- further beacon whispers go to it. Keyed exactly like HeardQuery keys riders.
function Beacons.ForgetRider(sender)
    local key = UtilMod.NameKey(sender) or string.lower(sender)
    riders[key] = nil
end

function Beacons.OnChannelJoined()
    lastBeaconAt = 0
    Beacons.PingChannel(true)
    if IsOnlineDriver() then Beacons.SendBeacon(true, true) end
end

function Beacons.Tick()
    local now = Now()
    for key, entry in pairs(riders) do
        if now - (entry.at or 0) > riderKeep then riders[key] = nil end
    end
    if IsOnlineDriver() and now >= nextBeaconDue then
        Beacons.SendBeacon(false)
    end
    -- Purge per-rider query cooldowns to keep this table bounded.
    for key, at in pairs(lastQueryReplyAt) do
        if key ~= "channel" and now - at > ConstantsMod.Network.QueryCooldownPurge then lastQueryReplyAt[key] = nil end
    end
end

