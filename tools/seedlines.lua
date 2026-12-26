-- Playtest seed lines: the single source of truth for the /run set.
--
-- Usage:
--   lua5.1 tools/seedlines.lua
--
-- Prints the /run lines to paste after login (window open on Find).
-- Playtest writeups paste this output verbatim; never retype a line.
-- tools/check.lua check 9 proves the copy in the muber-playtest
-- skill is byte-identical to this output and executes the lines in a
-- sandbox, so a brace typo or a drifted copy fails the gate.
--
-- The data below is Horde-only (client A is Horde). Keys are computed
-- with NameKey (lowercase, spaces and hyphens stripped), never
-- hand-typed, so selection and favorites always resolve. Every line
-- stays at or below the 255-character chat cap: the listings split
-- two per line and the incoming requests split two per line.
--
-- SavedVariables seeds (favorites, stats) go through tools/seed.lua,
-- not this file: listings, presence and pending requests are
-- runtime-only state.
--
-- Lua 5.1 only.

local function NameKey(name)
    return (name:lower():gsub("[%s%-]", ""))
end

-- Listing entry: name, zone, ordered {code, price} pairs, rating,
-- ratingCount, note, food, water. Trailing nils stay explicit so the
-- helper's field slots line up.
local LISTINGS = {
    { name = "AAAAAAAAAAAA BBBBBBBBBBBB", zone = "Stranglethorn Vale",
      prices = { { "ORG", 2 }, { "UC", 3 }, { "TB", 0 } },
      rating = 4.5, ratingCount = 3,
      note = "Waits by the fire mast, whisper before casting", food = 2, water = 1 },
    { name = "Freyja Frost", zone = "Thunder Bluff",
      prices = { { "ORG", 0 }, { "UC", 0 }, { "TB", 0 } } },
    { name = "AAAAAAAAAAAA CCCCCCCCCCCC", zone = "Thunder Bluff",
      prices = { { "ORG", 3 }, { "TB", 0 } }, rating = 4, ratingCount = 2 },
    { name = "Zed Archer", zone = "Thunder Bluff",
      prices = { { "ORG", 5 } }, rating = 4, ratingCount = 1 },
    { name = "Kara Vane", zone = "Orgrimmar",
      prices = { { "TB", 2 } }, water = 1 },
}

local PRESENCE = {
    { name = "Old Friend", zone = "Orgrimmar", level = 42 },
    { name = "Seed Mage 1", zone = "Thunder Bluff", level = 60 },
}

-- Incoming requests: all price/eats combinations (paid/free portal
-- price x no eats, food, water, both). muberEats rides as "F", "W",
-- or "FW".
local INCOMING = {
    { customer = "Seed Rider", portalCode = "ORG", price = 3 },
    { customer = "Seed Rider 2", portalCode = "UC", price = 0 },
    { customer = "Seed Rider 3", portalCode = "TB", price = 3, muberEats = "F" },
    { customer = "Seed Rider 4", portalCode = "ORG", price = 3, muberEats = "W" },
    { customer = "Seed Rider 5", portalCode = "TB", price = 0, muberEats = "FW" },
    { customer = "Seed Rider 6", portalCode = "UC", price = 5, muberEats = "FW" },
}

local function Quote(value)
    return string.format("%q", value)
end

local function PriceTable(pairs)
    local parts = {}
    for _, pair in ipairs(pairs) do parts[#parts + 1] = pair[1] .. "=" .. tostring(pair[2]) end
    return "{" .. table.concat(parts, ",") .. "}"
end

local function ListingEntry(entry)
    local parts = {
        Quote(NameKey(entry.name)), Quote(entry.name), Quote(entry.zone),
        PriceTable(entry.prices),
        tostring(entry.rating or "nil"), tostring(entry.ratingCount or "nil"),
        entry.note and Quote(entry.note) or "nil",
        tostring(entry.food or "nil"), tostring(entry.water or "nil"),
    }
    return "{" .. table.concat(parts, ",") .. "}"
end

local function PresenceEntry(entry)
    return NameKey(entry.name) .. "={name=" .. Quote(entry.name) ..
        ",zone=" .. Quote(entry.zone) .. ",level=" .. tostring(entry.level) ..
        ",seen=time()}"
end

local function IncomingEntry(entry)
    local parts = {
        "customer=" .. Quote(entry.customer),
        "portalCode=" .. Quote(entry.portalCode),
        "price=" .. tostring(entry.price),
        'status="New"', 'transport="ADDON"',
    }
    if entry.muberEats then parts[#parts + 1] = "muberEats=" .. Quote(entry.muberEats) end
    parts[#parts + 1] = "created=time()"
    return "{" .. table.concat(parts, ",") .. "}"
end

local function Chunked(entries, size, render)
    local lines = {}
    for start = 1, #entries, size do
        local batch = {}
        for index = start, math.min(start + size - 1, #entries) do
            batch[#batch + 1] = render(entries[index])
        end
        lines[#lines + 1] = "/run MuberSeed({" .. table.concat(batch, ",") .. "})"
    end
    return lines
end

function BuildLines()
    local lines = {}
    lines[#lines + 1] = "/run MuberSeed=function(d) for _,e in ipairs(d) do Muber.State.listings[e[1]]={name=e[2],zone=e[3],prices=e[4],rating=e[5],ratingCount=e[6],note=e[7],food=e[8],water=e[9],seen=time()} end; Muber.UI:Refresh() end"
    -- The first listing rides alone: its 19-char zone and 48-char
    -- note leave no room for a second entry under the chat cap.
    lines[#lines + 1] = "/run MuberSeed({" .. ListingEntry(LISTINGS[1]) .. "})"
    for _, line in ipairs(Chunked({ unpack(LISTINGS, 2) }, 2, ListingEntry)) do lines[#lines + 1] = line end
    local presence = {}
    for _, entry in ipairs(PRESENCE) do presence[#presence + 1] = PresenceEntry(entry) end
    lines[#lines + 1] = "/run Muber.State.presence={" .. table.concat(presence, ",") .. "}; Muber.UI:Refresh()"
    -- One incoming request per line (two per line busts the chat
    -- cap once the eats flag rides): the first line assigns the set,
    -- later lines append through the same pattern as the outgoing
    -- Accepted ride below.
    for index, entry in ipairs(INCOMING) do
        if index == 1 then
            lines[#lines + 1] = "/run MuberDB.incoming={" .. IncomingEntry(entry) .. "}; Muber.UI:Refresh()"
        else
            lines[#lines + 1] = "/run MuberDB.incoming[#MuberDB.incoming+1]=" .. IncomingEntry(entry) .. "; Muber.UI:Refresh()"
        end
    end
    lines[#lines + 1] = '/run MuberDB.outgoing={{mage="Seed Mage 1",whisperAddress="Seed Mage 1",portalCode="ORG",price=2,transport="ADDON",status="Pending",created=time()}}; Muber.UI:Refresh()'
    lines[#lines + 1] = '/run MuberDB.outgoing[#MuberDB.outgoing+1]={mage="Seed Mage 2",whisperAddress="Seed Mage 2",portalCode="UC",price=3,transport="ADDON",status="Accepted",created=time()}; Muber.UI:Refresh()'
    for _, line in ipairs(lines) do
        assert(#line <= 255, "seed line over the 255-char chat cap: " .. line)
    end
    return lines
end

if arg and arg[0] and arg[0]:match("seedlines%.lua$") then
    for _, line in ipairs(BuildLines()) do print(line) end
end

return BuildLines
