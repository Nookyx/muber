-- Playtest seed injector for the SavedVariables file.
--
-- Usage:
-- lua5.1 tools/seed.lua <path-to-MuberX.lua> [seed|clean]
--
-- The client must be fully closed: WoW writes SavedVariables on logout,
-- so editing the file while the client runs gets overwritten.
--
-- Every invocation starts from a clean file: the existing file is backed
-- up to <path>.bak and replaced wholesale, never merged. "clean" writes
-- an empty MuberXDB (Database.Initialize deep-merges the defaults over
-- it on login). "seed" (the default) writes only the seeded fields
-- (favorites, stats, statsByDay); every other key
-- falls back to the Defaults merge, so stale state from a previous
-- session can never leak into a playtest.
--
-- Listings and presence live in NS.State, which is runtime-only and is
-- not saved, so they still go through the short /run command set in the
-- playtest skill. Pending incoming and outgoing requests are runtime
-- seeds too: Database.Initialize expires every New incoming and Pending
-- outgoing record on login, so seeding them in the SV file would be
-- dead on arrival. This tool only handles what SavedVariables can carry.
--
-- Lua 5.1 only.

local path = arg and arg[1]
local mode = (arg and arg[2]) or "seed"
if not path then
    io.stderr:write("usage: lua5.1 tools/seed.lua <path-to-MuberX.lua> [seed|clean]\n")
    os.exit(1)
end
if mode ~= "seed" and mode ~= "clean" then
    io.stderr:write("unknown mode: " .. tostring(mode) .. " (want seed or clean)\n")
    os.exit(1)
end

local function readFile(p)
    local f = io.open(p, "rb")
    if not f then return nil end
    local data = f:read("*a")
    f:close()
    return data
end

local function writeFile(p, data)
    local f, err = io.open(p, "wb")
    if not f then
        io.stderr:write("cannot write " .. p .. ": " .. tostring(err) .. "\n")
        os.exit(1)
    end
    f:write(data)
    f:close()
end

-- WoW-style serializer: string keys as ["key"] = value, sorted for a
-- stable diff; array entries positional. Empty tables stay inline.
local function serialize(value, indent)
    local t = type(value)
    if t == "string" then return string.format("%q", value) end
    if t == "number" or t == "boolean" then return tostring(value) end
    if t ~= "table" then
        io.stderr:write("cannot serialize value of type " .. t .. "\n")
        os.exit(1)
    end
    local isArray = true
    local count = 0
    for k in pairs(value) do
        count = count + 1
        if type(k) ~= "number" or k < 1 or math.floor(k) ~= k then isArray = false end
    end
    if count == 0 then return "{}" end
    local pad = indent .. "    "
    local parts = {}
    if isArray then
        for i = 1, count do
            parts[#parts + 1] = pad .. serialize(value[i], pad)
        end
    else
        local keys = {}
        for k in pairs(value) do keys[#keys + 1] = k end
        table.sort(keys, function(a, b) return tostring(a) < tostring(b) end)
        for _, k in ipairs(keys) do
            parts[#parts + 1] = pad .. "[" .. string.format("%q", tostring(k)) .. "] = " .. serialize(value[k], pad)
        end
    end
    return "{\n" .. table.concat(parts, ",\n") .. ",\n" .. indent .. "}"
end

-- The standard playtest seed set (see the muberx-playtest skill). Keys are
-- NameKey values: lowercase, spaces and hyphens stripped.
local function seedDatabase()
    return {
        -- Seed builds only: the addon applies Core/Seed.lua once on
        -- login when this flag is set, then clears it.
        playtestSeed = true,
        favorites = {
            threlvastrindunquorathen = { name = "Threlvastrin Dunquorathen", note = "Waits by the fire mast" },
            khevrondralik = { name = "Khevron Dralik", note = "Fast rides" },
            aevryssathalor = { name = "Aevryssa Thalor", note = "" },
            krelvorndutharin = { name = "Krelvorn Dutharin", note = "" },
            bravokhadunthrin = { name = "Bravokha Dunthrin", note = "" },
        },
        stats = {
            driver = {
                portals = 12, gold = 34, requestsReceived = 16, reviewsReceived = 3, reviewPoints = 13, muberxXEats = 5,
                perCity = {
                    ORG = { portals = 5, gold = 14 },
                    UC = { portals = 4, gold = 12 },
                    TB = { portals = 3, gold = 8 },
                },
            },
            rider = {
                requests = 4, accepted = 2, gold = 9, muberxXEatsRequested = 3,
                reviewsReceived = 2, reviewPoints = 9,
                perCity = {
                    ORG = { requests = 2, accepted = 1, gold = 4 },
                    UC = { requests = 1, accepted = 1, gold = 3 },
                    TB = { requests = 1, accepted = 0, gold = 2 },
                },
            },
        },
        -- Both eats price boxes empty, so food and water fall back to
        -- the eats default at the 9.99g cap: every eats request row,
        -- including the worst-case row, renders at the longest possible
        -- price text, and checking "free Muber Eats" flips both kinds
        -- to FREE (an explicit own price would keep its value).
        eatsDefaultPrice = 9.99,
        statsByDay = {
            [os.date("%Y-%m-%d")] = {
                ["driver.portals"] = 3, ["driver.gold"] = 7, ["rider.requests"] = 2,
            },
        },
    }
end

if readFile(path) then
    writeFile(path .. ".bak", readFile(path))
    print("backed up existing file to " .. path .. ".bak")
end

local data = mode == "clean" and "MuberXDB = {}\n"
    or ("MuberXDB = " .. serialize(seedDatabase(), "") .. "\n")
writeFile(path, data)

-- The written file must parse as Lua; a broken SV would be silently
-- discarded by the client and the playtest would run unseeded.
local chunk, err = loadfile(path)
if not chunk then
    io.stderr:write("WROTE AN UNPARSEABLE FILE: " .. tostring(err) .. "\n")
    os.exit(1)
end
print("wrote " .. mode .. " SavedVariables to " .. path)
if mode == "seed" then
    print("listings and presence are runtime-only: paste the /run set from the playtest skill after login")
end
