-- Stats tests: the zeroed-stats schema migration, corrupt counter
-- cleaning and the stats tab rows (MUB-33).

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 } -- Portal: SW, IF, DN

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

T.test("a schema 13 database without stats migrates to zeroed stats (MUB-33)", function()
    -- v13 saves predate the stats root; Initialize must fill in the default
    -- shape instead of erroring on the missing table.
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { schemaVersion = 13, online = true } })
    T.settle(world)

    local stats = client.env.MuberDB.stats
    T.ok(stats, "the stats root exists after migration")
    T.eq(stats.provider.portals, 0, "provider counters start at zero")
    T.eq(stats.provider.gold, 0)
    T.eq(stats.rider.requests, 0, "rider counters start at zero")
    T.eq(stats.rider.gold, 0)
    T.ok(type(stats.provider.perCity) == "table", "per-city tables exist")
    T.clean(world)
end)

T.test("corrupt stats counters and unknown per-city codes are cleaned (MUB-33)", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = {
        stats = {
            provider = { portals = "banana", gold = -5, perCity = { SW = { portals = "x", gold = 2 }, ZZ = { portals = 9 } } },
            rider = { requests = 3 },
        },
    } })
    T.settle(world)

    local stats = client.env.MuberDB.stats
    T.eq(stats.provider.portals, 0, "a non-numeric counter falls back to zero")
    T.eq(stats.provider.gold, 0, "a negative counter falls back to zero")
    T.eq(stats.provider.perCity.SW.portals, 0, "a corrupt per-city counter falls back to zero")
    T.eq(stats.provider.perCity.SW.gold, 2, "a valid per-city counter survives")
    T.eq(stats.provider.perCity.ZZ, nil, "an unknown city code is dropped")
    T.eq(stats.rider.requests, 3, "a valid rider counter survives")
    T.clean(world)
end)

T.test("the stats tab renders provider and rider rows from the counters (MUB-33)", function()
    local world = T.newWorld()
    local client = world:addClient("M", { spells = ALLIANCE_MAGE_SPELLS, db = {
        stats = {
            provider = {
                portals = 3, gold = 2.5, reviewsReceived = 2, reviewPoints = 7, muberEats = 1,
                perCity = { SW = { portals = 2, gold = 2 }, IF = { portals = 1, gold = 0.5 } },
            },
            rider = {
                requests = 5, accepted = 3, gold = 4, muberEatsRequested = 2,
                perCity = { SW = { requests = 4, accepted = 2, gold = 3 } },
            },
        },
    } })
    T.settle(world)

    local ui = openWindow(client)
    ui:SelectTab("stats")

    -- Collect the rendered rows from each column pool.
    local function statsText(column)
        local parts = {}
        for _, label in ipairs(ui.statsLines[column]) do
            if label.text and label.text ~= "" then parts[#parts + 1] = label.text end
        end
        return table.concat(parts, "\n")
    end

    local providerText = statsText("provider")
    T.ok(providerText:find("As a Driver", 1, true), providerText)
    T.ok(providerText:find("Accepted portals: 3", 1, true), providerText)
    T.ok(providerText:find("Gold earned: 2.50g", 1, true), providerText)
    T.ok(providerText:find("Reviews received: 2 (avg 3.5/5)", 1, true), providerText)
    T.ok(providerText:find("Muber Eats provided: 1", 1, true), providerText)
    T.ok(providerText:find("Per city:", 1, true), providerText)
    T.ok(providerText:find("Stormwind: 2 portals, 2g", 1, true), providerText)
    T.ok(providerText:find("Ironforge: 1 portal, 0.50g", 1, true), providerText)
    T.ok(not providerText:find("Darnassus", 1, true), "a city without a row stays hidden")

    local riderText = statsText("rider")
    T.ok(riderText:find("As a Rider", 1, true), riderText)
    T.ok(riderText:find("Requests sent: 5", 1, true), riderText)
    T.ok(riderText:find("Accepted: 3", 1, true), riderText)
    T.ok(riderText:find("Gold spent: 4g", 1, true), riderText)
    T.ok(riderText:find("Muber Eats requested: 2", 1, true), riderText)
    T.ok(riderText:find("Per city:", 1, true), riderText)
    T.ok(riderText:find("Stormwind: 4 requests, 2 accepted, 3g", 1, true), riderText)
    T.clean(world)
end)
