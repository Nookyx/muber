-- Mage portal service logic: learned spells, offers and listings.
-- Booking flow lives in Services/Bookings.lua and request sounds in
-- Services/Sounds.lua; both are re-exported here. Network
-- transport/discovery lives in Core/Mesh and is not coupled to the UI.
local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

local Services = NS.Module("Services.PortalServices", { "Core.Constants", "Core.Util", "Core.Database", "Core.Protocol", "Core.Mesh.Transport", "Core.Mesh.Presence", "Core.Mesh.Discovery" }, { "Core.Mesh.Beacons", "UI.MainFrame" })
NS.Services = Services
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local ProtocolMod = NS.Mod("Core.Protocol")
local ChannelMod = NS.Mod("Core.Mesh.Channel")
local PresenceMod = NS.Mod("Core.Mesh.Presence")
local DiscoveryMod = NS.Mod("Core.Mesh.Discovery")

local function IsSpellLearned(spellID)
    local spellBook = C_SpellBook
    local apis = {}
    if spellBook and type(spellBook.IsSpellKnown) == "function" then apis[#apis + 1] = spellBook.IsSpellKnown end
    if spellBook and type(spellBook.IsSpellInSpellBook) == "function" then apis[#apis + 1] = spellBook.IsSpellInSpellBook end
    if type(IsSpellKnown) == "function" then apis[#apis + 1] = IsSpellKnown end
    if type(IsPlayerSpell) == "function" then apis[#apis + 1] = IsPlayerSpell end
    for _, api in ipairs(apis) do
        local ok, known = pcall(api, spellID)
        if ok and known ~= nil then return not not known end
    end
    return nil
end

function Services.InitializeLearnedPortals()
    if not MuberXDB or not UtilMod.IsMage() then return end
    for _, portal in ipairs(ConstantsMod.Portals) do
        if portal.faction == UtilMod.Faction() and MuberXDB.destinations[portal.code] == nil then
            if IsSpellLearned(portal.spellID) == true then MuberXDB.destinations[portal.code] = true end
        end
    end
end

function Services.IsPortalLearned(portal)
    if not portal then return false end
    return IsSpellLearned(portal.spellID)
end

function Services.EnabledPortals()
    local enabled = {}
    if not MuberXDB then return enabled end
    for _, portal in ipairs(ConstantsMod.Portals) do
        if portal.faction == UtilMod.Faction() and MuberXDB.destinations[portal.code] then
            if IsSpellLearned(portal.spellID) ~= false then enabled[#enabled + 1] = portal end
        end
    end
    return enabled
end

-- The rune-aware offering guard. A Portal cast consumes one Rune
-- of Portals, so advertising with an empty bag takes requests the
-- driver cannot fulfill. The guard is runtime-only: MuberXDB.online
-- stays the driver's intent, and the paused flag only suppresses
-- advertising (beacons and new requests) while the bag holds zero
-- runes. The single persisted switch is settings.runeGuard.
local runePaused = false
local runeBand -- "high" (> 3), "low" (1-3), "zero", or nil before any read

-- The Rune of Portals bag count, guarded like the header's read:
-- a missing or erroring item API reads 0. The second return
-- distinguishes an unreadable API from a genuine zero, so the
-- guard never pauses on a failed read.
function Services.RuneCount()
    if type(C_Item) ~= "table" or type(C_Item.GetItemCount) ~= "function" then
        return 0, false
    end
    local ok, value = pcall(C_Item.GetItemCount, ConstantsMod.RuneOfPortalsId)
    value = UtilMod.Plain(ok and value or nil)
    if type(value) == "number" and value >= 0 then return value, true end
    return 0, false
end

function Services.RuneGuardEnabled()
    if not MuberXDB or type(MuberXDB.settings) ~= "table" then return true end
    return MuberXDB.settings.runeGuard ~= false
end

function Services.RunePaused()
    return runePaused == true
end

local function ResetRuneGuard()
    runePaused = false
    runeBand = nil
end

local function RuneBandFor(count)
    if count == 0 then return "zero" end
    if count <= 3 then return "low" end
    return "high"
end

-- Re-evaluate the guard against the live bag count. Prints only on
-- band transitions, so BAG_UPDATE bursts never spam: entering the
-- low band warns once, entering zero pauses and explains, and a
-- restock resumes. Called on BAG_UPDATE, on starting offering, on
-- login refresh, and when the opt-out switch changes.
function Services.EvaluateRuneGuard()
    if not MuberXDB then return end
    if not Services.RuneGuardEnabled() or not UtilMod.IsMage() or not MuberXDB.online
        or #Services.EnabledPortals() == 0 then
        local wasPaused = runePaused
        ResetRuneGuard()
        -- Turning the guard off while paused re-advertises at once;
        -- BroadcastListing itself refuses when not online.
        if wasPaused then Services.BroadcastListing(true) end
        return
    end
    local count, readable = Services.RuneCount()
    if not readable then return end
    local band = RuneBandFor(count)
    local previousBand, wasPaused = runeBand, runePaused
    if count == 0 then
        if not wasPaused then
            runePaused = true
            -- Withdraw the listing at once instead of letting it
            -- wait out the listing TTL on peers; a first evaluation
            -- at zero (starting offering) never advertised, so no
            -- offline beacon is owed.
            if previousBand ~= nil and previousBand ~= "zero" then
                Services.BroadcastOffline(true, "RUNES")
            end
            UtilMod.Print("Out of Runes of Portals: portal advertising is paused and new requests will be refused. It resumes automatically when you buy more Runes of Portals.")
        end
    elseif wasPaused then
        runePaused = false
        Services.BroadcastListing(true)
        UtilMod.Print("Runes of Portals restocked: portal advertising resumed.")
    elseif band == "low" and previousBand ~= "low" then
        UtilMod.Print("Low on Runes of Portals: " .. count .. " left. Offering continues, but it pauses automatically at zero.")
    end
    runeBand = band
end

function Services.PortalPrice(portalCode)
    if MuberXDB.free then return 0 end
    local price = MuberXDB.prices[portalCode]
    if price == nil then price = MuberXDB.defaultPrice end
    return UtilMod.ClampGold(price, MuberXDB.defaultPrice)
end

function Services.PortalSummary()
    local parts = {}
    for _, portal in ipairs(Services.EnabledPortals()) do
        parts[#parts + 1] = portal.code .. ":" .. tostring(Services.PortalPrice(portal.code))
    end
    return table.concat(parts, ",")
end

-- The value side accepts digits plus dots so sub-gold prices
-- ("SW:0.5") survive the wire. Old clients still use "^([%u]+):(%d+)$" and
-- simply drop decimal entries: graceful degradation, not a break.
local function ParsePortalSummary(summary)
    local prices, faction = {}, UtilMod.Faction()
    for entry in (tostring(summary or "") .. ","):gmatch("(.-),") do
        local code, price = entry:match("^([%u]+):([%d.]+)$")
        local portal = code and ConstantsMod.PortalByCode[code]
        local amount = price and tonumber(price)
        if portal and amount and portal.faction == faction then prices[code] = UtilMod.ClampGold(amount, 0) end
    end
    return prices
end

-- The single writer for the lifetime stats counters. The section and
-- the per-city row are created on first use, so the Stats tab never has to
-- defend against a missing table; unknown portal codes are ignored.
function Services.BumpStats(sectionName, field, portalCode, amount)
    if type(MuberXDB) ~= "table" then return end
    local stats = MuberXDB.stats
    if type(stats) ~= "table" then return end
    amount = tonumber(amount) or 1
    local section = stats[sectionName]
    if type(section) ~= "table" then section = {}; stats[sectionName] = section end
    section[field] = (tonumber(section[field]) or 0) + amount
    -- Per-day bucket for the Stats "today" line: keyed by calendar
    -- day, capped at 60 days (oldest dropped) so the save stays small.
    if type(os) == "table" and type(os.date) == "function" then
        local ok, day = pcall(os.date, "%Y-%m-%d")
        if ok and type(day) == "string" then
            local byDay = type(MuberXDB.statsByDay) == "table" and MuberXDB.statsByDay or {}
            MuberXDB.statsByDay = byDay
            local bucket = type(byDay[day]) == "table" and byDay[day] or {}
            byDay[day] = bucket
            bucket[sectionName .. "." .. field] = (tonumber(bucket[sectionName .. "." .. field]) or 0) + amount
            local count = 0 for _ in pairs(byDay) do count = count + 1 end
            if count > 60 then
                local oldest
                for key in pairs(byDay) do if not oldest or key < oldest then oldest = key end end
                if oldest then byDay[oldest] = nil end
            end
        end
    end
    local portal = portalCode and ConstantsMod.PortalByCode[portalCode]
    if not portal then return end
    local perCity = type(section.perCity) == "table" and section.perCity or {}
    section.perCity = perCity
    local row = type(perCity[portalCode]) == "table" and perCity[portalCode] or {}
    perCity[portalCode] = row
    row[field] = (tonumber(row[field]) or 0) + amount
end

function Services.BroadcastListing(quiet, channelOnly)
    if not MuberXDB or not MuberXDB.online or not UtilMod.IsMage() or Services.RunePaused() then return false end
    local ok, reason = NS.Mod("Core.Mesh.Beacons").SendBeacon(true, channelOnly)
    if not ok and not quiet then
        UtilMod.Print("MuberX couldn't send its portal beacon: " .. tostring(reason or "no route is available") .. ".")
    end
    return ok, reason
end

function Services.BroadcastOffline(quiet, reason)
    if not MuberXDB then return false end
    local ok = NS.Mod("Core.Mesh.Beacons").SendOffline(reason)
    if not ok and not quiet then UtilMod.Print("MuberX couldn't send an offline beacon; listings will expire automatically.") end
    return ok
end

function Services.ScanForDrivers()
    if not UtilMod.Faction() then
        UtilMod.Print("Faction is not available yet. Try again after entering the world.")
        return false
    end
    -- Keep valid current drivers until they expire; scan adds fresh results instead
    -- of briefly emptying the directory while the network replies arrive.
    local channelOK = NS.Mod("Core.Mesh.Beacons").PingChannel(true)
    local knownPeers = DiscoveryMod.QueryKnown()

    if channelOK then
        if knownPeers > 0 then
            UtilMod.Print("Asking other MuberX players to refresh their portal listings and checking in with " .. knownPeers .. " players you already know.")
        else
            UtilMod.Print("Asking other MuberX players to refresh their portal listings.")
        end
    elseif knownPeers > 0 then
        UtilMod.Print("You're not connected yet, so this only checks in with " .. knownPeers .. " players you already know. MuberX will reconnect on its own.")
    else
        UtilMod.Print("You're not connected yet and there is nobody to check in with. MuberX will reconnect on its own and keep looking for listings.")
    end
    NS.Mod("UI.MainFrame"):Refresh()
    return channelOK or knownPeers > 0
end

function Services.ReceiveBeacon(sender, fields, distribution)
    local faction, version, channelFlag = fields[3], fields[4], fields[5]
    local zone, summary = fields[6], fields[7]
    if faction ~= UtilMod.FactionCode() then return end
    local prices = ParsePortalSummary(summary)
    if next(prices) == nil then return end

    local identity = UtilMod.PlayerIdentity(sender)
    if not identity then return end
    -- The additive Muber Eats tail. Field 8 is food, field 9
    -- water: "" (or absent) means the driver offers nothing, "0" means free.
    -- Field 10 is the driver's single global note: "" (or absent)
    -- means no note. Field 11 is the driver's average rating (absent with no
    -- reviews): the Favorites rows show it while the listing stands. The
    -- listing table is replaced wholesale, so a withdrawn offer or note
    -- simply disappears from the listing on the next beacon.
    local food, water, note = fields[8], fields[9], fields[10]
    NS.State.listings[identity.canonicalKey] = {
        name = identity.displayName, canonicalKey = identity.canonicalKey,
        whisperAddress = identity.whisperAddress,
        faction = faction, version = version or "?",
        zone = zone or "Unknown", prices = prices, seen = UtilMod.Now(),
        via = distribution, channelFlag = channelFlag == "1",
        food = (type(food) == "string" and food ~= "") and food or nil,
        water = (type(water) == "string" and water ~= "") and water or nil,
        note = (type(note) == "string" and note ~= "") and note or nil,
        rating = tonumber(fields[11]),
        ratingCount = tonumber(fields[12]),
    }
    DiscoveryMod.RememberDriver(sender, distribution, sender)
    NS.Mod("UI.MainFrame"):RequestRefresh()
end

function Services.ReceiveOffline(sender, fields, distribution)
    if fields[3] ~= UtilMod.FactionCode() then return end
    local identity = UtilMod.PlayerIdentity(sender)
    local hadListing = identity ~= nil and NS.State.listings[identity.canonicalKey] ~= nil
    if identity then NS.State.listings[identity.canonicalKey] = nil end
    -- A reason says why the listing vanished; a pending request is
    -- never settled by X, since the driver can still accept it.
    if hadListing and fields[4] == "RUNES" then
        UtilMod.Print(UtilMod.ShortName(sender) .. " paused offering: out of Runes of Portals. " ..
            "Any request you already sent is still on their list and can still be accepted.")
    elseif hadListing and fields[4] == "OFF" then
        UtilMod.Print(UtilMod.ShortName(sender) .. " stopped offering portals. " ..
            "Any request you already sent is still on their list and can still be accepted.")
    end
    DiscoveryMod.ForgetDriver(sender)
    NS.Mod("UI.MainFrame"):RequestRefresh()
end


function Services.SetOnline(enabled)
    if enabled then
        -- /muberx on (or the Start offering button) also re-joins
        -- MuberXMesh after an explicit /muberx disconnect. Reconnect is a
        -- no-op when the client is already on the channel.
        ChannelMod.Reconnect()
        -- Being connected to the MuberX network does not require having portals.
        -- The network peer can help discovery even before learning Portal spells.
        local _, presenceAnnounced = PresenceMod.SetEnabled(true)
        local networkMessage = presenceAnnounced and "MuberX presence announced." or "MuberX presence enabled; it will announce when a network route is available."
        if not UtilMod.IsMage() then
            MuberXDB.online = false
            UtilMod.Print(networkMessage .. " Portal advertising is Mage-only; you can still find drivers and participate in peer discovery.")
            NS.Mod("UI.MainFrame"):Refresh()
            return true
        end
        if #Services.EnabledPortals() == 0 then
            MuberXDB.online = false
            UtilMod.Print(networkMessage .. " No learned portal spells are enabled, so you're a network peer but not listed as a portal driver.")
            NS.Mod("UI.MainFrame"):Refresh()
            return true
        end

        MuberXDB.online = true
        -- Fresh start: any guard state from a previous offering
        -- session is stale. Evaluate against the live bag before
        -- advertising, so starting at zero pauses instead of
        -- broadcasting a listing the driver cannot fulfill (the
        -- zero warning is the explanation; no beacon goes out).
        ResetRuneGuard()
        Services.EvaluateRuneGuard()
        if not Services.RunePaused() then
            local ok, reason = Services.BroadcastListing(true)
            if ok then
                UtilMod.Print("You're online and advertising portals. MuberX network presence and peer discovery are active.")
            else
                UtilMod.Print("Portal service is enabled. MuberX will advertise when a network route becomes available. " .. tostring(reason or ""))
            end
        end
    else
        if MuberXDB.online then Services.BroadcastOffline(true, "OFF") end
        MuberXDB.online = false
        ResetRuneGuard()
        UtilMod.Print("Portal advertising stopped. Your MuberX network connection remains active, so you can still find portals.")
    end
    NS.Mod("UI.MainFrame"):Refresh()
    return true
end

function Services.Disconnect()
    if MuberXDB.online then Services.BroadcastOffline(true, "OFF") end
    MuberXDB.online = false
    PresenceMod.SetEnabled(false)
    -- Leave the channel too, so the status indicator drops to
    -- offline and the client stops seeing MuberXMesh traffic. /muberx on
    -- re-joins (Services.SetOnline calls Channel.Reconnect).
    ChannelMod.Disconnect()
    UtilMod.Print("Disconnected from the MuberX network. Type /muberx on to re-join and offer portals.")
    NS.Mod("UI.MainFrame"):Refresh()
    return true
end

function Services.SetDestination(portalCode, enabled)
    local portal = ConstantsMod.PortalByCode[portalCode]
    if not portal or portal.faction ~= UtilMod.Faction() then return false end
    if enabled and Services.IsPortalLearned(portal) == false then
        UtilMod.Print("You haven't learned Portal: " .. portal.name .. ". It won't be advertised.")
        return false
    end
    MuberXDB.destinations[portalCode] = not not enabled
    if MuberXDB.online then
        if #Services.EnabledPortals() == 0 then
            Services.BroadcastOffline(true, "OFF")
            MuberXDB.online = false
            UtilMod.Print("No portals remain enabled; you've been taken offline.")
        else
            Services.BroadcastListing(true)
        end
    end
    NS.Mod("UI.MainFrame"):Refresh()
    return true
end

-- Shared validation for the gold price setters: a missing,
-- negative or over-cap amount prints the one error line and
-- returns nil; a valid amount is clamped to two decimals.
local function ValidateGoldPrice(amount)
    local price = tonumber(amount)
    if not price or price < 0 or price > ConstantsMod.PriceMaxGold then
        UtilMod.Print("Enter a gold price from 0 to " .. UtilMod.FormatGold(ConstantsMod.PriceMaxGold) ..
            " (up to two decimals, e.g. 0.50).")
        return nil
    end
    return UtilMod.ClampGold(price)
end

function Services.SetPrice(portalCode, amount)
    local price = ValidateGoldPrice(amount)
    if not price then return false end
    if portalCode and ConstantsMod.PortalByCode[portalCode] then
        MuberXDB.prices[portalCode] = price
        UtilMod.Print(ConstantsMod.PortalByCode[portalCode].name .. " price set to " .. UtilMod.FormatGold(price) .. "g.")
    else
        MuberXDB.defaultPrice = price
        UtilMod.Print("Default portal price set to " .. UtilMod.FormatGold(price) .. "g.")
    end
    if MuberXDB.online then Services.BroadcastListing(true) end
    NS.Mod("UI.MainFrame"):Refresh()
    return true
end

-- Drop a portal's own price so it falls back to the default again.
-- The UI never writes MuberXDB.prices itself; this is the only reset path.
function Services.ResetPrice(portalCode)
    if not portalCode or not ConstantsMod.PortalByCode[portalCode] then return false end
    MuberXDB.prices[portalCode] = nil
    UtilMod.Print(ConstantsMod.PortalByCode[portalCode].name .. " price reset to the default (" ..
        UtilMod.FormatGold(MuberXDB.defaultPrice) .. "g).")
    if MuberXDB.online then Services.BroadcastListing(true) end
    NS.Mod("UI.MainFrame"):Refresh()
    return true
end

-- The free-portals switch. Checking it sets the default price field
-- to 0 (and broadcasts it); the previous default is stashed in the
-- DB so unchecking restores it, reload included.
-- Shared free-switch mechanics: checking zeroes the price field
-- (stashing the previous default so unchecking restores it, reload
-- included); unchecking restores the stash or the 1g default.
local function SetFreeSwitch(enabled, switchKey, stashKey, priceKey, onText, offText)
    local enabled = not not enabled
    if enabled and not MuberXDB[switchKey] then
        MuberXDB[stashKey] = MuberXDB[priceKey]
        MuberXDB[priceKey] = 0
    elseif not enabled and MuberXDB[switchKey] then
        MuberXDB[priceKey] = MuberXDB[stashKey] or 1
        MuberXDB[stashKey] = nil
    end
    MuberXDB[switchKey] = enabled
    if MuberXDB.online then Services.BroadcastListing(true) end
    UtilMod.Print(enabled and onText or offText)
    NS.Mod("UI.MainFrame"):Refresh()
end

function Services.SetFree(enabled)
    SetFreeSwitch(enabled, "free", "freeStashDefaultPrice", "defaultPrice",
        "All listed portals are now free.", "Paid portal prices are active.")
end

-- The effective Muber Eats price for one kind: the own price string
-- when non-empty, else the eats default price (a number). Every eats
-- price reader (wire, FREE markers, request rows) goes through this,
-- so an empty box means the default everywhere.
-- The kind-to-key mapping shared by the Muber Eats readers and
-- setters: returns priceKey, offerKey, label, or nil for an
-- unknown kind.
local function EatsKeys(kind)
    if kind == "food" then return "foodPrice", "offerFood", "Food" end
    if kind == "water" then return "waterPrice", "offerWater", "Water" end
    return nil
end

function Services.EatsPrice(kind)
    local priceKey = EatsKeys(kind)
    if not priceKey then return nil end
    local own = MuberXDB[priceKey]
    if type(own) == "string" and own ~= "" then return own end
    return MuberXDB.eatsDefaultPrice
end

-- The Muber Eats default price: the fallback for an empty own-price
-- box. Same commit rules as the portal default (SetPrice(nil, ...)).
function Services.SetEatsDefaultPrice(text)
    local price = ValidateGoldPrice(text)
    if not price then return false end
    MuberXDB.eatsDefaultPrice = price
    UtilMod.Print("Default Muber Eats price set to " .. UtilMod.FormatGold(MuberXDB.eatsDefaultPrice) .. "g.")
    if MuberXDB.online then Services.BroadcastListing(true) end
    NS.Mod("UI.MainFrame"):Refresh()
    return true
end

-- The Muber Eats free switch, mirroring SetFree: checking sets the
-- eats default price field to 0 (and broadcasts it); unchecking
-- restores the stashed previous default.
function Services.SetEatsFree(enabled)
    SetFreeSwitch(enabled, "eatsFree", "eatsFreeStashDefaultPrice", "eatsDefaultPrice",
        "All offered Muber Eats are now free.", "Paid Muber Eats prices are active.")
end

-- The Muber Eats offer switches (kind "food" or "water"). An empty
-- price box falls back to the eats default price (Services.EatsPrice);
-- unchecking keeps the price string for the next check. The beacon
-- tail carries the offers; riders request them per booking through
-- RequestPortal's Muber Eats flag.
function Services.SetMuberXEats(kind, offered)
    local _, offerKey, label = EatsKeys(kind)
    if not offerKey then return false end
    MuberXDB[offerKey] = not not offered
    if MuberXDB.online then Services.BroadcastListing(true) end
    UtilMod.Print(MuberXDB[offerKey] and (label .. " will be offered with the portal service.")
        or (label .. " offer withdrawn."))
    NS.Mod("UI.MainFrame"):Refresh()
    return true
end

-- The Muber Eats offer price. The raw sanitized text stores (not a
-- FormatGold rendering), so "2.5" never becomes "2.50"; an empty box means
-- free and the wire renders it as "0" when the offer stands.
function Services.SetMuberXEatsPrice(kind, text)
    local priceKey = EatsKeys(kind)
    if not priceKey then return false end
    MuberXDB[priceKey] = UtilMod.SanitizeGoldText(text)
    if MuberXDB.online then Services.BroadcastListing(true) end
    NS.Mod("UI.MainFrame"):Refresh()
    return true
end

-- The single global driver note. SanitizeNote is the one writer
-- (whitespace collapse, 48-char cap), so what the rider hears always matches
-- what the driver typed minus control noise. The note rides the beacon's
-- field 10; an empty note rides nothing. Returns false only if the DB is
-- missing (should never happen after Initialize).
function Services.SetNote(text)
    if not MuberXDB then return false end
    MuberXDB.note = UtilMod.SanitizeNote(text)
    if MuberXDB.online then Services.BroadcastListing(true) end
    UtilMod.Print(MuberXDB.note ~= "" and "Driver note saved." or "Driver note cleared.")
    NS.Mod("UI.MainFrame"):Refresh()
    return true
end

-- Favorites are local-only: a NameKey-keyed table of
-- { name = display name, note = private note } records that never rides the
-- wire. IsFavorite is the read side; ToggleFavorite is the write side for
-- both the Find-tab row toggle and the Favorites tab's remove button.
function Services.IsFavorite(name)
    local key = name and UtilMod.NameKey(name)
    return not not (key and MuberXDB and MuberXDB.favorites and MuberXDB.favorites[key])
end

function Services.ToggleFavorite(name)
    if not MuberXDB or not name or name == "" then return false end
    local key = UtilMod.NameKey(name)
    if not key then return false end
    if MuberXDB.favorites[key] then
        MuberXDB.favorites[key] = nil
        UtilMod.Print("Removed " .. name .. " from your favorites.")
    else
        MuberXDB.favorites[key] = { name = name, note = "" }
        UtilMod.Print("Added " .. name .. " to your favorites.")
    end
    NS.Mod("UI.MainFrame"):Refresh()
    return true
end

-- The per-favorite private note. SanitizeNote is the cap writer, same as the
-- global driver note. Returns false when the driver is not a favorite (the
-- note has nowhere to live) or the DB is missing.
function Services.SetFavoriteNote(name, text)
    if not MuberXDB then return false end
    local key = name and UtilMod.NameKey(name)
    local record = key and MuberXDB.favorites[key]
    if not record then return false end
    record.note = UtilMod.SanitizeNote(text)
    NS.Mod("UI.MainFrame"):Refresh()
    return true
end

-- The live state of one favorite, read from the same tables the Find list
-- uses: a fresh listing means the driver is offering right now and carries
-- the zone and the average rating the beacon rode; a fresh presence entry
-- means the driver is online even without a standing offer. The Favorites
-- tab renders from this; a field stays nil (or false) when nothing is
-- known, so the rows hide what they cannot ground.
function Services.FavoriteState(name)
    local key = UtilMod.NameKey(name)
    local now = UtilMod.Now()
    local state = { online = false, offering = false }
    local listing = key and NS.State and NS.State.listings and NS.State.listings[key]
    if listing then
        -- The click-to-whisper target while a listing stands, fresh or not.
        state.whisperAddress = listing.whisperAddress
        local ttl = ConstantsMod.ListingTTLFor(listing)
        if now - (listing.seen or 0) <= ttl then
            state.online, state.offering = true, true
            state.zone = listing.zone
            state.rating = tonumber(listing.rating)
        end
    end
    if not state.online then
        local presence = key and NS.State and NS.State.presence and NS.State.presence[key]
        if presence and now - (presence.seen or 0) <= ConstantsMod.PresenceTTL then
            state.online = true
            state.zone = presence.zone
        end
    end
    return state
end

function Services.PruneListings()
    if not NS.State or not NS.State.listings then return end
    local now, changed = UtilMod.Now(), false
    for name, listing in pairs(NS.State.listings) do
        local ttl = ConstantsMod.ListingTTLFor(listing)
        if now - (listing.seen or 0) > ttl then NS.State.listings[name] = nil; changed = true end
    end
    if changed then NS.Mod("UI.MainFrame"):Refresh() end
end

function Services.ListingsSorted()
    local result, now = {}, UtilMod.Now()
    for _, listing in pairs(NS.State.listings or {}) do
        local ttl = ConstantsMod.ListingTTLFor(listing)
        if now - (listing.seen or 0) <= ttl then result[#result + 1] = listing end
    end
    table.sort(result, function(a, b) return tostring(a.canonicalKey or UtilMod.NameKey(a.name) or "") < tostring(b.canonicalKey or UtilMod.NameKey(b.name) or "") end)
    return result
end

-- The Request a Ride tab order. Nearby drivers first (listing.zone
-- equals the rider's zone; both are GetZoneText() results, so they match
-- whenever both clients share a game language), then the chosen sort
-- key inside each zone group, so the list always renders one
-- "In your zone" block then one "Elsewhere" block. Cheapest (the
-- default) sorts by the filtered city's price when filterCode is set,
-- else the lowest price the listing offers; FREE = 0 is cheapest.
-- Highest rated sorts by rating, then price; unrated drivers rank
-- below any numeric average. Name sorts by the name key. Every key
-- falls back to the name key so rows stay stable between beacon
-- refreshes. filterCode narrows the list to drivers offering that
-- portal. The UI never sorts or compares zones itself.
function Services.ListingsForFinder(filterCode, sortKey)
    local result, now = {}, UtilMod.Now()
    local zone = UtilMod.ZoneName()
    for _, listing in pairs(NS.State.listings or {}) do
        local ttl = ConstantsMod.ListingTTLFor(listing)
        if now - (listing.seen or 0) <= ttl then
            local prices = listing.prices or {}
            if not filterCode or prices[filterCode] ~= nil then
                result[#result + 1] = listing
            end
        end
    end
    local function lowestPrice(listing)
        local prices = listing.prices or {}
        if filterCode then return prices[filterCode] end
        local lowest
        for _, price in pairs(prices) do
            if lowest == nil or price < lowest then lowest = price end
        end
        return lowest
    end
    local function nameKey(listing)
        return tostring(listing.canonicalKey or UtilMod.NameKey(listing.name) or "")
    end
    table.sort(result, function(a, b)
        local nearA, nearB = (a.zone == zone) and 0 or 1, (b.zone == zone) and 0 or 1
        if nearA ~= nearB then return nearA < nearB end
        if sortKey == "Highest rated" then
            local ratingA, ratingB = a.rating or -1, b.rating or -1
            if ratingA ~= ratingB then return ratingA > ratingB end
        elseif sortKey == "Name" then
            return nameKey(a) < nameKey(b)
        end
        local priceA, priceB = lowestPrice(a), lowestPrice(b)
        if priceA ~= priceB then return (priceA or math.huge) < (priceB or math.huge) end
        return nameKey(a) < nameKey(b)
    end)
    return result
end

function Services.PendingIncoming()
    local result = {}
    for _, request in ipairs(MuberXDB.incoming or {}) do
        if request.status == "New" then result[#result + 1] = request end
    end
    return result
end

-- Accepted rides stay visible on Offer Rides until cancel or
-- completion moves them on; the reader mirrors PendingIncoming.
function Services.ActiveIncoming()
    local result = {}
    for _, request in ipairs(MuberXDB.incoming or {}) do
        if request.status == "Accepted" then result[#result + 1] = request end
    end
    return result
end

-- Completed rides with an open rating opportunity: unrated and
-- not skipped. Rated and skipped records have left the rating
-- surface, so the Completed group only shows these.
function Services.CompletedIncoming()
    local result = {}
    for _, request in ipairs(MuberXDB.incoming or {}) do
        if request.status == "Completed" and not request.reviewed and not request.reviewSkipped then
            result[#result + 1] = request
        end
    end
    return result
end

-- Re-exports for the split modules. The forwarders resolve the target
-- module at call time, so Services keeps one stable entry surface
-- regardless of load order.
function Services.ResolveRequestSoundKit()
    return NS.Mod("Services.Sounds").ResolveRequestSoundKit()
end

function Services.PlayRequestSound()
    return NS.Mod("Services.Sounds").PlayRequestSound()
end

function Services.PlaySoundTest(kit)
    return NS.Mod("Services.Sounds").PlaySoundTest(kit)
end

function Services.ResolveAcceptSoundKit()
    return NS.Mod("Services.Sounds").ResolveAcceptSoundKit()
end

function Services.ResolveDeclineSoundKit()
    return NS.Mod("Services.Sounds").ResolveDeclineSoundKit()
end

function Services.PlayResponseSound(status)
    return NS.Mod("Services.Sounds").PlayResponseSound(status)
end

function Services.PlayResponseSoundTest(kit)
    return NS.Mod("Services.Sounds").PlayResponseSoundTest(kit)
end

function Services.HandleBookingMessage(sender, fields)
    return NS.Mod("Services.Bookings").HandleBookingMessage(sender, fields)
end

function Services.HandleReview(sender, fields)
    return NS.Mod("Services.Bookings").HandleReview(sender, fields)
end

function Services.HasPendingOutgoing(sender, portalCode)
    return NS.Mod("Services.Bookings").HasPendingOutgoing(sender, portalCode)
end

function Services.RequestPortal(driver, portalCode, muberxXEats)
    return NS.Mod("Services.Bookings").RequestPortal(driver, portalCode, muberxXEats)
end

function Services.ReplyToRequest(requestOrIndex, accept, reasonCode)
    return NS.Mod("Services.Bookings").ReplyToRequest(requestOrIndex, accept, reasonCode)
end

function Services.InviteRider(request)
    return NS.Mod("Services.Bookings").InviteRider(request)
end

function Services.InviteName(name)
    return NS.Mod("Services.Bookings").InviteName(name)
end

function Services.HasCancellableBooking(sender, portalCode)
    return NS.Mod("Services.Bookings").HasCancellableBooking(sender, portalCode)
end

function Services.CancelOutgoingRequest(driver, portalCode)
    return NS.Mod("Services.Bookings").CancelOutgoingRequest(driver, portalCode)
end

function Services.CancelIncomingRide(requestOrIndex)
    return NS.Mod("Services.Bookings").CancelIncomingRide(requestOrIndex)
end

function Services.HasCompletableBooking(sender, portalCode)
    return NS.Mod("Services.Bookings").HasCompletableBooking(sender, portalCode)
end

function Services.CompleteIncomingRide(requestOrIndex)
    return NS.Mod("Services.Bookings").CompleteIncomingRide(requestOrIndex)
end

function Services.RemoveCompletedRide(request)
    return NS.Mod("Services.Bookings").RemoveCompletedRide(request)
end

function Services.ExpireStaleRequests()
    return NS.Mod("Services.Bookings").ExpireStaleRequests()
end

function Services.SendReview(rating)
    return NS.Mod("Services.Bookings").SendReview(rating)
end

function Services.SkipReview()
    return NS.Mod("Services.Bookings").SkipReview()
end

function Services.SkipAllReviews()
    return NS.Mod("Services.Bookings").SkipAllReviews()
end

function Services.SendRiderReview(request, rating)
    return NS.Mod("Services.Bookings").SendRiderReview(request, rating)
end

function Services.HandleRiderReview(sender, fields)
    return NS.Mod("Services.Bookings").HandleRiderReview(sender, fields)
end

function Services.WatchMoneyReset()
    return NS.Mod("Services.Bookings").WatchMoneyReset()
end

function Services.OnPlayerMoney()
    return NS.Mod("Services.Bookings").OnPlayerMoney()
end

function Services.OnSystemMessage(message)
    return NS.Mod("Services.Bookings").OnSystemMessage(message)
end
