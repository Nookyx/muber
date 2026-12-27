-- Mage portal service logic: learned spells, offers, listings and bookings.
-- Network transport/discovery lives in Core/Net and is not coupled to the UI.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local Services = NS.Module("Services.PortalServices", { "Core.Constants", "Core.Util", "Core.Database", "Core.Protocol", "Core.Net.Transport", "Core.Net.Presence", "Core.Net.Discovery" }, { "Core.Net.Beacons", "UI.MainFrame" })
NS.Services = Services
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local ProtocolMod = NS.Mod("Core.Protocol")
local TransportMod = NS.Mod("Core.Net.Transport")
local PresenceMod = NS.Mod("Core.Net.Presence")
local DiscoveryMod = NS.Mod("Core.Net.Discovery")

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
    if not MuberDB or not UtilMod.IsMage() then return end
    for _, portal in ipairs(ConstantsMod.Portals) do
        if portal.faction == UtilMod.Faction() and MuberDB.destinations[portal.code] == nil then
            if IsSpellLearned(portal.spellID) == true then MuberDB.destinations[portal.code] = true end
        end
    end
end

function Services.IsPortalLearned(portal)
    if not portal then return false end
    return IsSpellLearned(portal.spellID)
end

function Services.EnabledPortals()
    local enabled = {}
    if not MuberDB then return enabled end
    for _, portal in ipairs(ConstantsMod.Portals) do
        if portal.faction == UtilMod.Faction() and MuberDB.destinations[portal.code] then
            if IsSpellLearned(portal.spellID) ~= false then enabled[#enabled + 1] = portal end
        end
    end
    return enabled
end

function Services.PortalPrice(portalCode)
    if MuberDB.free then return 0 end
    local price = MuberDB.prices[portalCode]
    if price == nil then price = MuberDB.defaultPrice end
    return UtilMod.ClampGold(price, MuberDB.defaultPrice)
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

local function SendWhisper(target, fields, key, onDone, onFail)
    return TransportMod.SendWhisper(target, fields, key, onDone, onFail)
end

-- All addon protocol traffic uses the shared throttled addon-message outbox;
-- Muber never carries protocol data in a normal chat line or a text-encoded
-- booking. The only plain-chat sends are the courtesy whispers.
local function SendBookingReply(target, fields, onDone)
    return SendWhisper(target, fields, "booking:" .. UtilMod.NameKey(target) .. ":" .. fields[1], onDone)
end

-- The single writer for the lifetime stats counters. The section and
-- the per-city row are created on first use, so the Stats tab never has to
-- defend against a missing table; unknown portal codes are ignored.
local function BumpStats(sectionName, field, portalCode, amount)
    if type(MuberDB) ~= "table" then return end
    local stats = MuberDB.stats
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
            local byDay = type(MuberDB.statsByDay) == "table" and MuberDB.statsByDay or {}
            MuberDB.statsByDay = byDay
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

-- The only plain-chat sends Muber makes, the two courtesy
-- touches around a booking (a note to the mage when a request goes out, a
-- reply to the requester when the mage accepts). The booking protocol itself
-- stays on the addon outbox. While chat messaging is locked the note is
-- skipped, not queued: the outbox defers and retries the booking on its own,
-- and a late plain chat would arrive out of order.
local function ChatMessagingLocked()
    local api = C_ChatInfo and C_ChatInfo.InChatMessagingLockdown
    if type(api) == "function" then
        local ok, result = pcall(api)
        if ok then return result == true end
    end
    return false
end

-- MUB-68: the driver-side chime for a new portal request. The Settings tab
-- only builds the switch and the kit picker for Mages, and both persist per
-- character; the sound APIs are guarded like every optional client surface,
-- so a client without SOUNDKIT simply stays silent.

-- The saved kit resolved against the grounded Constants.RequestSounds list:
-- a missing, corrupt or unknown choice falls back to the default invite
-- chime, so a bad save can never silence the request sound.
function Services.ResolveRequestSoundKit()
    local settings = MuberDB and MuberDB.settings
    local kit = settings and settings.requestSoundKit
    if type(kit) == "string" then
        for _, entry in ipairs(ConstantsMod.RequestSounds or {}) do
            if entry.kit == kit then return kit end
        end
    end
    return ConstantsMod.DefaultRequestSoundKit
end

-- Play one kit by SOUNDKIT name; guarded like the client's sound surface,
-- so a client without PlaySound or without the kit stays silent.
local function PlaySoundKit(kit)
    if type(PlaySound) ~= "function" or type(SOUNDKIT) ~= "table" then return false end
    local id = SOUNDKIT[kit]
    if not id then return false end
    pcall(PlaySound, id)
    return true
end

function Services.PlayRequestSound()
    if not UtilMod.IsMage() then return false end
    local settings = MuberDB and MuberDB.settings
    if not settings or not settings.requestSound then return false end
    return PlaySoundKit(Services.ResolveRequestSoundKit())
end

-- Distinct accept chime (Quest Complete) so an accepted booking
-- reads differently from the incoming-request chime. Same guards:
-- driver-only, the request-sound switch, guarded sound APIs.
function Services.PlayAcceptSound()
    if not UtilMod.IsMage() then return false end
    local settings = MuberDB and MuberDB.settings
    if not settings or not settings.requestSound then return false end
    return PlaySoundKit("IG_QUEST_LIST_COMPLETE")
end

-- Audition for the Settings Play button: plays the given kit, or the
-- resolved saved kit with none, regardless of the on/off switch, so the
-- player can hear a candidate before choosing it.
function Services.PlaySoundTest(kit)
    if not UtilMod.IsMage() then return false end
    return PlaySoundKit(type(kit) == "string" and kit or Services.ResolveRequestSoundKit())
end

-- MUB-69: the auto-invite on accept. C_PartyInfo.InviteUnit is the published
-- entry point; the legacy global is the fallback where the namespace is
-- missing. Wrapped in pcall (the client refuses invites in some contexts)
-- and the accept whisper never depends on its outcome. Invites are
-- protected actions: during combat lockdown the invite defers to
-- PLAYER_REGEN_ENABLED through the after-combat queue instead of firing
-- and raising ADDON_ACTION_BLOCKED; pcall does not prevent that.
-- Returns true when invited, "deferred" when queued, false on failure.
local function InvitePlayerDirect(name)
    local api = C_PartyInfo and type(C_PartyInfo.InviteUnit) == "function" and C_PartyInfo.InviteUnit or nil
    if not api and type(InviteUnit) == "function" then api = InviteUnit end
    if not api or type(name) ~= "string" or name == "" then return false end
    local ok, result = pcall(api, name)
    return ok and result ~= false
end

local function InvitePlayer(name)
    if not UtilMod.CanMutateUI() then
        if type(name) == "string" and name ~= "" then
            UtilMod.AfterCombat("invite:" .. (UtilMod.NameKey(name) or name), function() InvitePlayerDirect(name) end)
            return "deferred"
        end
        return false
    end
    return InvitePlayerDirect(name)
end

local function ChatWhisper(target, text)
    if type(target) ~= "string" or target == "" then return end
    if type(text) ~= "string" or text == "" then return end
    if ChatMessagingLocked() then return end
    if type(SendChatMessage) ~= "function" then return end
    pcall(SendChatMessage, text, "WHISPER", nil, target)
end

function Services.BroadcastListing(quiet, channelOnly)
    if not MuberDB or not MuberDB.online or not UtilMod.IsMage() then return false end
    local ok, reason = NS.Mod("Core.Net.Beacons").SendBeacon(true, channelOnly)
    if not ok and not quiet then
        UtilMod.Print("Muber couldn't send its portal beacon: " .. tostring(reason or "no route is available") .. ".")
    end
    return ok, reason
end

function Services.BroadcastOffline(quiet)
    if not MuberDB then return false end
    local ok = NS.Mod("Core.Net.Beacons").SendOffline()
    if not ok and not quiet then UtilMod.Print("Muber couldn't send an offline beacon; listings will expire automatically.") end
    return ok
end

function Services.ScanForMages()
    if not UtilMod.Faction() then
        UtilMod.Print("Faction is not available yet. Try again after entering the world.")
        return false
    end
    -- Keep valid current providers until they expire; scan adds fresh results instead
    -- of briefly emptying the directory while the network replies arrive.
    local channelOK = NS.Mod("Core.Net.Beacons").PingChannel(true)
    local knownPeers = DiscoveryMod.QueryKnown()

    if channelOK and knownPeers > 0 then
        UtilMod.Print("Scanning MuberNet and refreshing " .. knownPeers .. " saved whisper contact(s).")
    elseif channelOK then
        UtilMod.Print("Scanning MuberNet. Whisper discovery and peer gossip will refresh the Driver directory.")
    elseif knownPeers > 0 then
        UtilMod.Print("MuberNet is not joined; refreshing " .. knownPeers .. " known whisper contact(s).")
    else
        UtilMod.Print("MuberNet is not joined and no known whisper contacts are due for a refresh. Muber keeps retrying the channel automatically.")
    end
    NS.Mod("UI.MainFrame"):Refresh()
    return channelOK or knownPeers > 0
end

local function TrimRequests()
    while #MuberDB.incoming > ConstantsMod.RequestLimit do table.remove(MuberDB.incoming) end
    while #MuberDB.outgoing > ConstantsMod.RequestLimit do table.remove(MuberDB.outgoing) end
end

local function FindIncoming(sender, portalCode)
    local senderKey = UtilMod.NameKey(sender)
    for _, request in ipairs(MuberDB.incoming) do
        if UtilMod.NameKey(request.customer) == senderKey and
            request.portalCode == portalCode and request.status == "New" then return request end
    end
end

local function SendUnavailable(sender, portalCode, reason)
    SendWhisper(sender, { "N", ConstantsMod.ProtocolVersion, portalCode or "", reason or "Unavailable" },
        "booking-unavailable:" .. string.lower(sender))
end

-- Per-sender request throttle, mirroring the query quiet: one
-- request per sender per QueryQuiet window, so a spamming or
-- broken client cannot flood the driver's request pool. The
-- throttle drops silently (no decline whisper back, which
-- would amplify the flood).
local lastRequestAt = {}

local function HandleIncomingRequest(sender, fields, requestTransport)
    -- Field 3 keeps its wire position but its meaning changed from
    -- the customer's voluntary tip to the listing's advertised price (the
    -- requester pays it). Old clients still send a tip there; reading it as
    -- the price stays wire-compatible for one release cycle.
    local portalCode, price = fields[3], UtilMod.ClampGold(fields[4], 0)
    local requesterFaction = fields[5]
    -- Field 6 carries the rider's Muber Eats request ("F", "W" or
    -- "FW"); anything else (absent, empty, malformed) means nothing requested,
    -- so a bad flag can never sink the request itself.
    local muberEats = fields[6]
    if muberEats ~= "F" and muberEats ~= "W" and muberEats ~= "FW" then muberEats = nil end
    local portal = ConstantsMod.PortalByCode[portalCode]
    if requesterFaction ~= UtilMod.FactionCode() then
        SendUnavailable(sender, portalCode, "Different faction")
        return false
    end
    if not portal or portal.faction ~= UtilMod.Faction() then
        SendUnavailable(sender, portalCode, "Destination not available for your faction")
        return false
    end
    if not UtilMod.IsMage() or not MuberDB.online then
        SendUnavailable(sender, portalCode, "Driver is offline")
        return false
    end
    if not MuberDB.destinations[portalCode] or Services.IsPortalLearned(portal) == false then
        SendUnavailable(sender, portalCode, "Portal not listed")
        return false
    end
    -- The claimed price is informational; payment is handled manually
    -- in-game and must never be enforced by the addon.
    local senderKey = UtilMod.NameKey(sender)
    local now = UtilMod.Now()
    if senderKey then
        local window = lastRequestAt[senderKey]
        if not window or now - window.at >= ConstantsMod.Network.QueryQuiet then
            lastRequestAt[senderKey] = { at = now, count = 1 }
        elseif window.count >= 3 then
            return false
        else
            window.count = window.count + 1
        end
    end
    if FindIncoming(sender, portalCode) then return true end

    table.insert(MuberDB.incoming, 1, {
        customer = sender, portalCode = portalCode, price = price, muberEats = muberEats,
        status = "New", transport = requestTransport or "ADDON", created = now,
    })
    TrimRequests()
    UtilMod.Print("Portal request: " .. UtilMod.ShortName(sender) .. " → " .. portal.name .. " (pays " .. UtilMod.FormatGold(price) .. "g).")
    Services.PlayRequestSound()
    NS.Mod("UI.MainFrame"):RequestRefresh()
    return true
end

local function SamePlayer(a, b)
    local aKey, bKey = UtilMod.NameKey(a), UtilMod.NameKey(b)
    if aKey and bKey and aKey == bKey then return true end
    return UtilMod.NameKey(UtilMod.ShortName(a)) == UtilMod.NameKey(UtilMod.ShortName(b))
end

local function UpdateOutgoing(sender, status, portalCode, reason)
    for _, request in ipairs(MuberDB.outgoing) do
        if SamePlayer(request.mage, sender) and request.portalCode == portalCode and
            (request.status == "Pending" or request.status == "Queued") then
            request.status, request.response, request.updated = status, reason, UtilMod.Now()
            if status == "Accepted" then
                BumpStats("rider", "accepted", request.portalCode)
                UtilMod.Print(UtilMod.ShortName(sender) .. " accepted. Join their party or invite them so they can open the portal.")
            elseif status == "Declined" then
                UtilMod.Print(UtilMod.ShortName(sender) .. " cannot provide that portal: " .. tostring(reason or "unavailable") .. ".")
            end
            NS.Mod("UI.MainFrame"):RequestRefresh()
            return true
        end
    end
    return false -- Ignore stale or spoofed replies that do not match a live booking.
end

-- Payment watch. PLAYER_MONEY is a synchronous event with no
-- documented payload, so the handler reads GetMoney() through the secret-value
-- guard and diffs against the cached previous value. The cache is
-- runtime-only (NS.State.moneyWatch) and baselined at login.
local function ReadMoney()
    if type(GetMoney) ~= "function" then return nil end
    local ok, raw = pcall(GetMoney)
    if not ok then return nil end
    return UtilMod.Plain(raw)
end

-- Pick the unpaid Accepted booking whose agreed price the delta
-- plausibly pays: within 50% to 150% of the price, preferring the
-- closest match. Any other delta (loot, vendors, mail, tips) is
-- ignored on purpose; PLAYER_MONEY fires on every money change, so
-- crediting the first booking whatever the delta was fabricated
-- payment confirmations.
local function BestPaymentMatch(requests, copper)
    local best, bestDistance
    for _, request in ipairs(requests) do
        local price = tonumber(request.price) or 0
        if request.status == "Accepted" and not request.paidAt and price > 0 then
            local ratio = copper / (price * 10000)
            if ratio >= 0.5 and ratio <= 1.5 then
                local distance = math.abs(ratio - 1)
                if not bestDistance or distance < bestDistance then
                    best, bestDistance = request, distance
                end
            end
        end
    end
    return best
end

-- Match received gold (copper) against a plausibly-paying accepted
-- booking, mark it, and whisper the rider a confirmation.
local function RecordPaymentReceived(copper)
    if type(MuberDB) ~= "table" then return end
    local request = BestPaymentMatch(MuberDB.incoming, copper)
    if not request then return end
    request.paidAt = UtilMod.Now()
    local gold = copper / 10000
    BumpStats("provider", "gold", request.portalCode, gold)
    ChatWhisper(request.customer, "Payment of " .. UtilMod.FormatGold(gold) ..
        "g received. Thank you! Have a good ride with Muber and safe travels!")
end

-- Mark the rider's own spend against the most plausibly-paying
-- accepted booking they have not paid for yet. Bookkeeping only;
-- no wire traffic.
local function RecordPaymentSent(copper)
    if type(MuberDB) ~= "table" then return end
    local request = BestPaymentMatch(MuberDB.outgoing, copper)
    if not request then return end
    request.paidAt = UtilMod.Now()
    BumpStats("rider", "gold", request.portalCode, copper / 10000)
end

-- Baseline the money cache once per session (login). Never diffs, so a
-- re-call cannot turn a login-time money change into a false confirmation.
function Services.WatchMoneyReset()
    if not NS.State then NS.State = {} end
    if NS.State.moneyWatch then return end
    NS.State.moneyWatch = ReadMoney()
end

function Services.OnPlayerMoney()
    if not NS.State then NS.State = {} end
    local money = ReadMoney()
    if type(money) ~= "number" then return end
    local previous = NS.State.moneyWatch
    NS.State.moneyWatch = money
    if type(previous) ~= "number" then return end -- first observation baselines
    local delta = money - previous
    if delta > 0 then
        RecordPaymentReceived(delta)
    elseif delta < 0 then
        RecordPaymentSent(-delta)
    end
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
    DiscoveryMod.RememberMage(sender, distribution, sender)
    NS.Mod("UI.MainFrame"):RequestRefresh()
end

function Services.ReceiveOffline(sender, fields, distribution)
    if fields[3] ~= UtilMod.FactionCode() then return end
    local identity = UtilMod.PlayerIdentity(sender)
    if identity then NS.State.listings[identity.canonicalKey] = nil end
    DiscoveryMod.ForgetProvider(sender)
    NS.Mod("UI.MainFrame"):RequestRefresh()
end

function Services.HasPendingOutgoing(sender, portalCode)
    for _, request in ipairs(MuberDB and MuberDB.outgoing or {}) do
        if SamePlayer(request.mage, sender) and request.portalCode == portalCode and
            (request.status == "Pending" or request.status == "Queued") then
            return true
        end
    end
    return false
end

function Services.HandleBookingMessage(sender, fields)
    local command = fields[1]
    if fields[2] ~= ConstantsMod.ProtocolVersion then return end
    if command == "R" then
        HandleIncomingRequest(sender, fields, "ADDON")
    elseif command == "A" then
        UpdateOutgoing(sender, "Accepted", fields[3])
    elseif command == "N" then
        UpdateOutgoing(sender, "Declined", fields[3], fields[4])
    end
end


function Services.SetOnline(enabled)
    if enabled then
        -- /muber on (or the Start offering button) also re-joins
        -- MuberNet after an explicit /muber disconnect. Reconnect is a
        -- no-op when the client is already on the channel.
        TransportMod.Reconnect()
        -- Being connected to the Muber network does not require having portals.
        -- The network peer can help discovery even before learning Portal spells.
        local _, presenceAnnounced = PresenceMod.SetEnabled(true)
        local networkMessage = presenceAnnounced and "Muber presence announced." or "Muber presence enabled; it will announce when a network route is available."
        if not UtilMod.IsMage() then
            MuberDB.online = false
            UtilMod.Print(networkMessage .. " Portal advertising is Mage-only; you can still find drivers and participate in peer discovery.")
            NS.Mod("UI.MainFrame"):Refresh()
            return true
        end
        if #Services.EnabledPortals() == 0 then
            MuberDB.online = false
            UtilMod.Print(networkMessage .. " No learned portal spells are enabled, so you're a network peer but not listed as a portal driver.")
            NS.Mod("UI.MainFrame"):Refresh()
            return true
        end

        MuberDB.online = true
        local ok, reason = Services.BroadcastListing(true)
        if ok then
            UtilMod.Print("You're online and advertising portals. Muber network presence and peer discovery are active.")
        else
            UtilMod.Print("Portal service is enabled. Muber will advertise when a network route becomes available. " .. tostring(reason or ""))
        end
    else
        if MuberDB.online then Services.BroadcastOffline(true) end
        MuberDB.online = false
        UtilMod.Print("Portal advertising stopped. Your Muber network connection remains active, so you can still find portals.")
    end
    NS.Mod("UI.MainFrame"):Refresh()
    return true
end

function Services.Disconnect()
    if MuberDB.online then Services.BroadcastOffline(true) end
    MuberDB.online = false
    PresenceMod.SetEnabled(false)
    -- Leave the channel too, so the status indicator drops to
    -- offline and the client stops seeing MuberNet traffic. /muber on
    -- re-joins (Services.SetOnline calls Transport.Reconnect).
    TransportMod.Disconnect()
    UtilMod.Print("Disconnected from the Muber network. Type /muber on to re-join and offer portals.")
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
    MuberDB.destinations[portalCode] = not not enabled
    if MuberDB.online then
        if #Services.EnabledPortals() == 0 then
            Services.BroadcastOffline(true)
            MuberDB.online = false
            UtilMod.Print("No portals remain enabled; you've been taken offline.")
        else
            Services.BroadcastListing(true)
        end
    end
    NS.Mod("UI.MainFrame"):Refresh()
    return true
end

function Services.SetPrice(portalCode, amount)
    local price = tonumber(amount)
    if not price or price < 0 or price > ConstantsMod.PriceMaxGold then
        UtilMod.Print("Enter a gold price from 0 to " .. UtilMod.FormatGold(ConstantsMod.PriceMaxGold) ..
            " (up to two decimals, e.g. 0.50).")
        return false
    end
    -- Prices may carry sub-gold fractions; round to two decimals
    -- instead of flooring to whole gold.
    price = UtilMod.ClampGold(price)
    if portalCode and ConstantsMod.PortalByCode[portalCode] then
        MuberDB.prices[portalCode] = price
        UtilMod.Print(ConstantsMod.PortalByCode[portalCode].name .. " price set to " .. UtilMod.FormatGold(price) .. "g.")
    else
        MuberDB.defaultPrice = price
        UtilMod.Print("Default portal price set to " .. UtilMod.FormatGold(price) .. "g.")
    end
    if MuberDB.online then Services.BroadcastListing(true) end
    NS.Mod("UI.MainFrame"):Refresh()
    return true
end

-- Drop a portal's own price so it falls back to the default again.
-- The UI never writes MuberDB.prices itself; this is the only reset path.
function Services.ResetPrice(portalCode)
    if not portalCode or not ConstantsMod.PortalByCode[portalCode] then return false end
    MuberDB.prices[portalCode] = nil
    UtilMod.Print(ConstantsMod.PortalByCode[portalCode].name .. " price reset to the default (" ..
        UtilMod.FormatGold(MuberDB.defaultPrice) .. "g).")
    if MuberDB.online then Services.BroadcastListing(true) end
    NS.Mod("UI.MainFrame"):Refresh()
    return true
end

-- The free-portals switch. Checking it sets the default price field
-- to 0 (and broadcasts it); the previous default is stashed in the
-- DB so unchecking restores it, reload included.
function Services.SetFree(enabled)
    enabled = not not enabled
    if enabled and not MuberDB.free then
        MuberDB.freeStashDefaultPrice = MuberDB.defaultPrice
        MuberDB.defaultPrice = 0
    elseif not enabled and MuberDB.free then
        MuberDB.defaultPrice = MuberDB.freeStashDefaultPrice or 1
        MuberDB.freeStashDefaultPrice = nil
    end
    MuberDB.free = enabled
    if MuberDB.online then Services.BroadcastListing(true) end
    UtilMod.Print(enabled and "All listed portals are now free." or "Paid portal prices are active.")
    NS.Mod("UI.MainFrame"):Refresh()
end

-- The effective Muber Eats price for one kind: the own price string
-- when non-empty, else the eats default price (a number). Every eats
-- price reader (wire, FREE markers, request rows) goes through this,
-- so an empty box means the default everywhere.
function Services.EatsPrice(kind)
    local priceKey = kind == "food" and "foodPrice" or kind == "water" and "waterPrice" or nil
    if not priceKey then return nil end
    local own = MuberDB[priceKey]
    if type(own) == "string" and own ~= "" then return own end
    return MuberDB.eatsDefaultPrice
end

-- The total a request costs: the portal price plus the price of
-- each requested Muber Eats. The friendly whispers state this total,
-- so the rider hears one number that matches the request row. The
-- caller supplies the eats prices: the rider reads the listing's
-- advertised food/water, the driver reads its own EatsPrice.
local function RequestTotal(portalPrice, muberEats, foodPrice, waterPrice)
    local total = tonumber(portalPrice) or 0
    if muberEats then
        if muberEats:find("F", 1, true) then total = total + (tonumber(foodPrice) or 0) end
        if muberEats:find("W", 1, true) then total = total + (tonumber(waterPrice) or 0) end
    end
    return total
end

-- The Muber Eats default price: the fallback for an empty own-price
-- box. Same commit rules as the portal default (SetPrice(nil, ...)).
function Services.SetEatsDefaultPrice(text)
    local price = tonumber(text)
    if not price or price < 0 or price > ConstantsMod.PriceMaxGold then
        UtilMod.Print("Enter a gold price from 0 to " .. UtilMod.FormatGold(ConstantsMod.PriceMaxGold) ..
            " (up to two decimals, e.g. 0.50).")
        return false
    end
    MuberDB.eatsDefaultPrice = UtilMod.ClampGold(price)
    UtilMod.Print("Default Muber Eats price set to " .. UtilMod.FormatGold(MuberDB.eatsDefaultPrice) .. "g.")
    if MuberDB.online then Services.BroadcastListing(true) end
    NS.Mod("UI.MainFrame"):Refresh()
    return true
end

-- The Muber Eats free switch, mirroring SetFree: checking sets the
-- eats default price field to 0 (and broadcasts it); unchecking
-- restores the stashed previous default.
function Services.SetEatsFree(enabled)
    enabled = not not enabled
    if enabled and not MuberDB.eatsFree then
        MuberDB.eatsFreeStashDefaultPrice = MuberDB.eatsDefaultPrice
        MuberDB.eatsDefaultPrice = 0
    elseif not enabled and MuberDB.eatsFree then
        MuberDB.eatsDefaultPrice = MuberDB.eatsFreeStashDefaultPrice or 1
        MuberDB.eatsFreeStashDefaultPrice = nil
    end
    MuberDB.eatsFree = enabled
    if MuberDB.online then Services.BroadcastListing(true) end
    UtilMod.Print(enabled and "All offered Muber Eats are now free." or "Paid Muber Eats prices are active.")
    NS.Mod("UI.MainFrame"):Refresh()
    return true
end

-- The Muber Eats offer switches (kind "food" or "water"). An empty
-- price box falls back to the eats default price (Services.EatsPrice);
-- unchecking keeps the price string for the next check. The beacon
-- tail carries the offers; riders request them per booking through
-- RequestPortal's Muber Eats flag.
function Services.SetMuberEats(kind, offered)
    local priceKey, offerKey, label
    if kind == "food" then
        priceKey, offerKey, label = "foodPrice", "offerFood", "Food"
    elseif kind == "water" then
        priceKey, offerKey, label = "waterPrice", "offerWater", "Water"
    else
        return false
    end
    MuberDB[offerKey] = not not offered
    if MuberDB.online then Services.BroadcastListing(true) end
    UtilMod.Print(MuberDB[offerKey] and (label .. " will be offered with the portal service.")
        or (label .. " offer withdrawn."))
    NS.Mod("UI.MainFrame"):Refresh()
    return true
end

-- The Muber Eats offer price. The raw sanitized text stores (not a
-- FormatGold rendering), so "2.5" never becomes "2.50"; an empty box means
-- free and the wire renders it as "0" when the offer stands.
function Services.SetMuberEatsPrice(kind, text)
    local priceKey
    if kind == "food" then
        priceKey = "foodPrice"
    elseif kind == "water" then
        priceKey = "waterPrice"
    else
        return false
    end
    MuberDB[priceKey] = UtilMod.SanitizeGoldText(text)
    if MuberDB.online then Services.BroadcastListing(true) end
    NS.Mod("UI.MainFrame"):Refresh()
    return true
end

-- The single global driver note. SanitizeNote is the one writer
-- (whitespace collapse, 48-char cap), so what the rider hears always matches
-- what the driver typed minus control noise. The note rides the beacon's
-- field 10; an empty note rides nothing. Returns false only if the DB is
-- missing (should never happen after Initialize).
function Services.SetNote(text)
    if not MuberDB then return false end
    MuberDB.note = UtilMod.SanitizeNote(text)
    if MuberDB.online then Services.BroadcastListing(true) end
    UtilMod.Print(MuberDB.note ~= "" and "Driver note saved." or "Driver note cleared.")
    NS.Mod("UI.MainFrame"):Refresh()
    return true
end

-- Favorites are local-only: a NameKey-keyed table of
-- { name = display name, note = private note } records that never rides the
-- wire. IsFavorite is the read side; ToggleFavorite is the write side for
-- both the Find-tab row toggle and the Favorites tab's remove button.
function Services.IsFavorite(name)
    local key = name and UtilMod.NameKey(name)
    return not not (key and MuberDB and MuberDB.favorites and MuberDB.favorites[key])
end

function Services.ToggleFavorite(name)
    if not MuberDB or not name or name == "" then return false end
    local key = UtilMod.NameKey(name)
    if not key then return false end
    if MuberDB.favorites[key] then
        MuberDB.favorites[key] = nil
        UtilMod.Print("Removed " .. name .. " from your favorites.")
    else
        MuberDB.favorites[key] = { name = name, note = "" }
        UtilMod.Print("Added " .. name .. " to your favorites.")
    end
    NS.Mod("UI.MainFrame"):Refresh()
    return true
end

-- The per-favorite private note. SanitizeNote is the cap writer, same as the
-- global driver note. Returns false when the driver is not a favorite (the
-- note has nowhere to live) or the DB is missing.
function Services.SetFavoriteNote(name, text)
    if not MuberDB then return false end
    local key = name and UtilMod.NameKey(name)
    local record = key and MuberDB.favorites[key]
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

-- No tip rider anymore. The request carries the listing's advertised
-- price for the destination (field 3 keeps its wire position), and the
-- requester pays that price; the mage's per-city last-price memory stays a
-- mage-side affordance only.
function Services.RequestPortal(mage, portalCode, muberEats)
    local portal = ConstantsMod.PortalByCode[portalCode]
    local mageKey = UtilMod.NameKey(mage)
    local listing = mageKey and NS.State.listings[mageKey]
    if not mage or mage == "" or not portal or not listing or UtilMod.Now() - listing.seen > ConstantsMod.ListingTTLFor(listing) then
        UtilMod.Print("Select a current Driver listing and destination first.")
        return false
    end
    if listing.prices[portalCode] == nil then
        UtilMod.Print("That Driver does not advertise this destination.")
        return false
    end
    -- The rider may request the driver's conjured food and water.
    -- The flag rides as wire field 6, only when something is requested
    -- ("F", "W" or "FW"); anything else is ignored so a malformed flag can
    -- never sink the portal request itself.
    if muberEats ~= "F" and muberEats ~= "W" and muberEats ~= "FW" then muberEats = nil end
    local price = UtilMod.ClampGold(listing.prices[portalCode])
    local fields = { "R", ConstantsMod.ProtocolVersion, portalCode, tostring(price), UtilMod.FactionCode() }
    if muberEats then fields[6] = muberEats end
    local target = listing.whisperAddress or listing.name
    local sent, transport = SendWhisper(target, fields, "booking:" .. UtilMod.NameKey(target) .. ":R"), "ADDON"
    if not sent then
        UtilMod.Print("Portal request could not be sent through Muber's addon-message outbox. Try again when addon messaging is available.")
        return false
    end
    table.insert(MuberDB.outgoing, 1, {
        mage = listing.name, whisperAddress = target, portalCode = portalCode, price = price, transport = transport,
        muberEats = muberEats, status = "Pending", created = UtilMod.Now(),
    })
    TrimRequests()
    BumpStats("rider", "requests", portalCode)
    if muberEats then BumpStats("rider", "muberEatsRequested", portalCode) end
    UtilMod.Print("Portal request sent to " .. UtilMod.ShortName(mage) .. ".")
    -- A short friendly note so the mage knows the destination and
    -- the total the requester pays (portal plus requested eats).
    -- Plain chat, never the booking path.
    ChatWhisper(target, "Hi! I'd like a portal to " .. portal.name .. ". Happy to pay " ..
        UtilMod.FormatGold(RequestTotal(price, muberEats, listing.food, listing.water)) .. "g.")
    NS.Mod("UI.MainFrame"):Refresh()
    return true
end

function Services.ReplyToRequest(requestOrIndex, accept)
    local request
    if type(requestOrIndex) == "table" then
        request = requestOrIndex
    else
        local wanted, pending = tonumber(requestOrIndex) or 0, 0
        for _, candidate in ipairs(MuberDB.incoming) do
            if candidate.status == "New" then
                pending = pending + 1
                if pending == wanted then request = candidate; break end
            end
        end
    end
    if not request or request.status ~= "New" then return false end

    local fields
    if accept then
        fields = { "A", ConstantsMod.ProtocolVersion, request.portalCode }
    else
        fields = { "N", ConstantsMod.ProtocolVersion, request.portalCode, "Driver declined" }
    end
    -- The booking state advances only when the reply is actually
    -- accepted by the client (delivery callback), never on enqueue:
    -- a queued accept is still a pending request until it goes out.
    local customer, portalCode, price, muberEats = request.customer, request.portalCode, request.price, request.muberEats
    local sent = SendBookingReply(request.customer, fields, function()
        request.status = accept and "Accepted" or "Declined"
        request.responseTransport, request.updated = "ADDON", UtilMod.Now()
        if accept then
            Services.PlayAcceptSound()
            BumpStats("provider", "portals", portalCode)
            -- A booking that carried a Muber Eats request also counts
            -- as a Muber Eats served; a plain booking counts as the portal only.
            if muberEats then BumpStats("provider", "muberEats", portalCode) end
            -- A short friendly reply with the destination and the total
            -- the requester pays (portal plus requested eats). Plain
            -- chat, never the booking path.
            local portal = ConstantsMod.PortalByCode[portalCode]
            ChatWhisper(customer, "Sure! Portal to " .. (portal and portal.name or portalCode) ..
                " for " .. UtilMod.FormatGold(RequestTotal(price, muberEats,
                    Services.EatsPrice("food"), Services.EatsPrice("water"))) .. "g.")
            -- MUB-69: the invite rides with the accept, after the confirmation
            -- whisper, so the rider gets the invite and the terms together.
            -- The print follows the invite's real outcome: in combat the
            -- invite is deferred, and a refused invite must not be claimed.
            local invited = InvitePlayer(customer)
            if invited == "deferred" then
                UtilMod.Print("Accepted " .. UtilMod.ShortName(customer) .. "; the invite will follow when combat ends. Casting remains manual.")
            elseif invited then
                UtilMod.Print("Accepted " .. UtilMod.ShortName(customer) .. " and invited them; casting remains manual.")
            else
                UtilMod.Print("Accepted " .. UtilMod.ShortName(customer) .. " but the invite could not be sent; invite them manually.")
            end
        else
            UtilMod.Print("Declined " .. UtilMod.ShortName(customer) .. "'s request.")
        end
        NS.Mod("UI.MainFrame"):Refresh()
    end)
    if not sent then
        UtilMod.Print("Could not send booking response. Request remains pending.")
        return false
    end
    return true
end

-- The rider rates the driver once per accepted ride. The rating rides
-- as a whisper-only S packet {S, ver, rating, faction}; the driver
-- folds it into the stats (a global count and average, no per-city row,
-- DECISIONS.md). The sender is matched by NameKey, never by a name carried in
-- the payload (hard rule 12), and the record is only marked reviewed once the
-- send succeeds, so a refused rating never burns the ride.
function Services.SendReview(rating)
    rating = tonumber(rating)
    if not rating or rating ~= math.floor(rating) or rating < 1 or rating > 5 then return false end
    rating = math.floor(rating)
    local request
    for _, candidate in ipairs(MuberDB.outgoing) do
        if candidate.status == "Accepted" and not candidate.reviewed and not candidate.reviewSkipped then request = candidate; break end
    end
    if not request then return false end
    local fields = { "S", ConstantsMod.ProtocolVersion, tostring(rating), UtilMod.FactionCode() }
    local target = request.whisperAddress or request.mage
    -- Mark reviewed only on an accepted send, so a refused or
    -- merely queued rating never burns the ride. An unreachable
    -- driver (TargetOffline) is the exception: the pending rating
    -- is dropped permanently, so it cannot head-of-line block the
    -- rest of the unrated list.
    local sent = SendWhisper(target, fields, "review:" .. UtilMod.NameKey(target), function()
        request.reviewed, request.rating = true, rating
        UtilMod.Print("Rating sent to " .. UtilMod.ShortName(request.mage) .. ".")
        NS.Mod("UI.MainFrame"):Refresh()
    end, function(reason)
        if reason == "target offline" then
            request.reviewSkipped = true
            UtilMod.Print("Rating for " .. UtilMod.ShortName(request.mage) .. " could not be sent: the driver is offline. The pending rating was dropped.")
            NS.Mod("UI.MainFrame"):Refresh()
        end
    end)
    if not sent then
        UtilMod.Print("Rating could not be sent through Muber's addon-message outbox. Try again when addon messaging is available.")
        return false
    end
    return true
end

-- The driver side. Match the sender against a recorded accepted ride
-- (NameKey, newest first) and fold the rating into the provider stats. A rider
-- with no matching accepted incoming record is counted by the inbox diagnostics
-- but not attributed here (DECISIONS.md); the driver side also marks the matched
-- record reviewed so a duplicate S packet can never double-count.
function Services.HandleReview(sender, fields)
    local rating = tonumber(fields[3])
    if not rating or rating ~= math.floor(rating) or rating < 1 or rating > 5 then return end
    rating = math.floor(rating)
    for _, request in ipairs(MuberDB.incoming) do
        if request.status == "Accepted" and not request.reviewed and SamePlayer(request.customer, sender) then
            request.reviewed, request.rating = true, rating
            BumpStats("provider", "reviewsReceived", request.portalCode)
            BumpStats("provider", "reviewPoints", request.portalCode, rating)
            UtilMod.Print(UtilMod.ShortName(sender) .. " rated the ride " .. rating .. "/5.")
            NS.Mod("UI.MainFrame"):Refresh()
            return
        end
    end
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

-- The Find a Portal tab order. Nearby mages first (listing.zone
-- equals the customer's zone; both are GetZoneText() results, so they match
-- whenever both clients share a game language), then the cheapest price
-- (the filtered city's price when filterCode is set, else the lowest price
-- the listing offers; FREE = 0 is cheapest), then the name key so rows stay
-- stable between beacon refreshes. filterCode narrows the list to mages
-- offering that portal. The UI never sorts or compares zones itself.
function Services.ListingsForFinder(filterCode)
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
    table.sort(result, function(a, b)
        local nearA, nearB = (a.zone == zone) and 0 or 1, (b.zone == zone) and 0 or 1
        if nearA ~= nearB then return nearA < nearB end
        local priceA, priceB = lowestPrice(a), lowestPrice(b)
        if priceA ~= priceB then return (priceA or math.huge) < (priceB or math.huge) end
        return tostring(a.canonicalKey or UtilMod.NameKey(a.name) or "") < tostring(b.canonicalKey or UtilMod.NameKey(b.name) or "")
    end)
    return result
end

function Services.PendingIncoming()
    local result = {}
    for _, request in ipairs(MuberDB.incoming or {}) do
        if request.status == "New" then result[#result + 1] = request end
    end
    return result
end
