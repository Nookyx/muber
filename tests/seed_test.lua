-- Playtest seed builds: Core/Seed.lua applies the seeded state, the
-- SavedVariables flag auto-seeds on login, and /muber seed re-applies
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
    chunk("Muber", seedNS)
    return #seedNS.Seed.Listings, #seedNS.Seed.Presence, #seedNS.Seed.Incoming, #seedNS.Seed.Outgoing
end

T.test("Seed.Apply populates listings, presence and pending requests", function()
    local listingCount, presenceCountExpected, incomingCount, outgoingCount = SeedCounts()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local NS = client.env.Muber
    T.ok(NS.Seed, "the seed module loads")
    T.ok(NS.Seed.Apply(), "Apply succeeds")

    local listings = NS.State.listings
    local count = 0
    for _ in pairs(listings) do count = count + 1 end
    T.eq(count, listingCount, "seeded listing count matches Core/Seed.lua")
    T.eq(listings["aaaaaaaaaaaabbbbbbbbbbbb"].zone, "Stranglethorn Vale", "the AAAA listing is in Stranglethorn Vale")
    T.eq(listings["tovelind"].prices.TB, 0, "Tove offers Thunder Bluff free")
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
    T.eq(#client.env.MuberDB.incoming, incomingCount, "seeded incoming count matches Core/Seed.lua")
    local maxRow = client.env.MuberDB.incoming[7]
    T.eq(maxRow.customer, "AAAAAAAAAAAA BBBBBBBBBBBB", "the worst-case row uses the 25-char name cap")
    T.eq(maxRow.portalCode, "TB", "the worst-case row targets Thunder Bluff")
    T.eq(maxRow.price, 9.99, "the worst-case row uses the 9.99g price cap")
    T.eq(maxRow.muberEats, "FW", "the worst-case row requests both eats")
    T.eq(#client.env.MuberDB.outgoing, outgoingCount, "seeded outgoing count matches Core/Seed.lua")
    T.eq(client.env.MuberDB.outgoing[1].status, "Pending", "the latest outgoing request is pending, so the Latest request line and the Cancel button agree")
    T.eq(client.env.MuberDB.outgoing[1].mage, "Seed Mage 1", "the pending ride targets the seeded Seed Mage 1 listing")
    T.eq(client.env.MuberDB.outgoing[2].status, "Accepted", "an accepted ride waits behind the pending one")
    T.eq(client.env.MuberDB.outgoing[3].status, "Accepted", "a second accepted ride waits behind that")
    T.eq(client.env.MuberDB.outgoing[4].status, "Accepted", "a third accepted ride waits behind that")
    T.clean(world)
end)

T.test("seeded eats requests carry a quote that survives a default price change", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    T.ok(client.env.Muber.Seed.Apply(), "Apply succeeds")

    local foodRow = client.env.MuberDB.incoming[3]
    T.eq(foodRow.muberEats, "F", "the third seeded request books food")
    T.eq(foodRow.quotedEatsPrices and foodRow.quotedEatsPrices.food, 9.99, "the seeded food request quotes the 9.99g default")
    T.eq(client.env.MuberDB.incoming[5].quotedEatsPrices and client.env.MuberDB.incoming[5].quotedEatsPrices.water, 9.99, "the seeded both-eats request quotes water too")

    -- Setting the default free must not move a seeded pending row.
    client.env.MuberDB.eatsDefaultPrice = 0
    local ui = H.openWindow(client)
    ui:SelectTab("portals")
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
    for _ in pairs(client.env.Muber.State.listings) do count = count + 1 end
    T.eq(count, 15, "login with the flag seeds the listings")
    T.eq(#client.env.MuberDB.incoming, 14, "login with the flag seeds the incoming requests")
    T.eq(client.env.MuberDB.playtestSeed, false, "the flag clears so a reload does not re-seed")
    T.clean(world)
end)

T.test("/muber seed re-applies the seed after the listings expire", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    client.env.Muber.State.listings = {}
    client.env.MuberDB.incoming = {}
    client.env.SlashCmdList.MUBER("seed")
    local count = 0
    for _ in pairs(client.env.Muber.State.listings) do count = count + 1 end
    T.eq(count, 15, "the command restores the listings")
    T.eq(#client.env.MuberDB.incoming, 14, "the command restores the incoming requests")
    T.clean(world)
end)
