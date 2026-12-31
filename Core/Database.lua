-- SavedVariables lifecycle: defaults plus shape sanitization on load,
-- stamped with the current schema version. A future schema bump adds its
-- migration here; there are no legacy migrations yet.
local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

local Database = NS.Module("Core.Database", { "Core.Constants", "Core.Util" })
NS.Database = Database
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")

local function EnsureTable(parent, key)
    if type(parent[key]) ~= "table" then parent[key] = {} end
    return parent[key]
end

-- The stats tab counters. Every counter is coerced to a
-- non-negative number and per-city rows survive only for known portal codes,
-- so a corrupt save can never feed the Stats tab. Runs on every Initialize,
-- old saves included; the field lists mirror NS.Defaults.stats.
local StatsShape = {
    driver = { counters = { "portals", "gold", "requestsReceived", "reviewsReceived", "reviewPoints", "muberxXEats" }, cityFields = { "portals", "gold" } },
    rider = { counters = { "requests", "accepted", "gold", "muberxXEatsRequested", "reviewsReceived", "reviewPoints" }, cityFields = { "requests", "accepted", "gold" } },
}

local function SanitizeStats()
    local stats = EnsureTable(MuberXDB, "stats")
    for name, shape in pairs(StatsShape) do
        local section = EnsureTable(stats, name)
        for _, field in ipairs(shape.counters) do
            section[field] = UtilMod.Num(section[field], 0, 100000000) or 0
        end
        local perCity = EnsureTable(section, "perCity")
        for code, row in pairs(perCity) do
            if type(row) ~= "table" or not ConstantsMod.PortalByCode[code] then
                perCity[code] = nil
            else
                for _, field in ipairs(shape.cityFields) do
                    row[field] = UtilMod.Num(row[field], 0, 100000000) or 0
                end
            end
        end
    end
end

function Database.Initialize()
    local old = type(MuberXDB) == "table" and MuberXDB or {}

    MuberXDB = UtilMod.CopyDefaults(ConstantsMod.Defaults, old)
    EnsureTable(MuberXDB, "prices")
    EnsureTable(MuberXDB, "destinations")
    EnsureTable(MuberXDB, "incoming")
    EnsureTable(MuberXDB, "outgoing")
    local network = EnsureTable(MuberXDB, "network")
    if network.enabled == nil then network.enabled = true end
    EnsureTable(network, "peers")
    EnsureTable(network, "direct")
    EnsureTable(network, "candidates")
    EnsureTable(network, "offline")
    EnsureTable(network, "bounces")
    EnsureTable(network, "seenDrivers")

    -- Settings switches. Every switch coerces to a boolean; a
    -- missing or corrupt value falls back to its on-by-default true.
    -- The request sound kit must be one of the grounded
    -- Constants.RequestSounds kits; a missing, corrupt or unknown choice
    -- falls back to the default invite chime so a bad save can never
    -- silence the request sound.
    local settings = EnsureTable(MuberXDB, "settings")
    for _, field in ipairs({ "requestSound", "responseSound", "autoJoin", "showMinimap", "autoInvite", "runeGuard" }) do
        settings[field] = (settings[field] == nil) and true or not not settings[field]
    end
    -- The request-sound kit, theme and appearance axes all sanitize
    -- the same way: a missing, corrupt or unknown saved value falls
    -- back to the default instead of reaching the UI.
    local function sanitizeAxis(field, candidates, fallback)
        local known = false
        if type(settings[field]) == "string" then
            for _, name in ipairs(candidates) do
                if name == settings[field] then known = true; break end
            end
        end
        if not known then settings[field] = fallback end
    end
    local kits = {}
    for _, entry in ipairs(ConstantsMod.RequestSounds or {}) do kits[#kits + 1] = entry.kit end
    sanitizeAxis("requestSoundKit", kits, ConstantsMod.DefaultRequestSoundKit)
    sanitizeAxis("acceptSoundKit", kits, ConstantsMod.DefaultAcceptSoundKit)
    sanitizeAxis("declineSoundKit", kits, ConstantsMod.DefaultDeclineSoundKit)
    sanitizeAxis("theme", NS.Mod("Core.Theme").Names(), "Default")
    sanitizeAxis("appearance", NS.Mod("Core.Appearance").Names(), "Classic")
    sanitizeAxis("classicBackground", NS.Mod("Core.Appearance").ClassicBackgroundNames(), "Rock")
    sanitizeAxis("findSort", { "Cheapest", "Highest rated", "Name" }, "Cheapest")

    -- Minimap button position: sanitize the saved angle so a
    -- corrupt or out-of-range value can never break placement; fall back to
    -- the default. Normalize into [0, 360).
    local minimap = EnsureTable(MuberXDB, "minimap")
    local angle = UtilMod.Num(minimap.minimapPos, 0, 360)
    minimap.minimapPos = angle and (angle % 360) or ConstantsMod.MinimapLayout.DefaultAngle

    -- The Muber Eats offer switches and prices. The
    -- booleans coerce; the price strings survive only as sanitized gold text
    -- (empty stays empty: it means "free when offered").
    MuberXDB.offerFood = not not MuberXDB.offerFood
    MuberXDB.offerWater = not not MuberXDB.offerWater
    MuberXDB.foodPrice = UtilMod.SanitizeGoldText(MuberXDB.foodPrice)
    MuberXDB.waterPrice = UtilMod.SanitizeGoldText(MuberXDB.waterPrice)
    -- The Muber Eats default price and free switch, sanitized
    -- like the portal default. An empty own-price box falls back to the
    -- default; the free switch stashes the previous default so unchecking
    -- restores it. The stash fields survive only while their switch is on.
    MuberXDB.eatsDefaultPrice = UtilMod.ClampGold(MuberXDB.eatsDefaultPrice, 1)
    MuberXDB.eatsFree = not not MuberXDB.eatsFree
    if MuberXDB.eatsFreeStashDefaultPrice ~= nil then
        MuberXDB.eatsFreeStashDefaultPrice = UtilMod.ClampGold(MuberXDB.eatsFreeStashDefaultPrice, 1)
    end

    -- The driver note. SanitizeNote is the single cap
    -- writer (whitespace collapse, the NoteMaxChars limit); a corrupt or
    -- over-long saved note normalizes to the shape a typed one would have.
    -- Runs on every Initialize, old saves included.
    MuberXDB.note = UtilMod.SanitizeNote(MuberXDB.note)

    -- Favorite drivers. Local-only records
    -- { name = string, note = string } keyed by NameKey; a record without a
    -- usable name is dropped so a corrupt save can never feed the Favorites
    -- tab, and SanitizeNote is the cap writer for each note.
    -- The table is rebuilt under the NameKey (lowercase, no spaces or
    -- dashes) so a save keyed by a raw display name and the key the toggle
    -- writes are one record; two records for one driver would show two
    -- rows and a toggle that could not remove the first. Duplicates merge,
    -- keeping a non-empty note.
    local oldFavorites = EnsureTable(MuberXDB, "favorites")
    local favorites = {}
    for _, record in pairs(oldFavorites) do
        if type(record) == "table" and type(record.name) == "string" then
            local key = UtilMod.NameKey(record.name)
            if key then
                record.note = UtilMod.SanitizeNote(record.note)
                local existing = favorites[key]
                if not existing or (existing.note == "" and record.note ~= "") then
                    favorites[key] = record
                end
            end
        end
    end
    MuberXDB.favorites = favorites

    -- The outdated-addon warning's per-peer memory.
    -- Records are { version = string, at = epoch number }; anything else is
    -- dropped so a corrupt save can never feed VersionCheck.
    local versionNotified = EnsureTable(MuberXDB, "versionNotified")
    for peerKey, record in pairs(versionNotified) do
        if type(record) ~= "table" or type(record.version) ~= "string" or type(record.at) ~= "number" then
            versionNotified[peerKey] = nil
        end
    end

    SanitizeStats()

    MuberXDB.defaultPrice = UtilMod.ClampGold(MuberXDB.defaultPrice, 1)
    MuberXDB.free = not not MuberXDB.free
    if MuberXDB.freeStashDefaultPrice ~= nil then
        MuberXDB.freeStashDefaultPrice = UtilMod.ClampGold(MuberXDB.freeStashDefaultPrice, 1)
    end
    MuberXDB.online = false -- Advertising always requires an explicit action after login.
    MuberXDB.schemaVersion = ConstantsMod.Defaults.schemaVersion

    -- Unanswered requests do not survive a login: incoming "New" and
    -- outgoing "Pending" records expire, settled ones are kept.
    for _, request in ipairs(MuberXDB.incoming) do
        if type(request) == "table" and request.status == "New" then request.status = "Expired" end
    end
    for _, request in ipairs(MuberXDB.outgoing) do
        if type(request) == "table" and request.status == "Pending" then request.status = "Expired" end
    end

    -- NS.State inventory: runtime-only session state, reset here on
    -- login (the single reset site; nothing else clears keys). Keys
    -- are owned by the module that writes them, not shared:
    --   listings (Find) - seeded by Core.Seed, replaced by beacons
    --   riders (Beacons) - last beacon rider set
    --   presence (Presence) - hello/heartbeat liveness by name key
    --   moneyWatch (Bookings) - payment baseline, set once lazily
    --     at first money watch, not reset here
    --   initialized, validAddonMessages, incomingStats,
    --   selfEchoStats, channelOthersAt, offlineEvents - Inbox
    --   diagnostics counters and last-seen stamps
    --   inviteFailures, lastInviteFailure - Bookings invite outcome
    --   counters reported by /muberx debug
    --   secretSystemMessages, secretNotFoundSuspected,
    --   systemMessagesSeen, notFoundPatternUnmatched,
    --   notFoundExtractFailed, notFoundWhisperMissing,
    --   notFoundWhisperStale, notFoundSuspectStreak,
    --   notFoundSuspectUntil, systemLineLog - NotFound correlation
    --   diagnostics and suspect streak state
    NS.State = NS.State or {}
    NS.State.listings = {}
    NS.State.initialized = true
    NS.State.riders = {}
    NS.State.presence = {}
    NS.State.validAddonMessages = 0
    NS.State.incomingStats = {
        total = 0,
        byRoute = { CHANNEL = 0, WHISPER = 0 },
        bySender = {},
        last = nil,
    }
    NS.State.selfEchoStats = {
        total = 0,
        byRoute = { CHANNEL = 0, WHISPER = 0 },
        lastAt = 0,
    }
    NS.State.channelOthersAt = nil
    NS.State.offlineEvents = 0
    NS.State.inviteFailures = 0
    NS.State.lastInviteFailure = nil
    NS.State.secretSystemMessages = 0
    NS.State.secretNotFoundSuspected = nil
    NS.State.systemMessagesSeen = 0
    NS.State.notFoundPatternUnmatched = 0
    NS.State.notFoundExtractFailed = 0
    NS.State.notFoundWhisperMissing = 0
    NS.State.notFoundWhisperStale = 0
    NS.State.notFoundSuspectStreak = 0
    NS.State.notFoundSuspectUntil = 0
    NS.State.systemLineLog = nil
    NS.State.trimWarnIncoming = false
    NS.State.trimWarnOutgoing = false
    NS.State.trimEvictions = {
        incomingTerminal = 0, incomingOpen = 0,
        outgoingDead = 0, outgoingRated = 0, outgoingUnrated = 0, outgoingLive = 0,
    }
    return MuberXDB
end
