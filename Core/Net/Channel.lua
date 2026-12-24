-- Net.Channel
-- MuberNet join, leave, slot ordering, instance pause and chat-filter
-- installation, split out of Core.Net.Transport (which owns the outbox).
-- Public state stays on the Transport table (channelID, joined,
-- disconnected, instancePaused, joinFails, warned, prefixRegistered,
-- filtersInstalled and its counters); Transport re-exports these
-- functions as a facade, and callers keep using Transport.*. Channel
-- reaches Transport lazily through NS.Modules because Transport
-- hard-depends on Channel, not the other way round.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local Channel = NS.Module("Core.Net.Channel", { "Core.Constants", "Core.Util" }, { "Core.Net.Transport", "Core.Net.Beacons", "Core.Net.Presence", "Core.Net.Discovery", "UI.MainFrame", "Services.PortalServices", "Core.Net.NotFound" })
NS.Net = NS.Net or {}
NS.Net.Channel = Channel
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")

local function T() return NS.Modules and NS.Modules["Core.Net.Transport"] end

local wasOn, waitSince, lastJoinTry = false, nil, -100
local joinFails = 0
local slotSwaps, moving = 0, false
local defaultChannels = {
    general = true, trade = true, services = true, lookingforgroup = true,
    localdefense = true, worlddefense = true, guildrecruitment = true,
    allgemeine = true, handel = true, dienste = true, suchegruppe = true,
    lokaleverteidigung = true, weltverteidigung = true, gildenrekrutierung = true,
}

local function Now()
    if type(GetTime) == "function" then
        local ok, value = pcall(GetTime)
        value = ok and UtilMod.Num(value, 0) or nil
        if value then return value end
    end
    return UtilMod.Now()
end

local function ResolveChannel()
    if type(GetChannelName) == "function" then
        local ok, id = pcall(GetChannelName, T().channelName)
        id = ok and UtilMod.Num(id, 1) or nil
        if id and id > 0 then return id end
    end
    local api = C_ChatInfo and C_ChatInfo.GetChannelInfoFromIdentifier
    if type(api) == "function" then
        local ok, info = pcall(api, T().channelName)
        if ok and type(info) == "table" then
            local id = UtilMod.Num(info.localID or info.channelID or info.id, 1)
            if id and id > 0 then return id end
        end
    end
    return nil
end


function Channel.ResolveChannel() return ResolveChannel() end

local function HideChannel()
    -- Hiding the channel mutates Blizzard chat frames, the same class as
    -- the slot swaps in KeepAfterGameChannels. Defer while in combat
    -- lockdown; the next CheckChannel after combat re-runs it anyway.
    if not UtilMod.CanMutateUI() then
        UtilMod.AfterCombat("hide-channel", HideChannel)
        return
    end
    for index = 1, tonumber(NUM_CHAT_WINDOWS) or 10 do
        local frame = _G["ChatFrame" .. index]
        if frame then
            if type(ChatFrame_RemoveChannel) == "function" then
                pcall(ChatFrame_RemoveChannel, frame, T().channelName)
            elseif type(ChatFrameUtil) == "table" and type(ChatFrameUtil.RemoveChannel) == "function" then
                pcall(ChatFrameUtil.RemoveChannel, frame, T().channelName)
            end
        end
    end
end

local function IsOurChannelName(name)
    if type(name) ~= "string" then return false end
    name = name:lower():gsub("^%d+%.%s*", "")
    return name == string.lower(T().channelName)
end

local function GetOtherChannels()
    local result = {}
    if type(GetChannelList) ~= "function" then return result end
    local values = { pcall(GetChannelList) }
    if not values[1] then return result end
    for index = 2, #values, 3 do
        local id = UtilMod.Num(values[index], 1)
        local name = values[index + 1]
        if id and id > 0 and type(name) == "string" and not IsOurChannelName(name) then
            local clean = name:lower():gsub("^%d+[%p%s]+", "")
            local base = clean:match("^([%a]+)")
            local isGame = base and defaultChannels[base] or false
            local shortcut = C_ChatInfo and C_ChatInfo.GetChannelShortcut
            if not isGame and type(shortcut) == "function" then
                local ok, value = pcall(shortcut, id)
                if ok and type(value) == "string" then isGame = defaultChannels[value:lower()] or false end
            end
            result[#result + 1] = { id = id, isGame = isGame }
        end
    end
    return result
end

local function JoinReady()
    if type(GetChannelList) ~= "function" then return true end
    for _, channel in ipairs(GetOtherChannels()) do
        if channel.isGame then waitSince = nil; return true end
    end
    waitSince = waitSince or Now()
    return Now() - waitSince >= 60
end

local function KeepAfterGameChannels()
    local swap = C_ChatInfo and C_ChatInfo.SwapChatChannelsByChannelIndex
    -- Chat-channel reordering changes protected chat state on some clients.
    -- Defer it while combat lockdown is active and try again on the next tick.
    if type(InCombatLockdown) == "function" then
        local ok, locked = pcall(InCombatLockdown)
        if ok and locked then return end
    end
    if type(swap) ~= "function" or slotSwaps >= 40 or moving then return end
    local ours = ResolveChannel()
    if not ours then return end
    moving = true
    for _ = 1, 10 do
        local lastGame, nextUp
        for _, channel in ipairs(GetOtherChannels()) do
            if channel.id > ours then
                if channel.isGame and (not lastGame or channel.id > lastGame) then lastGame = channel.id end
                if not nextUp or channel.id < nextUp then nextUp = channel.id end
            end
        end
        if not lastGame or not nextUp or slotSwaps >= 40 then break end
        slotSwaps = slotSwaps + 1
        pcall(swap, ours, nextUp)
        local moved = ResolveChannel()
        if moved ~= nextUp then break end
        ours = moved
    end
    moving = false
end

local function OnJoined()
    T().joined = true
    T().joinFails = 0
    T().warned = false
    NS.State.channelOthersAt = nil
    NS.Mod("Core.Net.Beacons").OnChannelJoined()
    NS.Mod("Core.Net.Presence").OnChannelJoined()
    NS.Mod("Core.Net.Discovery").OnChannelJoined()
    NS.Mod("UI.MainFrame"):RequestRefresh()
end

-- MUB-68: the auto-join switch lives in the settings root (schema 18).
-- Every automatic join attempt (the login refresh, the maintenance ticker
-- and the send-time retry below) asks this first; the explicit Reconnect
-- path - the Connect command - is the user asking for it now and never
-- goes through the gate. Missing or corrupt settings default to on, the
-- same coercion Database.Initialize applies.
function Channel.AutoJoinEnabled()
    local settings = MuberDB and MuberDB.settings
    return not settings or settings.autoJoin ~= false
end

function Channel.CheckChannel(tryJoin)
    local id = ResolveChannel()
    T().channelID = id
    if id then
        HideChannel()
        KeepAfterGameChannels()
        if not wasOn then
            wasOn = true
            T().joined = true
            joinFails = 0
            OnJoined()
        end
        return true
    end

    T().joined = false
    if wasOn then
        wasOn = false
        NS.Mod("UI.MainFrame"):RequestRefresh()
    end
    -- An explicit disconnect keeps the client off MuberNet until the
    -- user asks to re-join (Transport.Reconnect). Without this guard the
    -- 5s maintenance ticker's CheckChannel(true), and SendChannel's join
    -- retry, would silently re-join behind the user's back.
    if T().disconnected then return false end
    if not tryJoin or not JoinReady() then return false end
    local gap = joinFails >= 2 and 60 or 10
    if Now() - lastJoinTry < gap then return false end
    lastJoinTry = Now()

    local join = (type(JoinTemporaryChannel) == "function" and JoinTemporaryChannel) or
        (type(JoinChannelByName) == "function" and JoinChannelByName)
    if type(join) ~= "function" then
        T().lastError = "chat channel join API unavailable"
        return false
    end
    local ok, result = pcall(join, T().channelName)
    if not ok or result == false then
        joinFails = joinFails + 1
        T().joinFails = joinFails
        T().lastError = tostring(result)
        return false
    end
    UtilMod.After(3, function()
        if Channel.CheckChannel(false) then
            joinFails = 0
            T().joinFails = 0
        else
            joinFails = joinFails + 1
            T().joinFails = joinFails
            if joinFails >= 2 and not T().warned then
                T().warned = true
                UtilMod.Print("Couldn't join MuberNet. Whisper discovery remains available; channel visibility may be limited.")
            end
        end
    end, "channel join check")
    return true
end

function Channel.RefreshChannel()
    return Channel.CheckChannel(false) and T().channelID or nil
end

-- Leave MuberNet for real. Stopping only advertising and presence is not
-- enough: the client stays joined to the channel and the status indicator
-- keeps showing "Connected". The try-leave
-- covers both name shapes the client accepts (bare name and the "N. "
-- prefixed display name); the disconnected flag keeps CheckChannel from
-- re-joining until Transport.Reconnect() clears it.
function Channel.Disconnect()
    if type(LeaveChannelByName) == "function" then
        local names = { T().channelName }
        local ok, _, displayName = pcall(GetChannelName, T().channelName)
        if ok and type(displayName) == "string" and displayName ~= T().channelName then
            names[#names + 1] = displayName
        end
        for _, name in ipairs(names) do
            pcall(LeaveChannelByName, name)
            if not ResolveChannel() then break end
        end
    end
    T().disconnected = true
    T().joined = false
    T().channelID = nil
    wasOn = false
    if NS.State then
        NS.State.channelOthersAt = nil
    end
    NS.Mod("UI.MainFrame"):RequestRefresh()
end

function Channel.Reconnect()
    T().disconnected = false
    -- An explicit reconnect is not subject to the automatic retry throttle:
    -- the user asked for it now, so clear the join-fail gap and counter.
    lastJoinTry = -100
    joinFails = 0
    waitSince = nil
    T().joinFails = 0
    return Channel.CheckChannel(true)
end

-- The instance pause. Inside a party instance, raid or battleground
-- the portal service is meaningless and every packet is noise, so all
-- traffic is gated while the client stays joined to MuberNet. The flag is
-- runtime state: it never overwrites T().disconnected (manual) or
-- MuberDB.online (advertising), and resume only auto-rejoins when the user
-- has not manually disconnected. IsInInstance is type-checked because the
-- client may not expose it; unknown kinds do not pause, because the request
-- covers dungeons, raids and battlegrounds (party/raid/pvp) only.
local INSTANCE_PAUSE_KINDS = { party = true, raid = true, pvp = true }

function Channel.EvaluateInstancePause()
    local inInstance, kind
    if type(IsInInstance) == "function" then
        local ok, result, instanceKind = pcall(IsInInstance)
        if ok then inInstance, kind = result, instanceKind end
    end
    local shouldPause = inInstance == true and kind ~= nil and INSTANCE_PAUSE_KINDS[kind] == true
    if shouldPause == T().instancePaused then return end

    if shouldPause then
        T().instancePaused = true
        -- Drop anything already queued so it cannot leak out after the
        -- pause. table.remove, not the Remove helper: that local is declared
        -- below this function and would not be in its scope.
        T().ClearQueue()
    else
        T().instancePaused = false
        -- Resume: rejoin only when the user has not manually disconnected,
        -- re-announce, and re-broadcast the listing, which expired on peers
        -- (ListingTTL) while the pause was silent.
        if not T().disconnected then
            Channel.CheckChannel(T().AutoJoinEnabled())
        end
        NS.Mod("Core.Net.Presence").Announce(true)
        if MuberDB and MuberDB.online then
            NS.Mod("Services.PortalServices").BroadcastListing(true)
        end
        NS.Mod("UI.MainFrame"):RequestRefresh()
    end
end

function Channel.OnNetwork()
    return ResolveChannel() ~= nil
end

function Channel.IsOurChannelEvent(target, localID, channelName)
    local id = UtilMod.Num(localID, 1)
    if id and id > 0 and T().channelID then return id == T().channelID end
    if IsOurChannelName(channelName) then return true end
    local fromTarget = type(target) == "string" and target:match("^%d+[%.%s]+(.+)$")
    return IsOurChannelName(fromTarget)
end

-- Chat filter installation state. Each filter is tracked on its own so a
-- partial failure retries only the missing side on the next maintenance tick;
-- the counters feed the diagnostics report so a playtest can tell whether
-- suppression was ever installed at all.
local channelFilterInstalled = false
local systemFilterInstalled = false
-- Transport owns the public counters (filtersInstalled,
-- filterInstallAttempts, filterInstallFailures, lastFilterError);
-- InstallFilters below writes them through T().

-- The filter closures are created once and reused: the Forever registry
-- (ChatFrameUtil.AddMessageEventFilter) deduplicates by callback identity, so
-- a retry re-registers the same functions instead of stacking duplicates.
local function ChannelFilter(frame, event, text, author, language, channelString, target, flags, zoneID, channelIndex, channelBase)
    local ok, hide = pcall(function()
        if IsOurChannelName(channelString) or IsOurChannelName(channelBase) then return true end
        local id = UtilMod.Num(channelIndex, 1)
        return id and T().channelID and id == T().channelID or false
    end)
    return ok and hide == true or false
end
local function AddonNotFoundFilter(frame, event, message, ...)
    -- This callback is intentionally read-only: WoW may invoke a chat filter
    -- once per chat frame. Only suppress a line matching a recent Muber
    -- addon whisper; ordinary player-generated not-found messages stay visible.
    local ok, hide = pcall(function()
        local notFound = NS.Mod("Core.Net.NotFound")
        return notFound and type(notFound.ShouldSuppressNotFoundMessage) == "function" and
            notFound.ShouldSuppressNotFoundMessage(message) == true
    end)
    return ok and hide == true or false
end

function Channel.InstallFilters()
    if channelFilterInstalled and systemFilterInstalled then return true end
    T().filterInstallAttempts = T().filterInstallAttempts + 1
    local add = type(ChatFrame_AddMessageEventFilter) == "function" and ChatFrame_AddMessageEventFilter
    if not add and type(ChatFrameUtil) == "table" and type(ChatFrameUtil.AddMessageEventFilter) == "function" then
        add = ChatFrameUtil.AddMessageEventFilter
    end
    if type(add) ~= "function" then
        T().filterInstallFailures = T().filterInstallFailures + 1
        T().lastFilterError = "no ChatFrame_AddMessageEventFilter on this client"
        return false
    end
    local installed = true
    if not channelFilterInstalled then
        local ok, err = pcall(add, "CHAT_MSG_CHANNEL", ChannelFilter)
        if ok then
            channelFilterInstalled = true
        else
            installed = false
            T().filterInstallFailures = T().filterInstallFailures + 1
            T().lastFilterError = tostring(err)
        end
    end
    if not systemFilterInstalled then
        local ok, err = pcall(add, "CHAT_MSG_SYSTEM", AddonNotFoundFilter)
        if ok then
            systemFilterInstalled = true
        else
            installed = false
            T().filterInstallFailures = T().filterInstallFailures + 1
            T().lastFilterError = tostring(err)
        end
    end
    T().filtersInstalled = channelFilterInstalled and systemFilterInstalled
    return installed
end

function Channel.OnChannelEvent()
    -- While paused the client stays joined, so a zone event must
    -- not start join churn from inside an instance. Automatic joins
    -- gate on the auto-join switch like every other automatic
    -- attempt; explicit Reconnect is the ungated user path.
    if T().instancePaused then return end
    if not T().AutoJoinEnabled() then return end
    Channel.CheckChannel(true)
end
