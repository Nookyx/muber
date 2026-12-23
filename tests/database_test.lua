-- SavedVariables defaults and migration tests.
local T = ...

T.test("fresh database gets defaults", function()
    local world = T.newWorld()
    local client = world:addClient("Alice")
    T.settle(world)
    local db = client.env.MuberDB
    T.eq(db.schemaVersion, 18)
    T.eq(db.defaultPrice, 1)
    T.eq(db.earnings, 0)
    T.eq(db.stats.provider.portals, 0) -- MUB-33 stats root
    T.eq(db.stats.rider.gold, 0)
    T.eq(db.online, false)
    T.eq(db.free, false)
    T.eq(db.offerFood, false) -- MUB-34 Muber Eats offers
    T.eq(db.offerWater, false)
    T.eq(db.foodPrice, "")
    T.eq(db.waterPrice, "")
    T.eq(db.note, "") -- MUB-36 driver note
    T.eq(type(db.favorites), "table", "MUB-45 favorites table exists")
    T.clean(world)
end)

T.test("MUB-45: favorite records are sanitized on Initialize", function()
    -- Corrupt or nameless records can never reach the Favorites tab, and
    -- each note goes through SanitizeNote (the same cap writer as the
    -- global driver note).
    local long = ("x"):rep(200)
    local world = T.newWorld()
    local client = world:addClient("Alice", { db = {
        favorites = {
            good = { name = "Bob Builder", note = "  fast   teleports  " },
            nameless = { note = "no name here" },
            broken = "not a table",
            longnote = { name = "Cara Cave", note = long },
        },
    } })
    T.settle(world)
    local db = client.env.MuberDB
    local Util = client.env.Muber.Util
    T.ok(db.favorites[Util.NameKey("Bob Builder")], "a valid record survives")
    T.eq(db.favorites[Util.NameKey("Bob Builder")].note, "fast teleports",
        "the note is whitespace-collapsed")
    T.eq(db.favorites.nameless, nil, "a record without a usable name is dropped")
    T.eq(db.favorites.broken, nil, "a non-table record is dropped")
    T.eq(db.favorites.good, nil, "records live under the NameKey, not the save key")
    T.eq(#db.favorites[Util.NameKey("Cara Cave")].note, client.env.Muber.Constants.NoteMaxChars,
        "an over-long note is capped, not kept")
    T.clean(world)
end)

T.test("MUB-45: favorites re-key by NameKey so duplicate saves merge", function()
    -- The beta.14 feedback saw two rows for one driver: a seed keyed the
    -- favorites table by the raw display name while the toggle keys by
    -- NameKey (lowercase, no spaces or dashes). Initialize re-keys every
    -- record under its NameKey and merges duplicates, keeping a non-empty
    -- note, so old saves and new toggles agree on one record per driver.
    local world = T.newWorld()
    local client = world:addClient("Alice", { db = {
        favorites = {
            ["Kara Stormwind"] = { name = "Kara Stormwind", note = "old note" },
            ["karamage"] = { name = "Kara Stormwind", note = "" },
        },
    } })
    T.settle(world)
    local db = client.env.MuberDB
    local count = 0
    for _ in pairs(db.favorites) do count = count + 1 end
    T.eq(count, 1, "the two key shapes of one driver merge into a single record")
    local record = db.favorites[client.env.Muber.Util.NameKey("Kara Stormwind")]
    T.ok(record, "the merged record lives under the NameKey")
    T.eq(record.note, "old note", "the merged record keeps the non-empty note")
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
    T.eq(db.schemaVersion, 18)
    for _, key in ipairs({ "peers", "direct", "candidates", "offline", "seenMages" }) do
        T.ok(type(db.network[key]) == "table", "network." .. key .. " is a table")
    end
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