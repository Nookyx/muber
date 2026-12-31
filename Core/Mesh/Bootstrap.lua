-- Core.Mesh.Bootstrap
-- MuberX-owned seed and helper-list bootstrap. No Wuber names or privilege data.
local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

local Bootstrap = NS.Module("Core.Mesh.Bootstrap", { "Core.Constants", "Core.Util", "Core.Mesh.Discovery" })
NS.Mesh = NS.Mesh or {}
NS.Mesh.Bootstrap = Bootstrap
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local DiscoveryMod = NS.Mod("Core.Mesh.Discovery")

-- These lists are intentionally empty until MuberX volunteers are verified and
-- added by a maintainer. A seed is only a whisper candidate, never a trusted peer.
local STATIC_SEEDS = {
    Alliance = {},
    Horde = {},
}
local HELPER_MAX_AGE = 45 * 24 * 60 * 60
local HELPER_MAX_FUTURE = 24 * 60 * 60
local helperState = { loaded = false, count = 0, seedCount = 0, faction = nil, ruleset = nil, helperMade = nil, seedMade = nil }

local function ValidHelperData(raw, faction, ruleset, now)
    if type(raw) ~= "table" or raw.v ~= 1 then return nil end
    if raw.faction ~= faction then return nil end
    if raw.ruleset ~= "GLOBAL" and (not ruleset or raw.ruleset ~= ruleset) then return nil end
    local made = UtilMod.Num(raw.made, 1)
    if not made or made > now + HELPER_MAX_FUTURE or now - made > HELPER_MAX_AGE then return nil end
    if type(raw.names) ~= "table" then return nil end
    return raw.names, made
end

function Bootstrap.Initialize()
    local faction = UtilMod.Faction()
    local ruleset = UtilMod.Ruleset()
    local now = UtilMod.Now()
    local names, seen, helperCount, seedCount = {}, {}, 0, 0
    helperState = { loaded = false, count = 0, seedCount = 0, faction = faction, ruleset = ruleset, helperMade = nil, seedMade = nil }
    if not faction then return 0 end
    -- loaded means the seed/helper lists were actually scanned; the
    -- faction-less early return above leaves it false.
    helperState.loaded = true

    local function add(name, source)
        local display = UtilMod.CleanPlayerName(name)
        local key = display and UtilMod.NameKey(display)
        if not display or not key or UtilMod.IsPlayerName(display) or seen[key] then return false end
        seen[key] = true
        names[#names + 1] = { name = display, source = source }
        return true
    end

    for _, name in ipairs(STATIC_SEEDS[faction] or {}) do
        if add(name, "SEED") then seedCount = seedCount + 1 end
    end

    -- Optional seed registry is MuberX-owned and grants no privileges. The
    -- candidate must answer a MUBERX whisper before it becomes a verified peer.
    local seedNames, seedMade = ValidHelperData(rawget(_G, "MuberXSeedData"), faction, ruleset, now)
    if seedNames then
        local seedLimit = math.min(#seedNames, ConstantsMod.Network.HelperSeedLimit)
        for index = 1, seedLimit do
            if add(seedNames[index], "SEED") then seedCount = seedCount + 1 end
        end
        helperState.seedMade = seedMade
    end

    -- Optional helper list uses the same bounded schema and trust boundary.
    local helperNames, helperMade = ValidHelperData(rawget(_G, "MuberXHelperData"), faction, ruleset, now)
    if helperNames then
        local helperLimit = math.min(#helperNames, ConstantsMod.Network.HelperSeedLimit)
        for index = 1, helperLimit do
            if add(helperNames[index], "HELPER") then helperCount = helperCount + 1 end
        end
        helperState.helperMade = helperMade
    end
    helperState.count, helperState.seedCount = helperCount, seedCount

    for _, entry in ipairs(names) do
        DiscoveryMod.Discover(entry.name, entry.source)
    end
    return #names
end

function Bootstrap.Info()
    return {
        loaded = helperState.loaded,
        count = helperState.count,
        faction = helperState.faction,
        ruleset = helperState.ruleset,
        helperMade = helperState.helperMade,
        seedMade = helperState.seedMade,
        seedCount = helperState.seedCount,
    }
end

function Bootstrap.StaticSeedCount()
    return helperState.seedCount or 0
end
