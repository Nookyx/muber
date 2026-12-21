-- SavedVariables defaults and migration tests.
local T = ...

T.test("fresh database gets defaults", function()
    local world = T.newWorld()
    local client = world:addClient("Alice")
    T.settle(world)
    local db = client.env.MuberDB
    T.eq(db.schemaVersion, 16)
    T.eq(db.defaultPrice, 1)
    T.eq(db.earnings, 0)
    T.eq(db.stats.provider.portals, 0) -- MUB-33 stats root
    T.eq(db.stats.rider.gold, 0)
    T.eq(db.online, false)
    T.eq(db.free, false)
    T.eq(db.offerFood, false) -- MUB-34 refreshment offers
    T.eq(db.offerDrink, false)
    T.eq(db.foodPrice, "")
    T.eq(db.drinkPrice, "")
    T.eq(db.note, "") -- MUB-36 driver note
    T.clean(world)
end)

T.test("legacy destination names migrate to portal codes", function()
    local world = T.newWorld()
    local client = world:addClient("Alice", { db = {
        destinations = { Stormwind = true, Ironforge = false, Nowhere = true },
    } })
    T.settle(world)
    local db = client.env.MuberDB
    T.eq(db.destinations.SW, true)          -- Stormwind copied to its code
    T.eq(db.destinations.Stormwind, nil)    -- name keys are removed
    T.eq(db.destinations.IF, false)         -- false is still a value, copied as-is
    T.eq(db.destinations.Ironforge, nil)
    T.eq(db.destinations.Nowhere, true)     -- unknown keys are preserved
    T.clean(world)
end)

T.test("legacy price migrates to defaultPrice", function()
    local world = T.newWorld()
    local client = world:addClient("Alice", { db = { price = 7 } })
    T.settle(world)
    local db = client.env.MuberDB
    T.eq(db.defaultPrice, 7)
    T.clean(world)
end)

T.test("existing defaultPrice wins over legacy price", function()
    local world = T.newWorld()
    local client = world:addClient("Alice", { db = { price = 7, defaultPrice = 3 } })
    T.settle(world)
    T.eq(client.env.MuberDB.defaultPrice, 3)
    T.clean(world)
end)

T.test("login resets online and expires stale requests", function()
    local world = T.newWorld()
    local client = world:addClient("Alice", { db = {
        online = true,
        incoming = { { status = "New", customer = "Bob C" }, { status = "Accepted", customer = "Dan E" } },
        outgoing = { { status = "Pending", mage = "Carol D" }, { status = "Declined", mage = "Erin F" } },
    } })
    T.settle(world)
    local db = client.env.MuberDB
    T.eq(db.online, false) -- advertising always requires an explicit action after login
    T.eq(db.incoming[1].status, "Expired")
    T.eq(db.incoming[2].status, "Accepted") -- settled requests are kept
    T.eq(db.outgoing[1].status, "Expired")
    T.eq(db.outgoing[2].status, "Declined")
    T.clean(world)
end)

T.test("schemaVersion is stamped and network tables exist", function()
    local world = T.newWorld()
    local client = world:addClient("Alice", { db = { schemaVersion = 3 } })
    T.settle(world)
    local db = client.env.MuberDB
    T.eq(db.schemaVersion, 16)
    for _, key in ipairs({ "peers", "direct", "candidates", "offline", "seenMages" }) do
        T.ok(type(db.network[key]) == "table", "network." .. key .. " is a table")
    end
    T.clean(world)
end)

-- MUB-12: the per-portal price memory. An old save without lastPrices
-- migrates to an empty table (no schemaVersion bump: the version is
-- informational and EnsureTable is idempotent), and Initialize sanitizes
-- corrupt entries the way it sanitizes the minimap angle.
T.test("MUB-12: an old save without lastPrices migrates to an empty table", function()
    local world = T.newWorld()
    local client = world:addClient("Alice", { db = { prices = { SW = 7 } } })
    T.settle(world)
    local db = client.env.MuberDB
    T.eq(type(db.lastPrices), "table")
    T.eq(next(db.lastPrices), nil)
    T.clean(world)
end)

T.test("MUB-12: corrupt lastPrices entries are dropped by Initialize", function()
    local world = T.newWorld()
    local client = world:addClient("Alice", { db = {
        lastPrices = { SW = 7, IF = "abc", DN = -1, XX = 5, ORG = 3.5 },
    } })
    T.settle(world)
    local db = client.env.MuberDB
    T.eq(db.lastPrices.SW, 7, "a valid memory survives")
    T.eq(db.lastPrices.IF, nil, "a non-number memory is dropped")
    T.eq(db.lastPrices.DN, nil, "an out-of-range memory is dropped")
    T.eq(db.lastPrices.XX, nil, "an unknown portal code is dropped")
    -- MUB-24 changed this expectation: fractional memories keep their
    -- decimals (rounded to two) instead of flooring to whole gold.
    T.eq(db.lastPrices.ORG, 3.5, "a fractional memory keeps its decimals (MUB-24)")
    T.clean(world)
end)

T.test("MUB-24: a decimal defaultPrice survives Initialize", function()
    local world = T.newWorld()
    local client = world:addClient("Alice", { db = { defaultPrice = 0.5 } })
    T.settle(world)
    T.eq(client.env.MuberDB.defaultPrice, 0.5, "the sub-gold default is kept")
    T.clean(world)
end)

T.test("MUB-23: legacy tip fields on saved requests rename to price", function()
    -- The request rider changed meaning (MUB-23): the field keeps its place
    -- in saved records but is renamed, so old tip data reads as the price
    -- and the stale key never lingers.
    local world = T.newWorld()
    local client = world:addClient("Alice", { db = {
        incoming = { { customer = "Bob", portalCode = "SW", tip = 5, status = "Expired", created = 0 } },
        outgoing = { { mage = "Carol", portalCode = "IF", tip = 3, status = "Expired", created = 0 } },
    } })
    T.settle(world)
    local db = client.env.MuberDB
    T.eq(db.incoming[1].price, 5, "the legacy incoming tip becomes the price")
    T.eq(db.incoming[1].tip, nil, "the stale tip key is gone")
    T.eq(db.outgoing[1].price, 3, "the legacy outgoing tip becomes the price")
    T.eq(db.outgoing[1].tip, nil)
    T.clean(world)
end)