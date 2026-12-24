-- Net.Transport
-- Muber adaptation of Wuber's transport behavior (GPL-3.0-only): one paced
-- outbox, channel/whisper routes, priority and coalescing, throttle retries,
-- chat-lock handling, and listen-only recovery. Muber uses its own MuberNet + MUBER.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local Transport = NS.Module("Core.Net.Transport", { "Core.Constants", "Core.Util", "Core.Protocol" }, { "Core.Net.Presence", "Core.Net.Discovery", "Core.Net.Beacons", "UI.MainFrame" })
local UtilMod = NS.Mod("Core.Util")
local ProtocolMod = NS.Mod("Core.Protocol")
local ConstantsMod = NS.Mod("Core.Constants")
Transport.channelName = ConstantsMod.NetworkChannel
Transport.channelID = nil
Transport.prefixRegistered = false
Transport.joined = false
Transport.disconnected = false
Transport.instancePaused = false
Transport.joinFails = 0
Transport.warned = false
Transport.sent = 0
Transport.sentByRoute = { CHANNEL = 0, WHISPER = 0 }
Transport.failed = 0
Transport.dropped = 0
Transport.hardFails = 0
Transport.cantSend = false
Transport.probeAt = 0
Transport.lastError = nil
Transport.lastResult = nil
Transport.lastRoute = nil
Transport.recentWhispers = {}
NS.Transport = Transport

local queue, tokens, lastRefill = {}, 4, nil
local flushPending, flushWake = false, 0
local QUEUE_MAX, RATE, BURST = 40, 1, 4
local CANT_SEND_PROBE = 300
local THROTTLED = { [3] = true, [8] = true }
local CHAT_LOCKED = 11
local holdUntil = 0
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

local function IsLocked()
    if Now() < holdUntil then return true end
    local api = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
    if type(api) == "function" then
        local ok, result = pcall(api)
        if ok then return result == true end
    end
    return false
end

local function RestrictionFlag()
    local api = C_ChatInfo and C_ChatInfo.AreOutgoingAddonChatMessagesRestricted
    if type(api) ~= "function" then return nil end
    local ok, result = pcall(api)
    if ok then return not not result end
    return nil
end
Transport.RestrictionFlag = RestrictionFlag

local function ResolveChannel()
    if type(GetChannelName) == "function" then
        local ok, id = pcall(GetChannelName, Transport.channelName)
        id = ok and UtilMod.Num(id, 1) or nil
        if id and id > 0 then return id end
    end
    local api = C_ChatInfo and C_ChatInfo.GetChannelInfoFromIdentifier
    if type(api) == "function" then
        local ok, info = pcall(api, Transport.channelName)
        if ok and type(info) == "table" then
            local id = UtilMod.Num(info.localID or info.channelID or info.id, 1)
            if id and id > 0 then return id end
        end
    end
    return nil
end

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
                pcall(ChatFrame_RemoveChannel, frame, Transport.channelName)
            elseif type(ChatFrameUtil) == "table" and type(ChatFrameUtil.RemoveChannel) == "function" then
                pcall(ChatFrameUtil.RemoveChannel, frame, Transport.channelName)
            end
        end
    end
end

local function IsOurChannelName(name)
    if type(name) ~= "string" then return false end
    name = name:lower():gsub("^%d+%.%s*", "")
    return name == string.lower(Transport.channelName)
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
    Transport.joined = true
    Transport.joinFails = 0
    Transport.warned = false
    NS.State.channelOthersAt = nil
    NS.Mod("Core.Net.Beacons").OnChannelJoined()
    NS.Mod("Core.Net.Presence").OnChannelJoined()
    NS.Mod("Core.Net.Discovery").OnChannelJoined()
    NS.Mod("UI.MainFrame"):Refresh()
end

-- MUB-68: the auto-join switch lives in the settings root (schema 18).
-- Every automatic join attempt (the login refresh, the maintenance ticker
-- and the send-time retry below) asks this first; the explicit Reconnect
-- path - the Connect command - is the user asking for it now and never
-- goes through the gate. Missing or corrupt settings default to on, the
-- same coercion Database.Initialize applies.
function Transport.AutoJoinEnabled()
    local settings = MuberDB and MuberDB.settings
    return not settings or settings.autoJoin ~= false
end

function Transport.CheckChannel(tryJoin)
    local id = ResolveChannel()
    Transport.channelID = id
    if id then
        HideChannel()
        KeepAfterGameChannels()
        if not wasOn then
            wasOn = true
            Transport.joined = true
            joinFails = 0
            OnJoined()
        end
        return true
    end

    Transport.joined = false
    if wasOn then
        wasOn = false
        NS.Mod("UI.MainFrame"):Refresh()
    end
    -- An explicit disconnect keeps the client off MuberNet until the
    -- user asks to re-join (Transport.Reconnect). Without this guard the
    -- 5s maintenance ticker's CheckChannel(true), and SendChannel's join
    -- retry, would silently re-join behind the user's back.
    if Transport.disconnected then return false end
    if not tryJoin or not JoinReady() then return false end
    local gap = joinFails >= 2 and 60 or 10
    if Now() - lastJoinTry < gap then return false end
    lastJoinTry = Now()

    local join = (type(JoinTemporaryChannel) == "function" and JoinTemporaryChannel) or
        (type(JoinChannelByName) == "function" and JoinChannelByName)
    if type(join) ~= "function" then
        Transport.lastError = "chat channel join API unavailable"
        return false
    end
    local ok, result = pcall(join, Transport.channelName)
    if not ok or result == false then
        joinFails = joinFails + 1
        Transport.joinFails = joinFails
        Transport.lastError = tostring(result)
        return false
    end
    UtilMod.After(3, function()
        if Transport.CheckChannel(false) then
            joinFails = 0
            Transport.joinFails = 0
        else
            joinFails = joinFails + 1
            Transport.joinFails = joinFails
            if joinFails >= 2 and not Transport.warned then
                Transport.warned = true
                UtilMod.Print("Couldn't join MuberNet. Whisper discovery remains available; channel visibility may be limited.")
            end
        end
    end, "channel join check")
    return true
end

function Transport.RefreshChannel()
    return Transport.CheckChannel(false) and Transport.channelID or nil
end

-- Leave MuberNet for real. Stopping only advertising and presence is not
-- enough: the client stays joined to the channel and the status indicator
-- keeps showing "Connected". The try-leave
-- covers both name shapes the client accepts (bare name and the "N. "
-- prefixed display name); the disconnected flag keeps CheckChannel from
-- re-joining until Transport.Reconnect() clears it.
function Transport.Disconnect()
    if type(LeaveChannelByName) == "function" then
        local names = { Transport.channelName }
        local ok, _, displayName = pcall(GetChannelName, Transport.channelName)
        if ok and type(displayName) == "string" and displayName ~= Transport.channelName then
            names[#names + 1] = displayName
        end
        for _, name in ipairs(names) do
            pcall(LeaveChannelByName, name)
            if not ResolveChannel() then break end
        end
    end
    Transport.disconnected = true
    Transport.joined = false
    Transport.channelID = nil
    wasOn = false
    if NS.State then
        NS.State.channelOthersAt = nil
    end
    NS.Mod("UI.MainFrame"):Refresh()
end

function Transport.Reconnect()
    Transport.disconnected = false
    -- An explicit reconnect is not subject to the automatic retry throttle:
    -- the user asked for it now, so clear the join-fail gap and counter.
    lastJoinTry = -100
    joinFails = 0
    waitSince = nil
    Transport.joinFails = 0
    return Transport.CheckChannel(true)
end

-- The instance pause. Inside a party instance, raid or battleground
-- the portal service is meaningless and every packet is noise, so all
-- traffic is gated while the client stays joined to MuberNet. The flag is
-- runtime state: it never overwrites Transport.disconnected (manual) or
-- MuberDB.online (advertising), and resume only auto-rejoins when the user
-- has not manually disconnected. IsInInstance is type-checked because the
-- client may not expose it; unknown kinds do not pause, because the request
-- covers dungeons, raids and battlegrounds (party/raid/pvp) only.
local INSTANCE_PAUSE_KINDS = { party = true, raid = true, pvp = true }

function Transport.EvaluateInstancePause()
    local inInstance, kind
    if type(IsInInstance) == "function" then
        local ok, result, instanceKind = pcall(IsInInstance)
        if ok then inInstance, kind = result, instanceKind end
    end
    local shouldPause = inInstance == true and kind ~= nil and INSTANCE_PAUSE_KINDS[kind] == true
    if shouldPause == Transport.instancePaused then return end

    if shouldPause then
        Transport.instancePaused = true
        -- Drop anything already queued so it cannot leak out after the
        -- pause. table.remove, not the Remove helper: that local is declared
        -- below this function and would not be in its scope.
        for index = #queue, 1, -1 do table.remove(queue, index) end
    else
        Transport.instancePaused = false
        -- Resume: rejoin only when the user has not manually disconnected,
        -- re-announce, and re-broadcast the listing, which expired on peers
        -- (ListingTTL) while the pause was silent.
        if not Transport.disconnected then
            Transport.CheckChannel(Transport.AutoJoinEnabled())
        end
        NS.Mod("Core.Net.Presence").Announce(true)
        if MuberDB and MuberDB.online then
            NS.Mod("Services.PortalServices").BroadcastListing(true)
        end
        NS.Mod("UI.MainFrame"):Refresh()
    end
end

function Transport.OnNetwork()
    return ResolveChannel() ~= nil
end

function Transport.RegisterPrefix()
    local api = C_ChatInfo and C_ChatInfo.RegisterAddonMessagePrefix
    if type(api) ~= "function" then
        UtilMod.Print("This client does not expose RegisterAddonMessagePrefix.")
        return false
    end
    local ok, result = pcall(api, ConstantsMod.AddonMessagePrefix)
    if not ok then
        UtilMod.Print("Could not register Muber's addon prefix: " .. tostring(result))
        return false
    end
    local enum = Enum and Enum.RegisterAddonMessagePrefixResult
    local success = enum and enum.Success or 0
    if result ~= nil and result ~= true and result ~= success then
        local check = C_ChatInfo and C_ChatInfo.IsAddonMessagePrefixRegistered
        local already = false
        if type(check) == "function" then
            local checkOK, value = pcall(check, ConstantsMod.AddonMessagePrefix)
            already = checkOK and value == true
        end
        if not already then
            UtilMod.Print("Muber couldn't register its addon-message prefix (" .. tostring(result) .. ").")
            return false
        end
    end
    Transport.prefixRegistered = true
    return true
end

-- Sliding window of unhandled send failures: a lifetime counter
-- would trip listen-only after any three failures spread over a
-- whole session, including unrelated ones. Only failures inside
-- the last 60 seconds count toward the trip.
local hardFailAt = {}
local HARD_FAIL_WINDOW = 60

local function HardFailure(reason, code)
    Transport.failed = Transport.failed + 1
    Transport.lastError = reason
    -- These are route errors, not proof that this account is unable to send.
    -- Result 12 (TargetOffline) is a per-target result, like 5 and 7.
    if code == 5 or code == 7 or code == 12 then return end
    local now = Now()
    local windowed = {}
    for _, at in ipairs(hardFailAt) do
        if now - at <= HARD_FAIL_WINDOW then windowed[#windowed + 1] = at end
    end
    windowed[#windowed + 1] = now
    hardFailAt = windowed
    Transport.hardFails = #hardFailAt
    if Transport.cantSend or #hardFailAt < 3 then return end
    Transport.cantSend = true
    Transport.probeAt = now + CANT_SEND_PROBE
    if not Transport.warnedCantSend then
        Transport.warnedCantSend = true
        UtilMod.Print("Addon messages are currently failing. Muber will keep listening and retry after its probe interval.")
    end
end

-- Whisper-attempt stamps and their sweep use UtilMod.Now() (Unix
-- epoch, time()), NOT the module-local Now() (GetTime(), seconds since boot).
-- Discovery reads these entries with UtilMod.Now() to correlate not-found
-- lines, so the stamp and the reader must share one clock origin; mixing
-- GetTime and time() differs by ~1.8e9 seconds and makes every comparison
-- stale. The rest of Transport keeps GetTime() for internal pacing (holdUntil,
-- token refill, probe timers), which never crosses a module boundary.
local function RememberWhisperAttempt(target)
    local key = UtilMod.NameKey(target)
    if not key then return end
    local now = UtilMod.Now()
    Transport.recentWhispers[key] = { address = target, at = now }
    local count, oldestKey, oldestAt = 0, nil, nil
    for entryKey, entry in pairs(Transport.recentWhispers) do
        if now - (entry.at or 0) > ConstantsMod.Network.WhisperNotFoundWindow then
            Transport.recentWhispers[entryKey] = nil
        else
            count = count + 1
            if not oldestAt or (entry.at or 0) < oldestAt then oldestKey, oldestAt = entryKey, entry.at end
        end
    end
    if count > ConstantsMod.Network.WhisperRecentCap and oldestKey then
        Transport.recentWhispers[oldestKey] = nil
    end
end

local function PackResults(...)
    return { n = select("#", ...), ... }
end

local function SendRaw(distribution, target, payload)
    local api = C_ChatInfo and C_ChatInfo.SendAddonMessage
    if type(api) ~= "function" then
        HardFailure("SendAddonMessage unavailable")
        return true, "SendAddonMessage unavailable" -- terminal, not a transient queue retry
    end
    if not Transport.prefixRegistered then
        HardFailure("Muber prefix is not registered")
        return true, "Muber prefix is not registered"
    end
    if IsLocked() then
        holdUntil = math.max(holdUntil, Now() + 2)
        return false, "chat is locked", true
    end

    local result = PackResults(pcall(api, ConstantsMod.AddonMessagePrefix, payload, distribution, target))
    if not result[1] then
        HardFailure(tostring(result[2]))
        return true, tostring(result[2])
    end
    local value = result[result.n] -- Client return arity differs; preserve nils and read the last slot.
    Transport.lastResult = tostring(value)
    Transport.lastRoute = distribution

    if value == CHAT_LOCKED then
        holdUntil = Now() + 2
        return false, "chat messaging lockdown", true
    end
    if type(value) == "number" and THROTTLED[value] then
        return false, "addon message throttled (" .. tostring(value) .. ")", true
    end

    -- On current Wuber, false is not accepted: it is recorded as a send failure.
    -- Nil/true/0 are the accepted results on Forever-compatible client builds.
    if value == nil or value == true or value == 0 then
        -- The whisper stamp correlates not-found lines for whispers the
        -- client accepted; stamp only now, never before the send call.
        if distribution == "WHISPER" then RememberWhisperAttempt(target) end
        Transport.sent = Transport.sent + 1
        Transport.sentByRoute[distribution] = (Transport.sentByRoute[distribution] or 0) + 1
        hardFailAt = {}
        Transport.hardFails = 0
        Transport.lastError = nil
        if Transport.cantSend then
            Transport.cantSend = false
            Transport.warnedCantSend = false
            UtilMod.Print("Addon messaging is working again; Muber has left listen-only mode.")
        end
        return true, "accepted"
    end

    HardFailure("SendAddonMessage returned " .. tostring(value), type(value) == "number" and value or nil)
    return true, "SendAddonMessage returned " .. tostring(value)
end

local function Priority(distribution, kind)
    if distribution == "WHISPER" then
        if kind == "R" or kind == "A" or kind == "N" then return 1 end
        if kind == "D" or kind == "X" or kind == "Q" or kind == "K" or kind == "H" or kind == "G" then return 2 end
        return 1
    end
    if kind == "D" or kind == "X" or kind == "H" or kind == "G" then return 2 end
    return 3
end

local function Refill()
    local now = Now()
    if not lastRefill then lastRefill = now end
    if now > lastRefill then
        tokens = math.min(BURST, tokens + (now - lastRefill) * RATE)
    end
    lastRefill = now
end

local function Remove(index)
    return table.remove(queue, index)
end

local function Schedule(wait)
    if flushPending then
        if Now() + wait >= flushWake - 0.05 then return end
    end
    flushPending = true
    flushWake = Now() + wait
    local mine = flushWake
    local function run()
        if flushWake == mine then flushPending = false end
        Transport.FlushQueue()
    end
    UtilMod.After(math.max(0.1, wait), run, "outbox flush")
end

local function Transmit(item)
    local target = item.target
    if item.distribution == "CHANNEL" then
        Transport.CheckChannel(false)
        target = ResolveChannel() -- channel number may change between enqueue and send
        if not target then
            Transport.dropped = Transport.dropped + 1
            return true, "not joined to MuberNet"
        end
    end
    return SendRaw(item.distribution, target, item.payload)
end

function Transport.FlushQueue()
    Refill()
    if #queue == 0 then return end
    if IsLocked() then Schedule(math.max(1, holdUntil - Now())); return end
    while #queue > 0 and tokens >= 1 do
        local item = queue[1]
        local done, reason, retry = Transmit(item)
        if not done then
            item.tries = (item.tries or 0) + 1
            if item.tries >= 10 then
                Remove(1)
                Transport.dropped = Transport.dropped + 1
                Transport.lastError = reason
            else
                Schedule(math.max(1, item.tries * 0.3))
                return
            end
        else
            local onDone = item.onDone
            Remove(1)
            tokens = tokens - 1
            if not retry and reason then Transport.lastError = reason end
            -- Delivery callbacks advance state only on an accepted send,
            -- never on a terminal hard failure or a queue retry.
            if reason == "accepted" and type(onDone) == "function" then pcall(onDone) end
        end
        if Transport.cantSend then
            -- Keep listening; drop only priority 3 background traffic
            -- until the next probe window. Priority 1 bookings and
            -- priority 2 presence/beacons stay queued.
            for i = #queue, 1, -1 do
                if queue[i].priority >= 3 then Remove(i) end
            end
            return
        end
    end
    if #queue > 0 then
        Refill()
        Schedule(math.max(0.1, (1 - tokens) / RATE))
    end
end

local function Enqueue(distribution, target, payload, key, kind, onDone)
    -- The instance pause gates the single send chokepoint, so no
    -- route (channel or whisper) can transmit while paused.
    if Transport.instancePaused then return false, "paused inside an instance" end
    if type(payload) ~= "string" or #payload > ConstantsMod.MaxAddonMessageLength then return false, "invalid message" end
    if distribution ~= "CHANNEL" and distribution ~= "WHISPER" then return false, "unsupported route" end
    if distribution == "WHISPER" and (type(target) ~= "string" or target == "") then return false, "missing whisper target" end
    if Transport.cantSend and Now() < (Transport.probeAt or 0) then
        return false, "listen-only; next addon-message probe is not due"
    end

    if key then
        for _, queued in ipairs(queue) do
            if queued.key == key and queued.distribution == distribution and queued.target == target then
                queued.payload = payload
                queued.kind = kind
                if type(onDone) == "function" then queued.onDone = onDone end
                return true
            end
        end
    end
    if #queue >= QUEUE_MAX then
        -- Drop the lowest-priority tail item, never a higher-priority booking packet.
        local worstIndex, worstPriority
        for index = #queue, 1, -1 do
            local p = queue[index].priority
            if not worstPriority or p > worstPriority then worstIndex, worstPriority = index, p end
        end
        local newPriority = Priority(distribution, kind)
        if not worstIndex or newPriority >= worstPriority then
            Transport.dropped = Transport.dropped + 1
            return false, "outgoing queue full"
        end
        Remove(worstIndex)
        Transport.dropped = Transport.dropped + 1
    end

    -- probeAt is set only when listen-only trips (HardFailure); an
    -- enqueue attempt must not push the probe out.
    local item = {
        distribution = distribution, target = target, payload = payload, key = key,
        kind = kind, priority = Priority(distribution, kind), tries = 0, onDone = onDone,
    }
    local insertAt = #queue + 1
    for index = 1, #queue do
        if queue[index].priority > item.priority then insertAt = index; break end
    end
    table.insert(queue, insertAt, item)
    Transport.FlushQueue()
    return true
end

function Transport.SendChannel(fields, key, onDone)
    local payload, reason = ProtocolMod.Pack(fields)
    if not payload then return false, reason end
    if not ResolveChannel() then Transport.CheckChannel(Transport.AutoJoinEnabled()) end
    if not ResolveChannel() then return false, "not joined to MuberNet" end
    return Enqueue("CHANNEL", nil, payload, key, fields[1], onDone)
end

function Transport.SendWhisper(target, fields, key, onDone)
    local payload, reason = ProtocolMod.Pack(fields)
    if not payload then return false, reason end
    return Enqueue("WHISPER", target, payload, key, fields[1], onDone)
end

function Transport.CancelQueuedPrefix(prefix)
    if type(prefix) ~= "string" then return 0 end
    local removed = 0
    for index = #queue, 1, -1 do
        local item = queue[index]
        if type(item.key) == "string" and item.key:sub(1, #prefix) == prefix then
            Remove(index); removed = removed + 1
        end
    end
    return removed
end

function Transport.QueueLength()
    return #queue
end

function Transport.StatusText()
    -- Pure read: the Settings refresh must not re-run the channel
    -- sweep (HideChannel mutates Blizzard chat frames). The 5-second
    -- maintenance ticker and channel events drive CheckChannel.
    local state = Transport.cantSend and "LISTEN-ONLY" or "sending enabled"
    return string.format("%s: %s (#%s), %s; outbox %d", Transport.channelName,
        Transport.channelID and "joined" or "not joined", tostring(Transport.channelID or "-"), state, #queue)
end

function Transport.DebugText()
    -- Pure read, like StatusText: diagnostics never join or hide.
    return string.format("channel=%s id=%s joined=%s prefix=%s restrictionFlag=%s sent=%d(channel=%d whisper=%d) failed=%d dropped=%d hardFails=%d listenOnly=%s probeIn=%d queue=%d lastResult=%s lastRoute=%s lastError=%s",
        tostring(Transport.channelName), tostring(Transport.channelID), tostring(Transport.joined),
        tostring(Transport.prefixRegistered), tostring(RestrictionFlag()), Transport.sent,
        Transport.sentByRoute.CHANNEL or 0, Transport.sentByRoute.WHISPER or 0,
        Transport.failed, Transport.dropped, Transport.hardFails, tostring(Transport.cantSend),
        math.max(0, math.floor((Transport.probeAt or 0) - Now())), #queue,
        tostring(Transport.lastResult), tostring(Transport.lastRoute), tostring(Transport.lastError))
end

function Transport.IsOurChannelEvent(target, localID, channelName)
    local id = UtilMod.Num(localID, 1)
    if id and id > 0 and Transport.channelID then return id == Transport.channelID end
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
Transport.filtersInstalled = false
Transport.filterInstallAttempts = 0
Transport.filterInstallFailures = 0
Transport.lastFilterError = nil

-- The filter closures are created once and reused: the Forever registry
-- (ChatFrameUtil.AddMessageEventFilter) deduplicates by callback identity, so
-- a retry re-registers the same functions instead of stacking duplicates.
local function ChannelFilter(frame, event, text, author, language, channelString, target, flags, zoneID, channelIndex, channelBase)
    local ok, hide = pcall(function()
        if IsOurChannelName(channelString) or IsOurChannelName(channelBase) then return true end
        local id = UtilMod.Num(channelIndex, 1)
        return id and Transport.channelID and id == Transport.channelID or false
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

function Transport.InstallFilters()
    if channelFilterInstalled and systemFilterInstalled then return true end
    Transport.filterInstallAttempts = Transport.filterInstallAttempts + 1
    local add = type(ChatFrame_AddMessageEventFilter) == "function" and ChatFrame_AddMessageEventFilter
    if not add and type(ChatFrameUtil) == "table" and type(ChatFrameUtil.AddMessageEventFilter) == "function" then
        add = ChatFrameUtil.AddMessageEventFilter
    end
    if type(add) ~= "function" then
        Transport.filterInstallFailures = Transport.filterInstallFailures + 1
        Transport.lastFilterError = "no ChatFrame_AddMessageEventFilter on this client"
        return false
    end
    local installed = true
    if not channelFilterInstalled then
        local ok, err = pcall(add, "CHAT_MSG_CHANNEL", ChannelFilter)
        if ok then
            channelFilterInstalled = true
        else
            installed = false
            Transport.filterInstallFailures = Transport.filterInstallFailures + 1
            Transport.lastFilterError = tostring(err)
        end
    end
    if not systemFilterInstalled then
        local ok, err = pcall(add, "CHAT_MSG_SYSTEM", AddonNotFoundFilter)
        if ok then
            systemFilterInstalled = true
        else
            installed = false
            Transport.filterInstallFailures = Transport.filterInstallFailures + 1
            Transport.lastFilterError = tostring(err)
        end
    end
    Transport.filtersInstalled = channelFilterInstalled and systemFilterInstalled
    return installed
end

function Transport.OnChannelEvent()
    -- While paused the client stays joined, so a zone event must
    -- not start join churn from inside an instance. Automatic joins
    -- gate on the auto-join switch like every other automatic
    -- attempt; explicit Reconnect is the ungated user path.
    if Transport.instancePaused then return end
    if not Transport.AutoJoinEnabled() then return end
    Transport.CheckChannel(true)
end
