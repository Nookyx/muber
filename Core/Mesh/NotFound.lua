-- Core.Mesh.NotFound
-- Not-found correlation, chat-filter suppression and system-line diagnostics.
-- A not-found line the client prints after a MuberX probe whisper is the only
-- reliable signal that a probe target no longer exists: correlate it against
-- the recent-whisper window, suppress the display duplicate and mark the
-- target offline. Secret-value system lines that Blizzard's filter wrapper can
-- never hide are counted here so /muberx debug can tell them apart.
local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

local NotFound = NS.Module("Core.Mesh.NotFound", { "Core.Constants", "Core.Util", "Core.Mesh.Transport", "Core.Mesh.Discovery" }, { "Services.Bookings" })
NS.Mesh = NS.Mesh or {}
NS.Mesh.NotFound = NotFound
local UtilMod = NS.Mod("Core.Util")
local TransportMod = NS.Mod("Core.Mesh.Transport")
local ConstantsMod = NS.Mod("Core.Constants")
local DiscoveryMod = NS.Mod("Core.Mesh.Discovery")

local function Now() return UtilMod.Now() end
local function Key(name) return UtilMod.NameKey(name) or "" end

-- When the last probe whisper was sent, and the streak of
-- not-found-shaped lines that matched no recent whisper while probes were
-- flowing. The streak trips the suspect flag (NS.State.notFoundSuspectUntil);
-- both reset when a line correlates or the flow window closes.
-- Sentinel: no probe sent yet, so no flow window is open (0 would be inside
-- the window for a client whose clock has not advanced far).
local lastProbeAt = -math.huge
local suspectStreak = 0
NotFound.suppressedNotFound = {}

-- Core.Mesh.Discovery calls this when a probe whisper actually left, so the flow
-- window above opens on a sent probe and not on a gated one.
function NotFound.ProbeSent(at)
    lastProbeAt = at
end

-- The server may wrap the missing name in ASCII quotes, in UTF-8 curly quotes
-- (U+2018/U+2019/U+201C/U+201D) or in none at all. Field data showed
-- plain, prefix-matching lines that still failed correlation, so the extractor
-- must not depend on one quote style. Read the text between the known prefix
-- and suffix, then trim quote characters from both ends. Trimming matches
-- whole UTF-8 sequences, so apostrophes and dashes inside the name survive.
local NOT_FOUND_QUOTES = {
    "\226\128\152", -- U+2018 left single quote
    "\226\128\153", -- U+2019 right single quote
    "\226\128\156", -- U+201C left double quote
    "\226\128\157", -- U+201D right double quote
}

local function ExtractNotFoundName(message)
    local inner = message:match("[Nn]o player named (.-) is currently playing%.?")
    if not inner then return nil end
    local changed = true
    while changed do
        changed = false
        for _, quote in ipairs(NOT_FOUND_QUOTES) do
            if inner:sub(1, #quote) == quote then
                inner = inner:sub(#quote + 1)
                changed = true
            end
            if #inner >= #quote and inner:sub(-#quote) == quote then
                inner = inner:sub(1, #inner - #quote)
                changed = true
            end
        end
    end
    inner = inner:gsub("^['\"]+", ""):gsub("['\"]+$", "")
    if inner == "" then return nil end
    return inner
end

local function ExpectedNotFound(address)
    if type(ERR_CHAT_PLAYER_NOT_FOUND_S) ~= "string" then return nil end
    local ok, result = pcall(string.format, ERR_CHAT_PLAYER_NOT_FOUND_S, address)
    return ok and result or nil
end

function NotFound.MatchRecentNotFound(message)
    message = UtilMod.Str(message, 500)
    if not message or not TransportMod or type(TransportMod.recentWhispers) ~= "table" then return nil end
    local now = Now()
    local extracted = ExtractNotFoundName(message)
    local extractedKey = extracted and Key(extracted) or nil
    for key, attempt in pairs(TransportMod.recentWhispers) do
        if now - (attempt.at or 0) <= ConstantsMod.Network.WhisperNotFoundWindow then
            local expected = ExpectedNotFound(attempt.address)
            if (expected and message == expected) or (extractedKey and extractedKey == key) then
                return key, attempt
            end
        end
    end
    return nil
end

-- Chat-frame filters can run before or after this addon's CHAT_MSG_SYSTEM handler.
-- Keep a short exact-message receipt so both event orders can hide the same line.
function NotFound.ShouldSuppressNotFoundMessage(message)
    message = UtilMod.Str(message, 500)
    if not message then return false end
    local now = Now()
    local expiresAt = NotFound.suppressedNotFound[message]
    if expiresAt and expiresAt >= now then return true end
    local key = NotFound.MatchRecentNotFound(message)
    return key ~= nil
end

-- Record what CHAT_MSG_SYSTEM actually delivers: a count
-- of every line plus a ring buffer with each line's issecretvalue verdict
-- and, when plain, a short excerpt. Never store a secret value itself
-- (secret-values rule): only the verdict is kept.
local SYSTEM_LINE_LOG_MAX = 12

local function RecordSystemLine(message, verdict)
    local log = NS.State and NS.State.systemLineLog
    if type(log) ~= "table" then
        log = {}
        if NS.State then NS.State.systemLineLog = log end
    end
    local line = { at = Now(), verdict = verdict }
    if verdict == "secret" then
        line.text = "<secret>"
    elseif verdict == "plain" then
        line.text = UtilMod.Str(message, 60) or "<non-string>"
    else
        line.text = "<secret-check-failed>"
    end
    log[#log + 1] = line
    while #log > SYSTEM_LINE_LOG_MAX do table.remove(log, 1) end
end

function NotFound.OnSystemMessage(message)
    -- The client can deliver chat lines as secret values (combat/taint rules);
    -- string matching and tostring would error on those. Count them instead so
    -- a playtest can tell whether a leaked not-found line arrived unreadable.
    local verdict = "unknown"
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, message)
        if ok then verdict = secret == true and "secret" or "plain" end
    else
        verdict = "plain"
    end
    if NS.State then
        NS.State.systemMessagesSeen = (NS.State.systemMessagesSeen or 0) + 1
        RecordSystemLine(message, verdict)
    end
    if verdict == "secret" then
        if NS.State then NS.State.secretSystemMessages = (NS.State.secretSystemMessages or 0) + 1 end
        -- A secret system line right after a
        -- MuberX whisper is a suspected (unreadable) not-found response.
        -- Blizzard's filter wrapper skips callbacks on secret arguments
        -- (canaccessvalue gate, ChatFrameFilters.lua ApplyFilter), so such
        -- a line can never be hidden addon-side and MarkOffline never runs
        -- for the peer, which then keeps being re-probed. Correlate
        -- against the whisper window so /muberx debug can tell suspected
        -- not-found responses apart from unrelated secret lines.
        if NS.State and TransportMod and type(TransportMod.recentWhispers) == "table" then
            local now = Now()
            for _, attempt in pairs(TransportMod.recentWhispers) do
                if now - (attempt.at or 0) <= ConstantsMod.Network.WhisperNotFoundWindow then
                    NS.State.secretNotFoundSuspected = (NS.State.secretNotFoundSuspected or 0) + 1
                    break
                end
            end
        end
        return false
    end
    message = UtilMod.Str(message, 500)
    if not message then return false end
    local key, attempt = NotFound.MatchRecentNotFound(message)
    if not key or not attempt then
        -- A not-found-shaped line that matched no
        -- recent whisper means the wording or the whisper window differs from
        -- what MatchRecentNotFound expects, or the line had no probe behind it.
        -- The failure splits so one playtest pins the cause: the
        -- extractor could not read a name (wording or quote characters we do
        -- not know), the whisper table held no entry for the name at all, or
        -- the entry went stale (older than the window). A fresh entry for the
        -- name cannot reach here: MatchRecentNotFound would have matched it.
        if NS.State and message:find("[Nn]o player named") then
            NS.State.notFoundPatternUnmatched = (NS.State.notFoundPatternUnmatched or 0) + 1
            local extracted = ExtractNotFoundName(message)
            if not extracted then
                NS.State.notFoundExtractFailed = (NS.State.notFoundExtractFailed or 0) + 1
            elseif TransportMod and type(TransportMod.recentWhispers) == "table" then
                local entry = TransportMod.recentWhispers[Key(extracted)]
                if not entry then
                    NS.State.notFoundWhisperMissing = (NS.State.notFoundWhisperMissing or 0) + 1
                elseif Now() - (entry.at or 0) > ConstantsMod.Network.WhisperNotFoundWindow then
                    NS.State.notFoundWhisperStale = (NS.State.notFoundWhisperStale or 0) + 1
                end
            end
            -- Runtime calibration of the correlation. A
            -- not-found-shaped line that matches no recent whisper while
            -- probes are flowing means the correlation is broken: this is
            -- the original failure mode, where every defense died
            -- silently. Count the streak; tripping it pauses automatic
            -- rounds, warns the player and leaves the state observable.
            -- A line with no probe behind it (the player's own whisper)
            -- resets the streak: it is user-caused and says nothing about
            -- the mechanism.
            local now = Now()
            -- A line explained by a recent invite attempt (an invite
            -- failure prints the same not-found shape) says nothing
            -- about probe correlation; do not count it toward the streak.
            local bookings = NS.Modules and NS.Modules["Services.Bookings"]
            local inviteExplained = false
            if extracted and bookings and type(bookings.HasPendingInviteCheck) == "function" then
                local ok, explained = pcall(bookings.HasPendingInviteCheck, extracted)
                inviteExplained = ok and explained == true
            end
            if inviteExplained and now - lastProbeAt <= ConstantsMod.Network.ProbeFlowWindow then
                -- Explained by an invite attempt: leave the streak alone.
            elseif now - lastProbeAt <= ConstantsMod.Network.ProbeFlowWindow then
                suspectStreak = suspectStreak + 1
                if NS.State then NS.State.notFoundSuspectStreak = suspectStreak end
                if suspectStreak >= ConstantsMod.Network.NotFoundSuspectStreak then
                    suspectStreak = 0
                    if NS.State then
                        NS.State.notFoundSuspectStreak = 0
                        NS.State.notFoundSuspectUntil = now + ConstantsMod.Network.NotFoundSuspectPause
                    end
                    UtilMod.Print("Not-found correlation looks suspect: " ..
                        ConstantsMod.Network.NotFoundSuspectStreak ..
                        " unmatched not-found lines in a row while probing. " ..
                        "Automatic portal scans pause for " ..
                        ConstantsMod.Network.NotFoundSuspectPause ..
                        " seconds; run /muberx debug for details.")
                end
            elseif suspectStreak ~= 0 then
                suspectStreak = 0
                if NS.State then NS.State.notFoundSuspectStreak = 0 end
            end
        end
        return false
    end

    local now = Now()
    -- A correlated line means the mechanism works; clear the streak.
    if suspectStreak ~= 0 then
        suspectStreak = 0
        if NS.State then NS.State.notFoundSuspectStreak = 0 end
    end
    NotFound.suppressedNotFound[message] = now + 10
    for line, expiry in pairs(NotFound.suppressedNotFound) do
        if expiry < now then NotFound.suppressedNotFound[line] = nil end
    end
    DiscoveryMod.MarkOffline(attempt.address, "NOT_FOUND")
    -- Services.Bookings loads after this module, so look it up at
    -- runtime: the not-found line proves any live request to this
    -- driver was never delivered, so settle those records at once.
    local bookings = NS.Modules and NS.Modules["Services.Bookings"]
    if bookings and type(bookings.SettleOutgoingNotFound) == "function" then
        pcall(bookings.SettleOutgoingNotFound, attempt.address)
    end
    TransportMod.recentWhispers[key] = nil
    return true
end