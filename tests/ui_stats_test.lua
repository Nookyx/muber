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

T.test("the stats tab renders provider and rider tables from the counters (MUB-33/MUB-56)", function()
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

    -- MUB-56: each column becomes a table with a gold header over a
    -- hairline divider; the side titles left the row pool for the headers.
    T.eq(ui.statsHeaders.provider.text, "As a Driver", "the provider column header")
    T.eq(ui.statsHeaders.rider.text, "As a Rider", "the rider column header")
    T.eq(ui.statsHeaders.provider.points[1][5], -14, "the headers sit on the header row")
    T.eq(ui.statsHeaders.provider.points[1][4], 34, "the provider header aligns with its rows")
    T.eq(ui.statsHeaders.provider.textColor[1], 1, "the provider header is gold")
    T.eq(ui.statsHeaderDividers.provider.width, 600, "the provider divider spans its column")
    T.eq(ui.statsHeaderDividers.provider.points[1][5], -30, "the divider sits below the headers")
    T.eq(ui.statsHeaderDividers.provider.colorTexture[4], 0.25, "the divider uses the hairline treatment")
    T.eq(ui.statsHeaderDividers.rider.points[1][4], 640, "the rider divider starts at the rider column")

    -- The row pools start below the dividers and keep the 22px pitch.
    T.eq(ui.statsLines.provider[1].points[1][5], -37, "the provider rows start below the divider")
    T.eq(ui.statsLines.provider[2].points[1][5], -37 - 22, "the rows keep the 22px pitch")
    T.eq(ui.statsLines.provider[1].points[1][4], 34, "the provider rows indent past the coin margin")

    -- Collect the rendered rows from each column pool.
    local function statsText(column)
        local parts = {}
        for _, label in ipairs(ui.statsLines[column]) do
            if label.text and label.text ~= "" then parts[#parts + 1] = label.text end
        end
        return table.concat(parts, "\n")
    end

    local providerText = statsText("provider")
    T.ok(providerText:find("Accepted portals: 3", 1, true), providerText)
    T.ok(providerText:find("Gold earned: " .. client.env.Muber.Constants.GoldCode .. "2.50g", 1, true),
        "the earned amount rides in the shared gold: " .. providerText)
    T.ok(providerText:find("Reviews received: 2 (avg 3.5/5)", 1, true), providerText)
    T.ok(providerText:find("Muber Eats provided: 1", 1, true), providerText)
    T.ok(providerText:find("Per city:", 1, true), providerText)
    T.ok(providerText:find("Stormwind: 2 portals, " .. client.env.Muber.Constants.GoldCode .. "2g", 1, true),
        "the per-city gold tail rides in the shared gold")
    T.ok(providerText:find("Ironforge: 1 portal, " .. client.env.Muber.Constants.GoldCode .. "0.50g", 1, true),
        providerText)
    -- MUB-56 v2: the city table lists every own-faction city, always, so a
    -- city without data still shows its zero row.
    T.ok(providerText:find("Darnassus: 0 portals, " .. client.env.Muber.Constants.GoldCode .. "0g", 1, true),
        providerText)
    T.ok(not providerText:find("As a Driver", 1, true), "the side title is no longer a pool row")

    local riderText = statsText("rider")
    T.ok(riderText:find("Requests sent: 5", 1, true), riderText)
    T.ok(riderText:find("Accepted: 3", 1, true), riderText)
    T.ok(riderText:find("Gold spent: " .. client.env.Muber.Constants.GoldCode .. "4g", 1, true),
        "the spent amount rides in the shared gold: " .. riderText)
    T.ok(riderText:find("Muber Eats requested: 2", 1, true), riderText)
    T.ok(riderText:find("Per city:", 1, true), riderText)
    T.ok(riderText:find("Stormwind: 4 requests, 2 accepted, " .. client.env.Muber.Constants.GoldCode .. "3g", 1, true),
        riderText)
    T.ok(riderText:find("Ironforge: 0 requests, 0 accepted, " .. client.env.Muber.Constants.GoldCode .. "0g", 1, true),
        riderText)
    T.ok(not riderText:find("As a Rider", 1, true), "the rider title is no longer a pool row")

    -- MUB-56 v2: every stat row carries its own icon; the per-city
    -- subheader carries none. Provider rows: 1 portals (faction portal
    -- atlas), 2 gold earned (coin), 3 average price earned (coin),
    -- 4 reviews (bundled star), 5 Muber Eats (conjured food), 6
    -- subheader, 7-9 the city rows (city portal icons).
    -- Rider rows: 1 requests (note), 2 accepted (green circle), 3
    -- acceptance rate (note), 4 gold spent (coin), 5 Muber Eats
    -- (conjured food), 6 subheader, 7-9 the city rows.
    local Icons = client.env.Muber.Constants
    T.eq(ui.statsIcons.provider[1].atlas, "mageportalalliance",
        "the portals row carries the faction portal atlas")
    T.ok(ui.statsIcons.provider[1].shown, "the portals row icon shows")
    T.eq(ui.statsIcons.provider[2].texture, Icons.CoinIcon, "the gold-earned row carries the coin")
    T.eq(ui.statsIcons.provider[3].texture, Icons.CoinIcon, "the average-price row carries the coin")
    T.eq(ui.statsIcons.provider[4].texture, Icons.StarIcon, "the reviews row carries the bundled star")
    T.eq(ui.statsIcons.provider[5].texture, Icons.MuberEatsIcons.Food,
        "the Muber Eats row carries the conjured-food icon")
    T.ok(not ui.statsIcons.provider[6].shown, "the per-city subheader carries no icon")
    T.eq(ui.statsIcons.provider[7].texture, Icons.Portals[1].icon,
        "the Stormwind row carries the city portal icon")
    T.eq(ui.statsIcons.provider[8].texture, Icons.Portals[2].icon,
        "the Ironforge row carries the city portal icon")
    T.eq(ui.statsIcons.provider[9].texture, Icons.Portals[3].icon,
        "the Darnassus row carries the city portal icon")
    T.eq(ui.statsIcons.rider[1].texture, Icons.NoteIcon, "the requests row carries the note icon")
    T.eq(ui.statsIcons.rider[2].atlas, "friends-status-online",
        "the accepted row carries the green status circle")
    T.eq(ui.statsIcons.rider[3].texture, Icons.NoteIcon, "the acceptance-rate row carries the note icon")
    T.eq(ui.statsIcons.rider[4].texture, Icons.CoinIcon, "the gold-spent row carries the coin")
    T.eq(ui.statsIcons.rider[5].texture, Icons.MuberEatsIcons.Food,
        "the rider Muber Eats row carries the conjured-food icon")
    T.ok(not ui.statsIcons.rider[6].shown, "the rider subheader carries no icon")
    T.eq(ui.statsIcons.rider[7].texture, Icons.Portals[1].icon,
        "the rider city rows carry the city portal icons")
    T.clean(world)
end)

T.test("MUB-56 v2: the city table is faction-specific", function()
    -- The beta.6 playtest: a Horde client must not show Alliance city stats
    -- and vice versa. The filter runs at render time, so a stray per-city
    -- record from the other faction never reaches the table.
    local world = T.newWorld()
    local client = world:addClient("H", { faction = "Horde", db = {
        stats = {
            provider = { perCity = { SW = { portals = 5, gold = 5 }, ORG = { portals = 2, gold = 2 } } },
            rider = { perCity = { DN = { requests = 3, accepted = 1, gold = 1 } } },
        },
    } })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("stats")

    local function statsText(column)
        local parts = {}
        for _, label in ipairs(ui.statsLines[column]) do
            if label.text and label.text ~= "" then parts[#parts + 1] = label.text end
        end
        return table.concat(parts, "\n")
    end

    local providerText = statsText("provider")
    local gold = client.env.Muber.Constants.GoldCode
    T.ok(providerText:find("Orgrimmar: 2 portals, " .. gold .. "2g", 1, true), providerText)
    T.ok(providerText:find("Undercity: 0 portals, " .. gold .. "0g", 1, true), providerText)
    T.ok(providerText:find("Thunder Bluff: 0 portals, " .. gold .. "0g", 1, true), providerText)
    T.ok(not providerText:find("Stormwind", 1, true),
        "a stray Alliance per-city record never renders on a Horde client")
    T.ok(not providerText:find("Ironforge", 1, true), "no Alliance city rows on a Horde client")
    T.ok(not providerText:find("Darnassus", 1, true), "no Alliance city rows on a Horde client")

    local riderText = statsText("rider")
    T.ok(riderText:find("Orgrimmar: 0 requests, 0 accepted, " .. gold .. "0g", 1, true), riderText)
    T.ok(not riderText:find("Darnassus", 1, true),
        "a stray Alliance rider record never renders on a Horde client")

    -- The Horde client's portal atlas fronts the accepted-portals row.
    T.eq(ui.statsIcons.provider[1].atlas, "mageportalhorde", "the Horde portal atlas fronts the row")
    T.clean(world)
end)

T.test("MUB-56 v3: the city rows align with the icons and the subheader shares the margin", function()
    -- Beta.7 playtest: the city rows carried a hand-computed two-space
    -- indent that pushed their text off the icon column, the icon hung
    -- above the text baseline, and the "Per city:" subheader started at
    -- the text column instead of the icon column. The city text now starts
    -- on the column like every other row, each icon centers vertically on
    -- its label line through its anchor, and the subheader left-aligns
    -- with the icon column.
    local world = T.newWorld()
    local client = world:addClient("M", { spells = ALLIANCE_MAGE_SPELLS, db = {
        stats = {
            provider = { perCity = { SW = { portals = 2, gold = 2 } } },
            rider = { perCity = { SW = { requests = 4, accepted = 2, gold = 3 } } },
        },
    } })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("stats")

    -- The city rows carry no indent: the text starts on the city name.
    T.eq(ui.statsLines.provider[6].text:sub(1, 9), "Stormwind",
        "the provider city row starts on the city name: " .. tostring(ui.statsLines.provider[6].text))
    T.eq(ui.statsLines.rider[6].text:sub(1, 9), "Stormwind",
        "the rider city row starts on the city name: " .. tostring(ui.statsLines.rider[6].text))

    -- The stat rows stay on the text column past the icon margin.
    T.eq(ui.statsLines.provider[1].points[1][4], 34, "the stat rows keep the text column")
    T.eq(ui.statsLines.rider[1].points[1][4], 662, "the rider stat rows keep the text column")

    -- The icon-less subheader left-aligns with the icon column instead.
    T.eq(ui.statsLines.provider[5].points[1][4], 12, "the provider subheader shares the icon margin")
    T.eq(ui.statsLines.rider[5].points[1][4], 640, "the rider subheader shares the icon margin")

    -- The icon centers vertically on the label line through its anchor:
    -- CENTER-to-LEFT of the label, its center 10px left of the label's
    -- left edge (the 16px icon then clears the Modern card border).
    local icon = ui.statsIcons.provider[2]
    T.eq(icon.points[1][1], "CENTER", "the icon centers on the label line")
    T.eq(icon.points[1][2], ui.statsLines.provider[2], "the icon anchors to its label")
    T.eq(icon.points[1][3], "LEFT", "the icon sits left of the label text")
    T.eq(icon.points[1][4], -10, "the icon center clears the label by its half-width")
    T.eq(icon.points[1][5], 0, "the icon shares the label's vertical centre")
    T.clean(world)
end)

T.test("F9: Stats shows acceptance rate and average price earned", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local db = client.env.MuberDB
    db.stats.provider.portals = 4
    db.stats.provider.gold = 10
    db.stats.rider.requests = 4
    db.stats.rider.accepted = 3
    local ui = openWindow(client)
    ui:SelectTab("stats")
    local texts = {}
    for _, line in ipairs(ui.statsLines.provider) do texts[#texts + 1] = line.text end
    for _, line in ipairs(ui.statsLines.rider) do texts[#texts + 1] = line.text end
    local joined = table.concat(texts, "\n")
    T.ok(joined:find("Average price earned:", 1, true), "driver column shows the average price earned")
    T.ok(joined:find("2.50g", 1, true), "the average is gold over accepted portals")
    T.ok(joined:find("Acceptance rate: 75%", 1, true), "rider column shows the acceptance rate")
    T.clean(world)
end)

T.test("Stats shows ride history but no On Muber directory entries", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local NS = client.env.Muber
    local db = client.env.MuberDB
    NS.State.presence = { seedmage1 = { name = "Seed Mage 1", zone = "Thunder Bluff", level = 60, seen = NS.Util.Now() } }
    db.outgoing = { { mage = "Seed Mage 2", portalCode = "UC", price = 3, status = "Accepted", created = NS.Util.Now() } }
    local ui = openWindow(client)
    ui:SelectTab("stats")
    T.eq(ui.statsExtraHeader.text, "Ride History (latest 10)", "the extra section heads as ride history with its cap")
    local joined = ""
    for _, label in ipairs(ui.statsExtraLines) do
        if label.shown then joined = joined .. "\n" .. label.text end
    end
    T.ok(joined:find("Ride: Seed Mage 2", 1, true), "ride history still renders")
    T.ok(not joined:find("On Muber", 1, true), "no On Muber directory entries render")
    T.clean(world)
end)
