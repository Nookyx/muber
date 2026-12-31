-- Playtest seed builds: Core/Seed.lua applies the seeded state, the
-- SavedVariables flag auto-seeds on login, and /muberx seed re-applies
-- it (listings expire with the listing TTL). Clean builds strip
-- Core/Seed.lua from the zip (tools/package.lua), so this module is
-- only ever loaded in seed builds.

local T, H = ...

-- Seed counts derive from Core/Seed.lua itself, so expanding the
-- seed data changes one file, not this test.
local function SeedCounts()
    local seedNS = { Modules = {} }
    seedNS.Module = function(name)
        local module = {}
        seedNS.Modules[name] = module
        return module
    end
    local chunk = assert(loadfile(T.rootDir .. "/Core/Seed.lua"))
    -- Run in a sandbox whose _G is itself, so the module's
    -- namespace assignment cannot pollute the test process.
    local sandbox = setmetatable({ _G = nil }, { __index = _G })
    sandbox._G = sandbox
    setfenv(chunk, sandbox)
    chunk("MuberX", seedNS)
    return #seedNS.Seed.Listings, #seedNS.Seed.Presence, #seedNS.Seed.Incoming, #seedNS.Seed.Outgoing
end

T.test("Seed.Apply populates listings, presence and pending requests", function()
    local listingCount, presenceCountExpected, incomingCount, outgoingCount = SeedCounts()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local NS = client.env.MuberX
    T.ok(NS.Seed, "the seed module loads")
    T.ok(NS.Seed.Apply(), "Apply succeeds")

    local listings = NS.State.listings
    local count = 0
    for _ in pairs(listings) do count = count + 1 end
    T.eq(count, listingCount, "seeded listing count matches Core/Seed.lua")
    T.eq(listings["threlvastrindunquorathen"].zone, "Stranglethorn Vale", "the maximum-length listing is in Stranglethorn Vale")
    T.eq(listings["velthrisaymara"].prices.TB, 0, "the free-all listing offers Thunder Bluff free")
    local freeFood, freeWater, mixed = false, false, false
    for _, entry in pairs(listings) do
        if entry.food == 0 then freeFood = true end
        if entry.water == 0 then freeWater = true end
        if (entry.food == 0 and type(entry.water) == "number" and entry.water > 0)
            or (entry.water == 0 and type(entry.food) == "number" and entry.food > 0) then
            mixed = true
        end
    end
    T.ok(freeFood, "the seed carries a listing offering food free")
    T.ok(freeWater, "the seed carries a listing offering water free")
    T.ok(mixed, "the seed carries a listing mixing a free eat with a priced one")
    local presenceCount = 0
    for _ in pairs(NS.State.presence) do presenceCount = presenceCount + 1 end
    T.eq(presenceCount, presenceCountExpected, "seeded presence count matches Core/Seed.lua")
    T.eq(#client.env.MuberXDB.incoming, incomingCount, "seeded incoming count matches Core/Seed.lua")
    local maxRow = client.env.MuberXDB.incoming[7]
    T.eq(maxRow.rider, "Threlvastrin Dunquorathen", "the worst-case row uses the 25-char name cap")
    T.eq(maxRow.portalCode, "TB", "the worst-case row targets Thunder Bluff")
    T.eq(maxRow.price, 9.99, "the worst-case row uses the 9.99g price cap")
    T.eq(maxRow.muberxXEats, "FW", "the worst-case row requests both eats")
    -- The pending star pair needs both shapes in one pass: some
    -- riders carry a request-time average, some carry none.
    local rated, unrated = 0, 0
    for _, row in ipairs(client.env.MuberXDB.incoming) do
        if row.rating then rated = rated + 1 else unrated = unrated + 1 end
    end
    T.ok(rated > 0, "some seeded incoming riders carry a rating")
    T.ok(unrated > 0, "some seeded incoming riders carry no rating")
    T.eq(client.env.MuberXDB.incoming[1].rating, "4.5", "the first seeded rider carries a one-decimal average")
    T.eq(client.env.MuberXDB.incoming[1].ratingCount, 2, "the first seeded rider carries a rating count")
    T.eq(client.env.MuberXDB.incoming[2].rating, nil, "the second seeded rider carries no rating")
    T.eq(#client.env.MuberXDB.outgoing, outgoingCount, "seeded outgoing count matches Core/Seed.lua")
    T.eq(client.env.MuberXDB.outgoing[1].status, "Pending", "the latest outgoing request is pending, so the Latest request line and the Cancel button agree")
    T.eq(client.env.MuberXDB.outgoing[1].driver, "Zevkarin Thunvel", "the pending ride targets the seeded Zevkarin Thunvel listing")
    T.eq(client.env.MuberXDB.outgoing[2].status, "Accepted", "an accepted ride waits behind the pending one")
    T.eq(client.env.MuberXDB.outgoing[3].status, "Accepted", "a second accepted ride waits behind that")
    T.eq(client.env.MuberXDB.outgoing[4].status, "Accepted", "a third accepted ride waits behind that")
    T.clean(world)
end)

T.test("seeded eats requests carry a quote that survives a default price change", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    T.ok(client.env.MuberX.Seed.Apply(), "Apply succeeds")

    local foodRow = client.env.MuberXDB.incoming[3]
    T.eq(foodRow.muberxXEats, "F", "the third seeded request books food")
    T.eq(foodRow.quotedEatsPrices and foodRow.quotedEatsPrices.food, 9.99, "the seeded food request quotes the 9.99g default")
    T.eq(client.env.MuberXDB.incoming[5].quotedEatsPrices and client.env.MuberXDB.incoming[5].quotedEatsPrices.water, 9.99, "the seeded both-eats request quotes water too")

    -- Setting the default free must not move a seeded pending row.
    client.env.MuberXDB.eatsDefaultPrice = 0
    local ui = H.openWindow(client)
    ui:SelectTab("offerRides")
    ui:Refresh()
    T.ok(ui.requestRows[3].label.text:find("+ food", 1, true) and ui.requestRows[3].label.text:find("9.99g", 1, true),
        "the seeded pending row keeps its quoted food price")
    T.ok(not ui.requestRows[3].label.text:find("FREE", 1, true), "the seeded pending row does not flip to FREE")
    T.clean(world)
end)

T.test("the playtestSeed flag auto-seeds on login and clears itself", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS, db = { playtestSeed = true } })
    T.settle(world)
    local count = 0
    for _ in pairs(client.env.MuberX.State.listings) do count = count + 1 end
    T.eq(count, 15, "login with the flag seeds the listings")
    T.eq(#client.env.MuberXDB.incoming, 14, "login with the flag seeds the incoming requests")
    T.eq(client.env.MuberXDB.playtestSeed, false, "the flag clears so a reload does not re-seed")
    T.clean(world)
end)

-- Every seeded name is a Forever display name: First Last in Title
-- Case, letters only, each part at most 12 and the whole at most 25
-- (12 + space + 12), with no repeated-letter placeholder part and no
-- triple-letter run. The shape is read from Core/Seed.lua itself, so
-- a new seed name must satisfy it or this test fails.
local function SeedData()
    local seedNS = { Modules = {} }
    seedNS.Module = function(name)
        local module = {}
        seedNS.Modules[name] = module
        return module
    end
    local chunk = assert(loadfile(T.rootDir .. "/Core/Seed.lua"))
    local sandbox = setmetatable({ _G = nil }, { __index = _G })
    sandbox._G = sandbox
    setfenv(chunk, sandbox)
    chunk("MuberX", seedNS)
    return seedNS.Seed
end

local function assertSeedName(name)
    T.ok(type(name) == "string", "seeded name is a string")
    local first, last = name:match("^([A-Z][a-z]+) ([A-Z][a-z]+)$")
    T.ok(first and last, "seeded name is Title Case First Last, letters only: " .. tostring(name))
    T.ok(#first <= 12 and #last <= 12 and #name <= 25,
        "seeded name fits the 12 + space + 12 cap: " .. name)
    T.ok(not first:match("^(.)%1+$") and not last:match("^(.)%1+$"),
        "seeded name has no repeated-letter part: " .. name)
    T.ok(not name:find("(.)%1%1", 1), "seeded name has no triple-letter run: " .. name)
end

T.test("every seeded name is a Title Case First Last within the 25-char cap", function()
    local data = SeedData()
    -- Drivers legitimately recur across tables (a listing is also an
    -- outgoing ride), so uniqueness is per table, not across the set.
    local function checkTable(names)
        local seen = {}
        for _, name in ipairs(names) do
            assertSeedName(name)
            T.ok(not seen[name], "seeded name is unique within its table: " .. name)
            seen[name] = true
        end
    end
    local listings, presence, riders, drivers = {}, {}, {}, {}
    for _, entry in ipairs(data.Listings) do listings[#listings + 1] = entry.name end
    for _, entry in ipairs(data.Presence) do presence[#presence + 1] = entry.name end
    for _, entry in ipairs(data.Incoming) do riders[#riders + 1] = entry.rider end
    for _, entry in ipairs(data.Outgoing) do drivers[#drivers + 1] = entry.driver end
    checkTable(listings)
    checkTable(presence)
    checkTable(riders)
    checkTable(drivers)
    -- The rate queue leads with a short name and a maximum-length one,
    -- and the worst-case incoming row rides the maximum-length name.
    T.ok(#data.Outgoing[2].driver <= 8, "the first rateable name is short")
    T.eq(#data.Outgoing[3].driver, 25, "the second rateable name is the 25-char maximum")
    T.eq(data.Incoming[7].rider, data.Listings[1].name, "the worst-case rider is the maximum-length listing")
    T.eq(#data.Listings[1].name, 25, "the everything listing carries the 25-char maximum")
end)

T.test("/muberx seed re-applies the seed after the listings expire", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    client.env.MuberX.State.listings = {}
    client.env.MuberXDB.incoming = {}
    client.env.SlashCmdList.MUBERX("seed")
    local count = 0
    for _ in pairs(client.env.MuberX.State.listings) do count = count + 1 end
    T.eq(count, 15, "the command restores the listings")
    T.eq(#client.env.MuberXDB.incoming, 14, "the command restores the incoming requests")
    T.clean(world)
end)
