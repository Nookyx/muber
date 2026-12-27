-- Net.Transport
-- Muber adaptation of Wuber's transport behavior (GPL-3.0-only): one paced
-- outbox, channel/whisper routes, priority and coalescing, throttle retries,
-- chat-lock handling, and listen-only recovery. Muber uses its own MuberNet + MUBER.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local Transport = NS.Module("Core.Net.Transport", { "Core.Constants", "Core.Util", "Core.Protocol", "Core.Net.Channel" }, { "Core.Net.Presence", "Core.Net.Discovery", "Core.Net.Beacons", "UI.MainFrame" })
local UtilMod = NS.Mod("Core.Util")
local ProtocolMod = NS.Mod("Core.Protocol")
local ConstantsMod = NS.Mod("Core.Constants")
local ChannelMod = NS.Mod("Core.Net.Channel")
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
Transport.filtersInstalled = false
Transport.filterInstallAttempts = 0
Transport.filterInstallFailures = 0
Transport.lastFilterError = nil
NS.Transport = Transport

-- Channel ownership lives in Core.Net.Channel (join, leave, slot
-- ordering, instance pause, filters); Transport re-exports its
-- public surface so existing callers keep using Transport.*.
Transport.AutoJoinEnabled = function() return ChannelMod.AutoJoinEnabled() end
Transport.CheckChannel = function(tryJoin) return ChannelMod.CheckChannel(tryJoin) end
Transport.RefreshChannel = function() return ChannelMod.RefreshChannel() end
Transport.Disconnect = function() return ChannelMod.Disconnect() end
Transport.Reconnect = function() return ChannelMod.Reconnect() end
Transport.EvaluateInstancePause = function() return ChannelMod.EvaluateInstancePause() end
Transport.OnNetwork = function() return ChannelMod.OnNetwork() end
Transport.IsOurChannelEvent = function(...) return ChannelMod.IsOurChannelEvent(...) end
Transport.InstallFilters = function() return ChannelMod.InstallFilters() end
Transport.OnChannelEvent = function() return ChannelMod.OnChannelEvent() end

local queue, tokens, lastRefill = {}, 4, nil

-- Drop every queued item. Channel calls this on instance pause;
-- the queue itself stays Transport-local.
function Transport.ClearQueue() queue = {} end
local flushPending, flushWake = false, 0
local QUEUE_MAX, RATE, BURST = 40, 1, 4
local CANT_SEND_PROBE = 300
local THROTTLED = { [3] = true, [8] = true }
local CHAT_LOCKED = 11
local holdUntil = 0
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

    -- Result 12 is per-target: name it distinctly so callers can
    -- tell an unreachable target apart from a broken route.
    if value == 12 then
        HardFailure("Target offline", 12)
        return true, "target offline"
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
        target = ChannelMod.ResolveChannel() -- channel number may change between enqueue and send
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
            -- never on a terminal hard failure or a queue retry. A
            -- terminal failure notifies onFail instead, so a caller
            -- can distinguish "target offline" from a broken route.
            if reason == "accepted" then
                if type(onDone) == "function" then pcall(onDone) end
            elseif type(item.onFail) == "function" then
                pcall(item.onFail, reason)
            end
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

local function Enqueue(distribution, target, payload, key, kind, onDone, onFail)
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
                if type(onFail) == "function" then queued.onFail = onFail end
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
        kind = kind, priority = Priority(distribution, kind), tries = 0, onDone = onDone, onFail = onFail,
    }
    local insertAt = #queue + 1
    for index = 1, #queue do
        if queue[index].priority > item.priority then insertAt = index; break end
    end
    table.insert(queue, insertAt, item)
    Transport.FlushQueue()
    return true
end

function Transport.SendChannel(fields, key, onDone, onFail)
    local payload, reason = ProtocolMod.Pack(fields)
    if not payload then return false, reason end
    if not ChannelMod.ResolveChannel() then Transport.CheckChannel(Transport.AutoJoinEnabled()) end
    if not ChannelMod.ResolveChannel() then return false, "not joined to MuberNet" end
    return Enqueue("CHANNEL", nil, payload, key, fields[1], onDone, onFail)
end

function Transport.SendWhisper(target, fields, key, onDone, onFail)
    local payload, reason = ProtocolMod.Pack(fields)
    if not payload then return false, reason end
    return Enqueue("WHISPER", target, payload, key, fields[1], onDone, onFail)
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

