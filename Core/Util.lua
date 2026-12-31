-- Shared utilities. Keep live game reads inside functions, not at file load.
local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

local Util = NS.Module("Core.Util", { "Core.Constants" })
NS.Util = Util

local ConstantsMod = NS.Mod("Core.Constants")

function Util.Plain(value)
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, value)
        if not ok or secret == true then return nil end
    end
    return value
end

function Util.Str(value, maxLength)
    value = Util.Plain(value)
    if type(value) ~= "string" or value == "" then return nil end
    value = value:gsub("[%c]", "")
    if maxLength and #value > maxLength then value = value:sub(1, maxLength) end
    return value ~= "" and value or nil
end

function Util.Num(value, minimum, maximum)
    value = Util.Plain(value)
    if type(value) ~= "number" or value ~= value then return nil end
    if minimum and value < minimum then return nil end
    if maximum and value > maximum then return nil end
    return value
end

function Util.CopyDefaults(defaults, target)
    if type(target) ~= "table" then target = {} end
    for key, value in pairs(defaults) do
        if type(value) == "table" then
            target[key] = Util.CopyDefaults(value, target[key])
        elseif target[key] == nil then
            target[key] = value
        end
    end
    return target
end

function Util.Print(message)
    local text = Util.Str(tostring(message or ""), 500) or ""
    if DEFAULT_CHAT_FRAME and type(DEFAULT_CHAT_FRAME.AddMessage) == "function" then
        DEFAULT_CHAT_FRAME:AddMessage("|cff69ccf0MuberX:|r " .. text)
    end
end

-- Seconds since boot (GetTime), falling back to the epoch clock
-- when the client has no GetTime. Internal pacing in Net code
-- uses this; never mix it with Util.Now() in one comparison.
function Util.BootTime()
    if type(GetTime) == "function" then
        local ok, value = pcall(GetTime)
        value = ok and Util.Num(value, 0) or nil
        if value then return value end
    end
    return Util.Now()
end

-- Whether the client currently locks chat messaging (throttle or
-- lockdown): sends must defer, not fire. Guarded like every
-- optional client surface; a failed query reads as unlocked.
function Util.ChatMessagingLocked()
    local api = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
    if type(api) == "function" then
        local ok, result = pcall(api)
        if ok then return result == true end
    end
    return false
end

function Util.Now()
    if type(time) == "function" then
        local ok, value = pcall(time)
        if ok and type(value) == "number" then return value end
    end
    return 0
end

function Util.After(delay, callback, label)
    if not C_Timer or type(C_Timer.After) ~= "function" or type(callback) ~= "function" then return false end
    local ok, err = pcall(C_Timer.After, delay, function()
        local ran, failure = pcall(callback)
        if not ran then Util.Print("A scheduled " .. tostring(label or "MuberX") .. " task failed: " .. tostring(failure)) end
    end)
    if not ok then Util.Print("Could not schedule " .. tostring(label or "MuberX") .. ": " .. tostring(err)) end
    return ok
end

function Util.PlayerName()
    if type(UnitFullName) == "function" then
        local ok, name, realm = pcall(UnitFullName, "player")
        name, realm = ok and Util.Str(name, 40) or nil, ok and Util.Str(realm, 80) or nil
        if name and realm then return name .. "-" .. realm end
        if name then return name end
    end
    if type(UnitName) == "function" then
        local ok, name = pcall(UnitName, "player")
        name = ok and Util.Str(name, 80) or nil
        if name then return name end
    end
    return "Unknown"
end

function Util.ShortName(name)
    name = Util.Str(name, 80)
    if not name then return "Unknown" end
    return name:gsub("%-.*$", "")
end

function Util.CleanPlayerName(name)
    name = Util.Str(name, 80)
    if not name then return nil end
    name = name:gsub("^%s+", ""):gsub("%s+$", "")
    local first, last = name:match("^(%S+) (%S+)$")
    if not first or #name > 40 then return nil end
    local wordPattern = "^[%a\128-\255][%a\128-\255'%-]*$"
    if not first:match(wordPattern) or not last:match(wordPattern) then return nil end
    return first .. " " .. last
end

function Util.NameKey(name)
    name = Util.Str(name, 80)
    if not name then return nil end
    name = name:gsub("^%s+", ""):gsub("%s+$", "")
    if name == "" then return nil end
    -- Keep the canonical key separate from the display name and whisper address.
    return string.lower(name):gsub("[%s%-]+", "")
end

function Util.PlayerKey()
    local name
    if type(UnitName) == "function" then
        -- Forever returns (firstname, surname) from UnitName and
        -- neither value alone is the display name; retail returns the full
        -- name in one value. Take both and rejoin so the key matches the
        -- "First Last" sender names used everywhere else.
        local ok, first, last = pcall(UnitName, "player")
        if ok then
            first = Util.Str(first, 80)
            last = Util.Str(last, 80)
            if first and last then name = first .. " " .. last
            elseif first then name = first end
        end
    end
    return Util.NameKey(name or Util.PlayerName())
end

function Util.IsPlayerName(candidate)
    local wanted = Util.NameKey(candidate)
    if not wanted then return false end
    local aliases = {}
    local function add(value)
        local key = Util.NameKey(value)
        if key then aliases[key] = true end
    end

    if type(UnitName) == "function" then
        local ok, name = pcall(UnitName, "player")
        if ok then add(name) end
    end
    add(Util.PlayerName())
    if type(UnitFullName) == "function" then
        local ok, name, realm = pcall(UnitFullName, "player")
        if ok then
            add(name)
            if name and realm and realm ~= "" then
                add(name .. " " .. realm)
                add(name .. "-" .. realm)
            end
        end
    end
    if type(GetUnitName) == "function" then
        local ok, fullName = pcall(GetUnitName, "player", true)
        if ok then add(fullName) end
    end
    return aliases[wanted] == true
end

function Util.PlayerIdentity(value)
    local address = Util.Str(value, 80)
    local display = address and Util.CleanPlayerName(address) or nil
    if not display then return nil end
    return {
        displayName = display,
        canonicalKey = Util.NameKey(display),
        whisperAddress = address,
    }
end

function Util.PlayerClassToken()
    if type(UnitClass) ~= "function" then return nil end
    local ok, _, class = pcall(UnitClass, "player")
    return ok and Util.Str(class, 20) or nil
end

function Util.IsMage()
    return Util.PlayerClassToken() == "MAGE"
end

function Util.Faction()
    if type(UnitFactionGroup) ~= "function" then return nil end
    local ok, faction = pcall(UnitFactionGroup, "player")
    faction = ok and Util.Str(faction, 20) or nil
    if faction == "Alliance" or faction == "Horde" then return faction end
    return nil
end

function Util.FactionCode()
    local faction = Util.Faction()
    if faction == "Alliance" then return "A" end
    if faction == "Horde" then return "H" end
    return ""
end

function Util.RealmName()
    if type(GetRealmName) == "function" then
        local ok, realm = pcall(GetRealmName)
        realm = ok and Util.Str(realm, 80) or nil
        if realm then return realm end
    end
    if type(GetNormalizedRealmName) == "function" then
        local ok, realm = pcall(GetNormalizedRealmName)
        realm = ok and Util.Str(realm, 80) or nil
        if realm then return realm end
    end
    -- No UnitFullName fallback. Forever has no realms and its
    -- UnitFullName second return value is the player's surname, so using it
    -- here printed "Realm identity: <surname>" and put the surname on the
    -- wire. A client without real realm data must report nil.
    return nil
end

-- Forever's substitute for a realm: the region name ("EU", "US", ...).
-- Display only; it never rides the wire and never feeds Ruleset().
function Util.RegionName()
    if type(GetCurrentRegionName) ~= "function" then return nil end
    local ok, region = pcall(GetCurrentRegionName)
    return ok and Util.Str(region, 20) or nil
end

-- Realm ruleset (EU/US + RP/PvP/PvE/HC) for helper-list matching.
-- WoW Forever has no realm, so this returns nil there and
-- Bootstrap only ever accepts GLOBAL helper entries; the
-- ruleset-specific path exists for realm-shaped clients.
function Util.Ruleset()
    local realm = Util.RealmName()
    if not realm then return nil end
    local lower = string.lower(realm):gsub("roleplay", "rp")
    local region = lower:match("eu") and "EU" or (lower:match("us") and "US" or nil)
    if not region then return nil end
    local rule
    if lower:match("rppvp") or lower:match("rp[%s%-]+pvp") then rule = "RPPvP"
    elseif lower:match("hardcore") or lower:match("%f[%a]hc%f[%A]") then rule = "HC"
    elseif lower:match("pvp") then rule = "PvP"
    elseif lower:match("pve") or lower:match("normal") then rule = "PvE"
    elseif lower:match("rp") then rule = "RP" end
    return rule and (region .. "-" .. rule) or nil
end

function Util.ZoneName()
    if type(GetZoneText) ~= "function" then return "Unknown" end
    local ok, zone = pcall(GetZoneText)
    return (ok and Util.Str(zone, ConstantsMod.ZoneMaxChars)) or "Unknown"
end

-- Combat-lockdown gate for UI mutations (frames, buttons, minimap toggles).
-- Follows the guarded pattern in Core/Mesh/Transport.lua: never assume the API
-- exists, and treat a failed lockdown query as "not locked" so behaviour
-- matches the rest of the codebase.
function Util.CanMutateUI()
    if type(InCombatLockdown) == "function" then
        local ok, locked = pcall(InCombatLockdown)
        if ok and locked then return false end
    end
    return true
end

-- After-combat queue: work that must not run during combat lockdown
-- (protected actions, Blizzard-frame mutations) runs immediately when
-- unlocked, or is stored under a key until PLAYER_REGEN_ENABLED. A
-- repeated request for the same key collapses into one run, so a
-- refresh storm cannot queue the same invite twice. The caller of
-- Util.FlushAfterCombat is MuberX.lua's PLAYER_REGEN_ENABLED handler.
local pendingAfterCombat = {}

function Util.AfterCombat(key, fn)
    if type(fn) ~= "function" then return false end
    if Util.CanMutateUI() then
        local ok = pcall(fn)
        return ok
    end
    pendingAfterCombat[key or tostring(fn)] = fn
    return true
end

function Util.FlushAfterCombat()
    local pending = pendingAfterCombat
    pendingAfterCombat = {}
    for _, fn in pairs(pending) do pcall(fn) end
end

-- Decimal-aware gold clamp. Prices may carry sub-gold fractions
-- (0.50g), so the value rounds to two decimals instead of flooring, then
-- clamps into [0, PriceMaxGold]. Non-numbers fall back (defaulting to 0).
function Util.ClampGold(value, fallback)
    local number = tonumber(value)
    if not number then number = fallback or 0 end
    number = math.floor(number * 100 + 0.5) / 100
    if number < 0 then number = 0 end
    if number > ConstantsMod.PriceMaxGold then number = ConstantsMod.PriceMaxGold end
    return number
end

-- The one price renderer for every display site. Whole gold stays
-- whole ("5g"); fractions always show two decimals ("0.50g"), so the
-- display never mixes decimal separators.
function Util.FormatGold(amount)
    local number = tonumber(amount)
    if not number then return "?" end
    if number == math.floor(number) then return tostring(math.floor(number)) end
    return string.format("%.2f", number)
end

-- The coloured display form of a gold amount (gold prefix,
-- FormatGold digits, "g" suffix, reset), the one form every
-- price label renders.
function Util.FormatGoldText(amount)
    return ConstantsMod.GoldCode .. Util.FormatGold(amount) .. "g|r"
end

-- The one free-price rule for Muber Eats: the stored price reads free
-- when it is empty, zero or unparseable. Both the rider's price text and
-- the driver's green FREE marker derive from it, so the offer side can
-- never disagree with what the rider hears.
function Util.MuberXEatsIsFree(price)
    local amount = tonumber(price)
    return not amount or amount <= 0
end

-- The price edit-box input filter. SetNumeric(true) blocks "." and
-- "," on Forever, so the boxes are plain edit boxes and this keeps the text
-- a gold amount while typing: digits plus at most one "." (a "," normalizes
-- to "."), at most two decimals, at most five characters. A trailing dot
-- survives ("0." is a valid intermediate state); SetPrice rejects anything
-- that is not a number at commit time.
function Util.SanitizeGoldText(text)
    text = tostring(text or "")
    text = text:gsub(",", ".")
    text = text:gsub("[^0-9.]", "")
    local firstDot = text:find(".", 1, true)
    if firstDot then
        local intPart = text:sub(1, firstDot - 1)
        local fracPart = text:sub(firstDot + 1):gsub("%.", "")
        text = intPart .. "." .. fracPart:sub(1, 2)
    end
    if #text > 5 then text = text:sub(1, 5) end
    return text
end

-- The driver note normalizer. One plain-text line: control characters
-- become spaces, whitespace runs collapse, both ends trim, and the result caps
-- at NoteMaxChars (a truncated tail space trims too). Empty means "no note".
-- Both Services.SetNote (at commit) and Database.Initialize (at load) call it,
-- so a stored note always has the shape a typed one would.
function Util.SanitizeNote(text)
    text = Util.Plain(text)
    if type(text) ~= "string" then return "" end
    text = text:gsub("[%c]", " "):gsub("%s+", " ")
    if text:sub(1, 1) == " " then text = text:sub(2) end
    if text:sub(-1) == " " then text = text:sub(1, -2) end
    local max = ConstantsMod.NoteMaxChars
    if #text > max then
        text = text:sub(1, max)
        if text:sub(-1) == " " then text = text:sub(1, -2) end
    end
    return text
end
