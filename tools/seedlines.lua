-- Playtest seed lines: render the /run set from Core/Seed.lua.
--
-- Usage:
-- lua5.1 tools/seedlines.lua
--
-- Prints the /run lines to paste after login (window open on Find)
-- when testing a clean build. Playtest writeups paste this output
-- verbatim; never retype a line. tools/check.lua check 9 proves the
-- copy in the muberx-playtest skill is byte-identical to this output
-- and executes the lines in a sandbox, so a brace typo or a drifted
-- copy fails the gate.
--
-- Core/Seed.lua is the single source of truth for the seed data:
-- seed builds apply it in-game (auto-seed on login, /muberx seed to
-- re-apply), and this tool renders the same data as /run lines for
-- clean builds. Keys are computed with NameKey (lowercase, spaces
-- and hyphens stripped), never hand-typed. Every line stays at or
-- below the 255-character chat cap.
--
-- SavedVariables seeds (favorites, stats) go through tools/seed.lua,
-- not this file: listings, presence and pending requests are
-- runtime-only state.
--
-- Lua 5.1 only.

local scriptPath = (arg and arg[0]) or "tools/seedlines.lua"
local scriptDir = scriptPath:match("^(.*)[/\\][^/\\]*$") or "."

local function NameKey(name)
    return (name:lower():gsub("[%s%-]", ""))
end

-- Load Core/Seed.lua with a stub namespace. The module only defines
-- data and Apply at load time (dependencies resolve lazily inside
-- Apply), so a Module stub that hands back a plain table suffices.
local function LoadSeedData()
    local seedNS = { Modules = {} }
    seedNS.Module = function(name)
        local module = {}
        seedNS.Modules[name] = module
        return module
    end
    local chunk = assert(loadfile(scriptDir .. "/../Core/Seed.lua"),
        "cannot load Core/Seed.lua for seed lines")
    chunk("MuberX", seedNS)
    assert(seedNS.Seed, "Core/Seed.lua did not define Seed")
    return seedNS.Seed
end

local SeedData = LoadSeedData()
local LISTINGS, PRESENCE, INCOMING, OUTGOING =
    SeedData.Listings, SeedData.Presence, SeedData.Incoming, SeedData.Outgoing
local EATS_QUOTE = SeedData.EatsQuote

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
        "rider=" .. Quote(entry.rider),
        "portalCode=" .. Quote(entry.portalCode),
        "price=" .. tostring(entry.price),
        'status="New"', 'transport="ADDON"',
    }
    if entry.muberxXEats then
        parts[#parts + 1] = "muberxXEats=" .. Quote(entry.muberxXEats)
        -- The quote a live request would carry, per booked eat.
        local quoteParts = {}
        if entry.muberxXEats:find("F", 1, true) then quoteParts[#quoteParts + 1] = "food=" .. tostring(EATS_QUOTE.food) end
        if entry.muberxXEats:find("W", 1, true) then quoteParts[#quoteParts + 1] = "water=" .. tostring(EATS_QUOTE.water) end
        parts[#parts + 1] = "quotedEatsPrices={" .. table.concat(quoteParts, ",") .. "}"
    end
    if entry.rating then
        parts[#parts + 1] = "rating=" .. Quote(entry.rating)
        parts[#parts + 1] = "ratingCount=" .. tostring(entry.ratingCount)
    end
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
        lines[#lines + 1] = "/run MuberXSeed({" .. table.concat(batch, ",") .. "})"
    end
    return lines
end

function BuildLines()
    local lines = {}
    lines[#lines + 1] = "/run MuberXSeed=function(d) for _,e in ipairs(d) do MuberX.State.listings[e[1]]={name=e[2],zone=e[3],prices=e[4],rating=e[5],ratingCount=e[6],note=e[7],food=e[8],water=e[9],seen=time()} end; MuberX.UI:Refresh() end"
    -- The first listing rides alone: its 19-char zone and 48-char
    -- note leave no room for a second entry under the chat cap.
    lines[#lines + 1] = "/run MuberXSeed({" .. ListingEntry(LISTINGS[1]) .. "})"
    for _, line in ipairs(Chunked({ unpack(LISTINGS, 2) }, 2, ListingEntry)) do lines[#lines + 1] = line end
    local presence = {}
    for _, entry in ipairs(PRESENCE) do presence[#presence + 1] = PresenceEntry(entry) end
    lines[#lines + 1] = "/run MuberX.State.presence={" .. table.concat(presence, ",") .. "}; MuberX.UI:Refresh()"
    -- One incoming request per line (two per line busts the chat
    -- cap once the eats flag rides): the first line assigns the set,
    -- later lines append through the same pattern as the outgoing
    -- Accepted ride below.
    for index, entry in ipairs(INCOMING) do
        if index == 1 then
            lines[#lines + 1] = "/run MuberXDB.incoming={" .. IncomingEntry(entry) .. "}; MuberX.UI:Refresh()"
        else
            lines[#lines + 1] = "/run MuberXDB.incoming[#MuberXDB.incoming+1]=" .. IncomingEntry(entry) .. "; MuberX.UI:Refresh()"
        end
    end
    local function OutgoingEntry(entry)
        local rendered = "{driver=" .. Quote(entry.driver) .. ",whisperAddress=" .. Quote(entry.driver) ..
            ",portalCode=" .. Quote(entry.portalCode) .. ",price=" .. tostring(entry.price) ..
            ',transport="ADDON",status=' .. Quote(entry.status) .. ",created=time()"
        if entry.reviewed then rendered = rendered .. ",reviewed=true,rating=" .. tostring(entry.rating) end
        return rendered .. "}"
    end
    lines[#lines + 1] = "/run MuberXDB.outgoing={" .. OutgoingEntry(OUTGOING[1]) .. "}; MuberX.UI:Refresh()"
    for index = 2, #OUTGOING do
        lines[#lines + 1] = "/run MuberXDB.outgoing[#MuberXDB.outgoing+1]=" .. OutgoingEntry(OUTGOING[index]) .. "; MuberX.UI:Refresh()"
    end
    for _, line in ipairs(lines) do
        assert(#line <= 255, "seed line over the 255-char chat cap: " .. line)
    end
    return lines
end

if arg and arg[0] and arg[0]:match("seedlines%.lua$") then
    for _, line in ipairs(BuildLines()) do print(line) end
end

return BuildLines
