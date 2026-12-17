-- SavedVariables defaults and migration tests.
local T = ...

T.test("fresh database gets defaults", function()
    local world = T.newWorld()
    local client = world:addClient("Alice")
    T.settle(world)
    local db = client.env.MuberDB
    T.eq(db.schemaVersion, 12)
    T.eq(db.defaultPrice, 1)
    T.eq(db.earnings, 0)
    T.eq(db.online, false)
    T.eq(db.free, false)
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
    T.eq(db.schemaVersion, 12)
    for _, key in ipairs({ "peers", "direct", "candidates", "offline", "seenMages" }) do
        T.ok(type(db.network[key]) == "table", "network." .. key .. " is a table")
    end
    T.clean(world)
end)