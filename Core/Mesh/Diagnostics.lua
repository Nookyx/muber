-- Network diagnostics. Local API acceptance is not remote delivery proof.
local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

local Diagnostics = NS.Module("Core.Mesh.Diagnostics", { "Core.Util", "Core.Protocol", "Core.Mesh.Transport", "Core.Mesh.Presence", "Core.Mesh.Discovery", "Core.Mesh.Bootstrap" })
NS.Mesh = NS.Mesh or {}
NS.Mesh.Diagnostics = Diagnostics
local UtilMod = NS.Mod("Core.Util")
local ProtocolMod = NS.Mod("Core.Protocol")
local TransportMod = NS.Mod("Core.Mesh.Transport")
local ChannelMod = NS.Mod("Core.Mesh.Channel")
local PresenceMod = NS.Mod("Core.Mesh.Presence")
local DiscoveryMod = NS.Mod("Core.Mesh.Discovery")
local BootstrapMod = NS.Mod("Core.Mesh.Bootstrap")
local ConstantsMod = NS.Mod("Core.Constants")
local ProtocolModVersion = ConstantsMod.ProtocolVersion

local function PrefixRegistered()
    local api = C_ChatInfo and C_ChatInfo.IsAddonMessagePrefixRegistered
    if type(api) == "function" then
        local ok, result = pcall(api, ConstantsMod.AddonMessagePrefix)
        if ok then return result == true end
    end
    return TransportMod.prefixRegistered == true
end

local function LocalProtocolTest()
    local packet = ProtocolMod.Pack({
        "H", ProtocolModVersion, UtilMod.FactionCode(),
        UtilMod.ZoneName(), UtilMod.PlayerClassToken() or "UNKNOWN", "37", "1",
    })
    if not packet then return false end
    local fields = ProtocolMod.Unpack(packet)
    return fields ~= nil and fields[1] == "H" and fields[2] == ProtocolModVersion and fields[7] == "1"
end

local function Age(at)
    return math.max(0, UtilMod.Now() - (UtilMod.Num(at, 0) or UtilMod.Now()))
end

local function PrintEntries(label, entries, timeKey, limit, detail)
    if #entries == 0 then return 0 end
    local shown = math.min(#entries, limit or 6)
    for index = 1, shown do
        local entry = entries[index]
        local age = Age(entry[timeKey])
        local suffix = detail and detail(entry) or ""
        UtilMod.Print(string.format("%s: %s (%ds ago)%s.", label, entry.name, age, suffix))
    end
    if #entries > shown then UtilMod.Print(string.format("%d more %s not shown.", #entries - shown, string.lower(label))) end
    return shown
end

-- Auto-invite health: the setting and the failed-attempt count with
-- the last failure reason. Pure read; the counters live in NS.State
-- and reset on login like the other session diagnostics.
function Diagnostics.ReportInvites()
    local settings = type(MuberXDB) == "table" and MuberXDB.settings or nil
    local enabled = not (settings and settings.autoInvite == false)
    local failures = tonumber(NS.State and NS.State.inviteFailures) or 0
    local last = NS.State and NS.State.lastInviteFailure
    UtilMod.Print(string.format("Auto-invite: %s; failed invite attempts this session: %d%s.",
        enabled and "on" or "off", failures, last and ("; last: " .. tostring(last)) or ""))
end

function Diagnostics.ReportInbound()
    local stats = NS.State and NS.State.incomingStats or {}
    local byRoute = stats.byRoute or {}
    local senders = {}
    for _, entry in pairs(stats.bySender or {}) do senders[#senders + 1] = entry end
    table.sort(senders, function(a, b)
        if (a.lastAt or 0) ~= (b.lastAt or 0) then return (a.lastAt or 0) > (b.lastAt or 0) end
        return (a.total or 0) > (b.total or 0)
    end)
    UtilMod.Print(string.format("Remote incoming packets: %d (CHANNEL %d, WHISPER %d) from %d sender(s).",
        stats.total or 0, byRoute.CHANNEL or 0, byRoute.WHISPER or 0, #senders))
    if stats.last then
        UtilMod.Print(string.format("Last packet: %s via %s, kind %s, %ds ago.",
            stats.last.name, stats.last.route, stats.last.kind, Age(stats.last.at)))
    end
    for index = 1, math.min(5, #senders) do
        local entry = senders[index]
        UtilMod.Print(string.format("Received from %s: %d total (CHANNEL %d, WHISPER %d).",
            entry.name, entry.total or 0, entry.CHANNEL or 0, entry.WHISPER or 0))
    end
    UtilMod.Print("Verified whisper contacts: " .. #DiscoveryMod.Contacts() .. ".")
end

-- Request list sizes and session eviction counts by class, reset
-- with the other session state. No persistent counter exists: the
-- cap notices and this report are the only cap visibility.
function Diagnostics.ReportRequestLists()
    local incoming = type(MuberXDB) == "table" and MuberXDB.incoming or {}
    local outgoing = type(MuberXDB) == "table" and MuberXDB.outgoing or {}
    local incomingOpen, outgoingOpen = 0, 0
    for _, request in ipairs(incoming) do
        if request.status == "New" or request.status == "Accepted" or
            (request.status == "Completed" and not request.reviewed and not request.reviewSkipped) then
            incomingOpen = incomingOpen + 1
        end
    end
    for _, request in ipairs(outgoing) do
        if request.status == "Queued" or request.status == "Pending" or request.status == "Accepted" then
            outgoingOpen = outgoingOpen + 1
        end
    end
    local evictions = (NS.State and NS.State.trimEvictions) or {}
    UtilMod.Print(string.format("Request lists: incoming %d (%d open), outgoing %d (%d still open).",
        #incoming, incomingOpen, #outgoing, outgoingOpen))
    UtilMod.Print(string.format("Request evictions this session: incoming terminal %d, incoming open %d; outgoing dead %d, rated %d, unrated %d, live %d.",
        evictions.incomingTerminal or 0, evictions.incomingOpen or 0,
        evictions.outgoingDead or 0, evictions.outgoingRated or 0,
        evictions.outgoingUnrated or 0, evictions.outgoingLive or 0))
end

-- The secret-line counters live here so both the network self-test report
-- and /muberx debug print them.
function Diagnostics.ReportSecretLines()
    -- The totals and the ring buffer below show what CHAT_MSG_SYSTEM
    -- actually delivered: delivered lines (secret or not), the secret
    -- verdicts, and the last recorded lines with their verdict and, when
    -- plain, a short excerpt.
    UtilMod.Print("System chat lines delivered to MuberX: " .. tostring(NS.State and NS.State.systemMessagesSeen or 0))
    UtilMod.Print("Unreadable (secret) system chat lines seen: " .. tostring(NS.State and NS.State.secretSystemMessages or 0))
    UtilMod.Print("Secret system lines right after a MuberX whisper (suspected not-found): " .. tostring(NS.State and NS.State.secretNotFoundSuspected or 0))
    UtilMod.Print("Not-found-shaped lines with no matching recent whisper: " .. tostring(NS.State and NS.State.notFoundPatternUnmatched or 0))
    -- Why the line matched nothing. One playtest pins the cause:
    -- extract failure means unknown wording/quotes, missing means no whisper
    -- entry for the name, stale means the entry aged out of the window.
    UtilMod.Print("  - name not readable (wording or quotes): " .. tostring(NS.State and NS.State.notFoundExtractFailed or 0))
    UtilMod.Print("  - no whisper entry for the name: " .. tostring(NS.State and NS.State.notFoundWhisperMissing or 0))
    UtilMod.Print("  - whisper entry older than the window: " .. tostring(NS.State and NS.State.notFoundWhisperStale or 0))
    -- The calibration state. When the suspect flag trips, automatic
    -- rounds pause and the warning prints; the report must show the pause and
    -- the streak so a playtest can tell a tripped flag from a healthy run.
    local suspectLeft = (NS.State and NS.State.notFoundSuspectUntil or 0) - UtilMod.Now()
    if suspectLeft > 0 then
        UtilMod.Print(string.format("Not-found correlation suspect: automatic rounds paused for about %ds.", math.ceil(suspectLeft)))
    end
    UtilMod.Print("Not-found suspect streak (trips at " .. tostring(ConstantsMod.Network.NotFoundSuspectStreak) ..
        "): " .. tostring(NS.State and NS.State.notFoundSuspectStreak or 0))
    local log = NS.State and NS.State.systemLineLog
    if type(log) == "table" and #log > 0 then
        UtilMod.Print("Last system chat lines (newest last):")
        for _, line in ipairs(log) do
            UtilMod.Print(string.format("  %ds ago [%s] %s", Age(line.at), tostring(line.verdict), tostring(line.text)))
        end
    else
        UtilMod.Print("No system chat lines recorded yet.")
    end
end

function Diagnostics.ReportPeers()
    local discovery = DiscoveryMod
    local contacts = discovery.Contacts()
    local direct = discovery.DirectClients()
    local gossip = discovery.Candidates("GOSSIP")
    local helpers = discovery.Candidates("HELPER")
    local seeds = discovery.Candidates("SEED")
    local drivers = discovery.Drivers()
    local offline = discovery.Offline()
    local contactKeys, shown = {}, 0

    UtilMod.Print(string.format("MuberX directory: %d verified whisper contact(s), %d direct client(s), %d portal driver(s).",
        #contacts, #direct, #drivers))
    shown = shown + PrintEntries("Verified whisper contact", contacts, "seenAt", 8)
    for _, entry in ipairs(contacts) do contactKeys[entry.key] = true end

    local directOnly = {}
    for _, entry in ipairs(direct) do
        if not contactKeys[entry.key] then directOnly[#directOnly + 1] = entry end
    end
    shown = shown + PrintEntries("Direct MuberX client", directOnly, "seenAt", 8,
        function(entry) return " via " .. tostring(entry.via or "?") end)
    shown = shown + PrintEntries("Portal driver", drivers, "seenAt", 8)
    shown = shown + PrintEntries("Gossip suggestion (unverified)", gossip, "suggestedAt", 5,
        function(entry) return entry.suggestedBy and "; suggested by " .. entry.suggestedBy or "" end)
    shown = shown + PrintEntries("Helper suggestion (unverified)", helpers, "suggestedAt", 5)
    shown = shown + PrintEntries("Static seed suggestion (unverified)", seeds, "suggestedAt", 5)
    shown = shown + PrintEntries("Offline/back-off contact", offline, "seenAt", 8, function(entry)
        local seconds = math.max(0, (entry.offlineUntil or 0) - UtilMod.Now())
        return "; " .. tostring(entry.reason or "COOLDOWN") .. ", retry in about " .. math.ceil(seconds) .. "s"
    end)

    local bootstrap = BootstrapMod and BootstrapMod.Info() or {}
    UtilMod.Print(string.format("Bootstrap: %d helper name(s), %d static seed(s); no seed is trusted before a reply.",
        bootstrap.count or 0, BootstrapMod and BootstrapMod.StaticSeedCount() or 0))
    if shown == 0 then UtilMod.Print("No other MuberX clients or discovery suggestions are currently known.") end

    local echoes = NS.State and NS.State.selfEchoStats or {}
    local echoRoutes = echoes.byRoute or {}
    UtilMod.Print(string.format("Own echoes ignored: %d (CHANNEL %d, WHISPER %d).",
        echoes.total or 0, echoRoutes.CHANNEL or 0, echoRoutes.WHISPER or 0))
    Diagnostics.ReportInbound()
end

function Diagnostics.Run()
    ChannelMod.CheckChannel(true)
    local localOK = LocalProtocolTest()
    local prefixOK = PrefixRegistered()
    local joined = ChannelMod.OnNetwork()
    local sentBefore = TransportMod.sent or 0
    local failedBefore = TransportMod.failed or 0
    local queueBefore = TransportMod.QueueLength()
    local ok, reason = PresenceMod.Announce(true)

    local function Report()
        local sentDelta = (TransportMod.sent or 0) - sentBefore
        local failedDelta = (TransportMod.failed or 0) - failedBefore
        local queued = TransportMod.QueueLength() - queueBefore
        UtilMod.Print("Network self-test:")
        UtilMod.Print("Local protocol round-trip: " .. (localOK and "PASS" or "FAIL"))
        UtilMod.Print("Addon prefix MUBERX: " .. (prefixOK and "registered" or "NOT REGISTERED"))
        UtilMod.Print(string.format("Chat filters: %s (attempts %d, failures %d%s)",
            TransportMod.filtersInstalled and "installed" or "NOT INSTALLED",
            TransportMod.filterInstallAttempts or 0, TransportMod.filterInstallFailures or 0,
            TransportMod.lastFilterError and ("; last error: " .. tostring(TransportMod.lastFilterError)) or ""))
        Diagnostics.ReportSecretLines()
        UtilMod.Print("MuberXMesh: " .. (joined and "joined" or "not joined"))
        if sentDelta > 0 then
            UtilMod.Print("Outgoing API: accepted " .. sentDelta .. " addon message(s). This confirms local API acceptance, not remote receipt.")
        elseif queued > 0 then
            UtilMod.Print("Outgoing API: message queued; no successful API return observed yet.")
        elseif failedDelta > 0 then
            UtilMod.Print("Outgoing API: attempted but rejected/failed: " .. tostring(TransportMod.lastError or reason or "unknown send error") .. ".")
        else
            UtilMod.Print("Outgoing API: no message accepted (" .. tostring(reason or TransportMod.lastError or "route unavailable") .. ").")
        end
        UtilMod.Print("Valid incoming MuberX packets this session: " .. tostring(NS.State.validAddonMessages or 0))
        Diagnostics.ReportInbound()
        UtilMod.Print("Outgoing API acceptance is local only; remote incoming packets prove that another client reached you.")
    end

    UtilMod.After(1.5, Report, "network self-test report")
    return localOK and prefixOK and joined and ok
end
