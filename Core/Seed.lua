-- Playtest seed data and applicator. SEED BUILDS ONLY.
--
-- This file ships only in seed builds: tools/package.lua strips
-- Core/Seed.lua (and its TOC line) unless the dev-only
-- tools/seed-build switch file exists, and hard-fails a seed build
-- for a non-prerelease version, so seed code never ships in a
-- final release. The switch file lives in tools/, which is never
-- packaged, and is created only when the maintainer explicitly
-- states a beta build to contain seeds.
--
-- tools/seed.lua writes playtestSeed = true into the SavedVariables;
-- this module applies the seed once on PLAYER_LOGIN when the flag
-- is set, and /muber seed (handled by the wrapper below) re-applies
-- it at any time, since seeded listings expire with the listing
-- TTL. The /run lines in tools/seedlines.lua render this same data
-- for clean builds.
--
-- The data is Horde-only (client A is Horde). Listing entries carry
-- ordered {code, price} pairs; keys are computed with NameKey at
-- apply time, never hand-typed. Incoming requests cover every
-- price/eats combination (paid/free portal price crossed with no
-- eats, food, water and both).
--
-- Self-contained by design: production files carry no seed
-- references, so a clean build (where the packager strips this
-- file) has no seed code or switches left behind. Apply resolves
-- its dependencies lazily so tools/seedlines.lua can load this
-- file with a stub namespace to render the /run lines.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local Seed = NS.Module("Core.Seed", {})
NS.Seed = Seed

Seed.Listings = {
    { name = "AAAAAAAAAAAA BBBBBBBBBBBB", zone = "Stranglethorn Vale",
      prices = { { "ORG", 2 }, { "UC", 3 }, { "TB", 0 } },
      rating = 4.5, ratingCount = 3,
      note = "Waits by the fire mast, whisper before casting", food = 2, water = 1 },
    { name = "Tove Lind", zone = "Thunder Bluff",
      prices = { { "ORG", 0 }, { "UC", 0 }, { "TB", 0 } } },
    { name = "AAAAAAAAAAAA CCCCCCCCCCCC", zone = "Thunder Bluff",
      prices = { { "ORG", 3 }, { "TB", 0 } }, rating = 4, ratingCount = 2 },
    { name = "Zed Archer", zone = "Thunder Bluff",
      prices = { { "ORG", 5 } }, rating = 4, ratingCount = 1 },
    { name = "Kara Vane", zone = "Orgrimmar",
      prices = { { "TB", 2 } }, water = 1 },
    -- The extra listings push the Find list past the 11-row viewport
    -- so the scroll can be exercised in playtests.
    { name = "Borin Stone", zone = "The Barrens",
      prices = { { "ORG", 1 }, { "UC", 2 } }, rating = 3.5, ratingCount = 5, food = 0 },
    { name = "Lyra Dawn", zone = "Durotar",
      prices = { { "ORG", 0 }, { "TB", 1 } }, rating = 4, ratingCount = 1 },
    { name = "Mogul Rex", zone = "Tirisfal Glades",
      prices = { { "UC", 4 } }, rating = 2.5, ratingCount = 2, water = 0 },
    { name = "Pippa Vale", zone = "Silverpine Forest",
      prices = { { "ORG", 2 }, { "UC", 2 }, { "TB", 3 } }, food = 0, water = 1 },
    { name = "Harg Stone", zone = "Thousand Needles",
      prices = { { "TB", 5 } }, rating = 5, ratingCount = 1 },
    { name = "Velda Quick", zone = "Dustwallow Marsh",
      prices = { { "ORG", 3 } }, rating = 4, ratingCount = 4 },
    { name = "Orlan Grey", zone = "Mulgore",
      prices = { { "TB", 0 }, { "ORG", 1 } }, food = 2 },
    { name = "Sable Moon", zone = "Western Plaguelands",
      prices = { { "UC", 1 }, { "TB", 2 } }, rating = 3, ratingCount = 3, water = 1 },
    { name = "Thane Iron", zone = "Undercity",
      prices = { { "UC", 0 }, { "ORG", 2 }, { "TB", 1 } }, rating = 4.5, ratingCount = 2 },
    -- The seeded Pending request's driver: a real listing, so the
    -- Find row and the Cancel button are reachable from the seed
    -- alone instead of needing a hand-made /run line.
    { name = "Seed Mage 1", zone = "Thunder Bluff",
      prices = { { "ORG", 2 } } },
}

Seed.Presence = {
    { name = "Old Friend", zone = "Orgrimmar", level = 42 },
    { name = "Seed Mage 1", zone = "Thunder Bluff", level = 60 },
}

-- Seeded eats requests quote this price, like a live request made
-- against a driver whose own-price boxes are empty: tools/seed.lua
-- sets the eats default to the 9.99g cap, so the quote matches the
-- seeded settings and freezes the pending row against later default
-- price changes, including the free switch.
Seed.EatsQuote = { food = 9.99, water = 9.99 }

Seed.Incoming = {
    { customer = "Seed Rider", portalCode = "ORG", price = 3 },
    { customer = "Seed Rider 2", portalCode = "UC", price = 0 },
    { customer = "Seed Rider 3", portalCode = "TB", price = 3, muberEats = "F" },
    { customer = "Seed Rider 4", portalCode = "ORG", price = 3, muberEats = "W" },
    { customer = "Seed Rider 5", portalCode = "TB", price = 0, muberEats = "FW" },
    { customer = "Seed Rider 6", portalCode = "UC", price = 5, muberEats = "FW" },
    -- The worst-case row: 25-char customer, Thunder Bluff, portal
    -- price at the 9.99g cap, both eats requested. With the seed's
    -- eats prices at the cap this renders the longest possible row
    -- (92 chars, Total: 29.97g) so the fixed button x can be judged.
    { customer = "AAAAAAAAAAAA BBBBBBBBBBBB", portalCode = "TB", price = 9.99, muberEats = "FW" },
    -- Extra pending requests past the scroll viewport: with fourteen
    -- pending, the band scrolls, so the scroll layout can be judged
    -- in playtests.
    { customer = "Rook Vale", portalCode = "ORG", price = 1 },
    { customer = "Pell Marr", portalCode = "UC", price = 2, muberEats = "F" },
    { customer = "Quin Ash", portalCode = "TB", price = 0, muberEats = "W" },
    { customer = "Rill Fox", portalCode = "ORG", price = 4, muberEats = "FW" },
    { customer = "Soren Hald", portalCode = "UC", price = 3 },
    { customer = "Tamsin Cole", portalCode = "TB", price = 5, muberEats = "F" },
    { customer = "Uldric Fen", portalCode = "ORG", price = 0, muberEats = "FW" },
}

-- Latest first (outgoing[1] is the newest): the Pending request to
-- Seed Mage 1 leads so the "Latest request" line and the Cancel
-- button are reachable from the seed alone, and the several
-- Accepted unrated rides behind it queue up so the offline-drop
-- advance can be exercised (artificial names never answer, so each
-- rating drops and the queue moves on). Sixteen older rides
-- (reviewed or declined, never in the rate queue) follow so
-- Statistics shows a full ride-history block of many entries.
Seed.Outgoing = {
    { mage = "Seed Mage 1", portalCode = "ORG", price = 2, status = "Pending" },
    -- Short and maximum-length (25-char: 12-letter first name +
    -- space + 12-letter surname) names lead the rate queue, so the
    -- rate row's name-adaptive star placement can be verified in
    -- game. The short name is a valid first+last name, as every
    -- Forever display name is.
    { mage = "Al Bo", portalCode = "UC", price = 3, status = "Accepted" },
    { mage = "AAAAAAAAAAAA BBBBBBBBBBBB", portalCode = "TB", price = 2, status = "Accepted" },
    { mage = "Seed Mage 4", portalCode = "ORG", price = 1, status = "Accepted" },
    { mage = "Zed Archer", portalCode = "ORG", price = 5, status = "Accepted", reviewed = true, rating = 5 },
    { mage = "Kara Vane", portalCode = "TB", price = 2, status = "Accepted", reviewed = true, rating = 4 },
    { mage = "Borin Stone", portalCode = "UC", price = 2, status = "Accepted", reviewed = true, rating = 3 },
    { mage = "Lyra Dawn", portalCode = "TB", price = 1, status = "Declined" },
    { mage = "Mogul Rex", portalCode = "UC", price = 4, status = "Accepted", reviewed = true, rating = 2 },
    { mage = "Pippa Vale", portalCode = "ORG", price = 2, status = "Accepted", reviewed = true, rating = 5 },
    { mage = "Harg Stone", portalCode = "TB", price = 5, status = "Accepted", reviewed = true, rating = 4 },
    { mage = "Velda Quick", portalCode = "ORG", price = 3, status = "Declined" },
    { mage = "Orlan Grey", portalCode = "ORG", price = 1, status = "Accepted", reviewed = true, rating = 4 },
    { mage = "Sable Moon", portalCode = "UC", price = 1, status = "Accepted", reviewed = true, rating = 5 },
    { mage = "Thane Iron", portalCode = "TB", price = 1, status = "Accepted", reviewed = true, rating = 3 },
    { mage = "Tove Lind", portalCode = "ORG", price = 0, status = "Accepted", reviewed = true, rating = 4 },
    { mage = "Seed Mage 3", portalCode = "TB", price = 2, status = "Accepted", reviewed = true, rating = 5 },
    { mage = "Seed Mage 2", portalCode = "UC", price = 3, status = "Declined" },
    { mage = "Seed Mage 5", portalCode = "ORG", price = 2, status = "Accepted", reviewed = true, rating = 4 },
    { mage = "Seed Mage 6", portalCode = "TB", price = 1, status = "Declined" },
}

-- Apply the seed set to the runtime state: listings and presence in
-- NS.State, pending incoming and outgoing requests in MuberDB.
-- Fresh tables each time, so re-applying replaces expired state
-- instead of accumulating it.
function Seed.Apply()
    if not MuberDB or not NS.State then return false end
    local UtilMod = NS.Mod("Core.Util")
    local now = UtilMod.Now()
    local listings = {}
    for _, entry in ipairs(Seed.Listings) do
        local prices = {}
        for _, pair in ipairs(entry.prices) do prices[pair[1]] = pair[2] end
        listings[UtilMod.NameKey(entry.name)] = {
            name = entry.name, zone = entry.zone, prices = prices,
            rating = entry.rating, ratingCount = entry.ratingCount,
            note = entry.note, food = entry.food, water = entry.water,
            seen = now,
        }
    end
    NS.State.listings = listings
    local presence = {}
    for _, entry in ipairs(Seed.Presence) do
        presence[UtilMod.NameKey(entry.name)] = {
            name = entry.name, zone = entry.zone, level = entry.level, seen = now,
        }
    end
    NS.State.presence = presence
    local incoming = {}
    for _, entry in ipairs(Seed.Incoming) do
        local record = {
            customer = entry.customer, portalCode = entry.portalCode,
            price = entry.price, status = "New", transport = "ADDON",
            created = now,
        }
        if entry.muberEats then
            record.muberEats = entry.muberEats
            local quote = {}
            if entry.muberEats:find("F", 1, true) then quote.food = Seed.EatsQuote.food end
            if entry.muberEats:find("W", 1, true) then quote.water = Seed.EatsQuote.water end
            record.quotedEatsPrices = quote
        end
        incoming[#incoming + 1] = record
    end
    MuberDB.incoming = incoming
    local outgoing = {}
    for _, entry in ipairs(Seed.Outgoing) do
        local record = {
            mage = entry.mage, whisperAddress = entry.mage,
            portalCode = entry.portalCode, price = entry.price,
            transport = "ADDON", status = entry.status, created = now,
        }
        if entry.reviewed then record.reviewed, record.rating = true, entry.rating end
        outgoing[#outgoing + 1] = record
    end
    MuberDB.outgoing = outgoing
    if NS.UI then NS.UI:Refresh() end
    UtilMod.Print("Playtest seed applied: " .. #Seed.Listings .. " listings, " ..
        #Seed.Incoming .. " incoming requests, " .. #Seed.Outgoing ..
        " outgoing requests. /muber seed re-applies it.")
    return true
end

-- Auto-seed once on login when tools/seed.lua set the flag. The
-- flag clears first, so a later /reload does not re-seed; only
-- /muber seed (or a fresh tools/seed.lua run) applies it again.
-- PLAYER_LOGIN, not ADDON_LOADED: Database.Initialize must run
-- first so the flag and the expired-request cleanup are settled.
if type(CreateFrame) == "function" then
    local seedFrame = CreateFrame("Frame")
    seedFrame:RegisterEvent("PLAYER_LOGIN")
    seedFrame:SetScript("OnEvent", function(_, event)
        if event ~= "PLAYER_LOGIN" then return end
        if MuberDB and MuberDB.playtestSeed then
            MuberDB.playtestSeed = false
            Seed.Apply()
        end
    end)
end

-- /muber seed re-applies the seed. Wrapping the dispatch set by
-- Core/Commands.lua (which loads before this file) keeps the seed
-- command out of production code entirely.
if type(SlashCmdList) == "table" and type(SlashCmdList.MUBER) == "function" then
    local previous = SlashCmdList.MUBER
    SlashCmdList.MUBER = function(input)
        local command = tostring(input or ""):match("^(%S*)")
        if command and command:lower() == "seed" then
            Seed.Apply()
        else
            previous(input)
        end
    end
end
