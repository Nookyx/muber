-- SavedVariables lifecycle and schema migration.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local Database = NS.Module("Core.Database", { "Core.Constants", "Core.Util" })
NS.Database = Database
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")

local function EnsureTable(parent, key)
    if type(parent[key]) ~= "table" then parent[key] = {} end
    return parent[key]
end

-- The stats tab counters (schema 14). Every counter is coerced to a
-- non-negative number and per-city rows survive only for known portal codes,
-- so a corrupt save can never feed the Stats tab. Runs on every Initialize,
-- old saves included; the field lists mirror NS.Defaults.stats.
local StatsShape = {
    provider = { counters = { "portals", "gold", "reviewsReceived", "reviewPoints", "muberEats" }, cityFields = { "portals", "gold" } },
    rider = { counters = { "requests", "accepted", "gold", "muberEatsRequested" }, cityFields = { "requests", "accepted", "gold" } },
}

local function SanitizeStats()
    local stats = EnsureTable(MuberDB, "stats")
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
    local old = type(MuberDB) == "table" and MuberDB or {}
    local previousPrice = old.price
    local previousDefaultPrice = old.defaultPrice

    MuberDB = UtilMod.CopyDefaults(ConstantsMod.Defaults, old)
    EnsureTable(MuberDB, "prices")
    EnsureTable(MuberDB, "destinations")
    EnsureTable(MuberDB, "incoming")
    EnsureTable(MuberDB, "outgoing")
    local network = EnsureTable(MuberDB, "network")
    if network.enabled == nil then network.enabled = true end
    EnsureTable(network, "peers")
    EnsureTable(network, "direct")
    EnsureTable(network, "candidates")
    EnsureTable(network, "offline")
    EnsureTable(network, "bounces")
    EnsureTable(network, "seenMages")

    -- Settings switches (schema 18). Every switch coerces to a boolean; a
    -- missing or corrupt value falls back to its on-by-default true, so an
    -- old save keeps the behaviour it had before the switches existed. Runs
    -- on every Initialize, old saves included. The request sound kit
    -- (schema 19) must be one of the grounded Constants.RequestSounds kits;
    -- a missing, corrupt or unknown choice falls back to the default invite
    -- chime so a bad save can never silence the request sound.
    local settings = EnsureTable(MuberDB, "settings")
    for _, field in ipairs({ "requestSound", "autoJoin", "showMinimap" }) do
        settings[field] = (settings[field] == nil) and true or not not settings[field]
    end
    local knownKit = false
    if type(settings.requestSoundKit) == "string" then
        for _, entry in ipairs(ConstantsMod.RequestSounds or {}) do
            if entry.kit == settings.requestSoundKit then knownKit = true; break end
        end
    end
    if not knownKit then settings.requestSoundKit = ConstantsMod.DefaultRequestSoundKit end
    -- The built-in theme must be one of Theme.Names(); a missing,
    -- corrupt or unknown choice falls back to Default, mirroring
    -- the request-sound-kit sanitization above. Pre-rename saved
    -- values pre-map before validation, so an old save upgrades in
    -- place; the addon is still beta, so no wider migration is
    -- needed. "Classic" and "Light" become Default; "High Contrast"
    -- becomes Dark. A saved "Dark" keeps its name and now reads the
    -- High Contrast tokens (old and new saves share the string, so
    -- no pre-map can tell them apart).
    if settings.theme == "Classic" or settings.theme == "Light" then settings.theme = "Default" end
    if settings.theme == "High Contrast" then settings.theme = "Dark" end
    local knownTheme = false
    if type(settings.theme) == "string" then
        for _, name in ipairs(NS.Mod("Core.Theme").Names()) do
            if name == settings.theme then knownTheme = true; break end
        end
    end
    if not knownTheme then settings.theme = "Default" end
    -- The appearance axis (schema 21) sanitizes the same way: an
    -- unknown value falls back to Classic, and the pre-rename
    -- "Default" appearance pre-maps to Classic before validation.
    if settings.appearance == "Default" then settings.appearance = "Classic" end
    local function sanitizeAxis(field, moduleName, fallback)
        local known = false
        if type(settings[field]) == "string" then
            for _, name in ipairs(NS.Mod(moduleName).Names()) do
                if name == settings[field] then known = true; break end
            end
        end
        if not known then settings[field] = fallback end
    end
    sanitizeAxis("appearance", "Core.Appearance", "Classic")

    -- Minimap button position (schema 12): sanitize the saved angle so a
    -- corrupt or out-of-range value can never break placement; fall back to
    -- the default. Normalize into [0, 360).
    local minimap = EnsureTable(MuberDB, "minimap")
    local angle = UtilMod.Num(minimap.minimapPos, 0, 360)
    minimap.minimapPos = angle and (angle % 360) or ConstantsMod.MinimapLayout.DefaultAngle

    -- The Muber Eats offer switches and prices (schema 15). The
    -- booleans coerce; the price strings survive only as sanitized gold text
    -- (empty stays empty: it means "free when offered"). Runs on every
    -- Initialize, old saves included.
    MuberDB.offerFood = not not MuberDB.offerFood
    MuberDB.offerWater = not not MuberDB.offerWater
    MuberDB.foodPrice = UtilMod.SanitizeGoldText(MuberDB.foodPrice)
    MuberDB.waterPrice = UtilMod.SanitizeGoldText(MuberDB.waterPrice)
    -- The Muber Eats default price and free switch (schema 20), sanitized
    -- like the portal default. An empty own-price box falls back to the
    -- default; the free switch stashes the previous default so unchecking
    -- restores it. The stash fields survive only while their switch is on.
    MuberDB.eatsDefaultPrice = UtilMod.ClampGold(MuberDB.eatsDefaultPrice, 1)
    MuberDB.eatsFree = not not MuberDB.eatsFree
    if MuberDB.eatsFreeStashDefaultPrice ~= nil then
        MuberDB.eatsFreeStashDefaultPrice = UtilMod.ClampGold(MuberDB.eatsFreeStashDefaultPrice, 1)
    end

    -- The driver note (schema 16). SanitizeNote is the single cap
    -- writer (whitespace collapse, the NoteMaxChars limit); a corrupt or
    -- over-long saved note normalizes to the shape a typed one would have.
    -- Runs on every Initialize, old saves included.
    MuberDB.note = UtilMod.SanitizeNote(MuberDB.note)

    -- Favorite drivers (schema 17). Local-only records
    -- { name = string, note = string } keyed by NameKey; a record without a
    -- usable name is dropped so a corrupt save can never feed the Favorites
    -- tab, and SanitizeNote is the cap writer for each note. Runs on every
    -- Initialize, old saves included.
    -- The table is rebuilt under the NameKey (lowercase, no spaces or
    -- dashes) so a save keyed by a raw display name - a seed or an older
    -- build - and the key the toggle writes are one record; two records for
    -- one driver would show two rows and a toggle that could not remove the
    -- first (the beta.14 feedback). Duplicates merge, keeping a non-empty
    -- note.
    local oldFavorites = EnsureTable(MuberDB, "favorites")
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
    MuberDB.favorites = favorites

    -- The outdated-addon warning's per-peer memory (schema 13).
    -- Records are { version = string, at = epoch number }; anything else is
    -- dropped so a corrupt save can never feed VersionCheck. Like the passes
    -- above, this runs on every Initialize.
    local versionNotified = EnsureTable(MuberDB, "versionNotified")
    for peerKey, record in pairs(versionNotified) do
        if type(record) ~= "table" or type(record.version) ~= "string" or type(record.at) ~= "number" then
            versionNotified[peerKey] = nil
        end
    end

    SanitizeStats()

    for _, portal in ipairs(ConstantsMod.Portals) do
        if MuberDB.destinations[portal.code] == nil and MuberDB.destinations[portal.name] ~= nil then
            MuberDB.destinations[portal.code] = MuberDB.destinations[portal.name]
        end
        MuberDB.destinations[portal.name] = nil
    end
    if previousDefaultPrice == nil and previousPrice ~= nil then MuberDB.defaultPrice = previousPrice end
    MuberDB.defaultPrice = UtilMod.ClampGold(MuberDB.defaultPrice, 1)
    MuberDB.free = not not MuberDB.free
    if MuberDB.freeStashDefaultPrice ~= nil then
        MuberDB.freeStashDefaultPrice = UtilMod.ClampGold(MuberDB.freeStashDefaultPrice, 1)
    end
    MuberDB.online = false -- Advertising always requires an explicit action after login.
    MuberDB.schemaVersion = ConstantsMod.Defaults.schemaVersion

    -- The request rider changed meaning (voluntary tip -> the
    -- listing's advertised price the requester pays). Saved records keep
    -- the value but the key is renamed, so legacy tip data reads as the
    -- price and the stale key never lingers. No schemaVersion bump: like
    -- the sanitize passes above, this runs on every Initialize.
    for _, request in ipairs(MuberDB.incoming) do
        if type(request) == "table" then
            if request.tip ~= nil and request.price == nil then request.price = request.tip end
            request.tip = nil
            if request.status == "New" then request.status = "Expired" end
        end
    end
    for _, request in ipairs(MuberDB.outgoing) do
        if type(request) == "table" then
            if request.tip ~= nil and request.price == nil then request.price = request.tip end
            request.tip = nil
            if request.status == "Pending" then request.status = "Expired" end
        end
    end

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
    return MuberDB
end
