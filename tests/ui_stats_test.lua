-- Stats tests: zeroed-stats initialization, corrupt counter
-- cleaning and the stats tab rows.

local T, H = ...


T.test("a database without stats initializes to zeroed stats", function()
    -- A save without the stats root gets the default shape instead of erroring.
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { online = true } })
    T.settle(world)

    local stats = client.env.MuberXDB.stats
    T.ok(stats, "the stats root exists after initialization")
    T.eq(stats.driver.portals, 0, "driver counters start at zero")
    T.eq(stats.driver.gold, 0)
    T.eq(stats.driver.requestsReceived, 0, "driver requests-received counter starts at zero")
    T.eq(stats.rider.requests, 0, "rider counters start at zero")
    T.eq(stats.rider.gold, 0)
    T.ok(type(stats.driver.perCity) == "table", "per-city tables exist")
    T.clean(world)
end)

T.test("corrupt stats counters and unknown per-city codes are cleaned", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = {
        stats = {
            driver = { portals = "banana", gold = -5, perCity = { SW = { portals = "x", gold = 2 }, ZZ = { portals = 9 } } },
            rider = { requests = 3 },
        },
    } })
    T.settle(world)

    local stats = client.env.MuberXDB.stats
    T.eq(stats.driver.portals, 0, "a non-numeric counter falls back to zero")
    T.eq(stats.driver.gold, 0, "a negative counter falls back to zero")
    T.eq(stats.driver.perCity.SW.portals, 0, "a corrupt per-city counter falls back to zero")
    T.eq(stats.driver.perCity.SW.gold, 2, "a valid per-city counter survives")
    T.eq(stats.driver.perCity.ZZ, nil, "an unknown city code is dropped")
    T.eq(stats.rider.requests, 3, "a valid rider counter survives")
    T.clean(world)
end)

T.test("the stats tab renders driver and rider tables from the counters (/)", function()
    local world = T.newWorld()
    local client = world:addClient("M", { spells = H.ALLIANCE_MAGE_SPELLS, db = {
        stats = {
            driver = {
                portals = 3, gold = 2.5, requestsReceived = 4, reviewsReceived = 2, reviewPoints = 7, muberxXEats = 1,
                perCity = { SW = { portals = 2, gold = 2 }, IF = { portals = 1, gold = 0.5 } },
            },
            rider = {
                requests = 5, accepted = 3, gold = 4, muberxXEatsRequested = 2,
                perCity = { SW = { requests = 4, accepted = 2, gold = 3 } },
            },
        },
    } })
    T.settle(world)

    local ui = H.openWindow(client)
    ui:SelectTab("statistics")

    -- each column becomes a table with a gold header over a
    -- hairline divider; the side titles left the row pool for the headers.
    T.eq(ui.statsHeaders.driver.text, "As a Driver", "the driver column header")
    T.eq(ui.statsHeaders.rider.text, "As a Rider", "the rider column header")
    T.eq(ui.statsHeaders.driver.points[1][5], -12, "the headers sit on the header row")
    T.eq(ui.statsHeaders.driver.points[1][4], 34, "the driver header aligns with its rows")
    T.eq(ui.statsHeaders.driver.textColor[1], 1, "the driver header is gold")
    T.eq(ui.statsHeaderDividers.driver.width, 600, "the driver divider spans its column")
    T.eq(ui.statsHeaderDividers.driver.points[1][5], -28, "the divider sits below the headers")
    T.eq(ui.statsHeaderDividers.driver.colorTexture[4], 0.25, "the divider uses the hairline treatment")
    T.eq(ui.statsHeaderDividers.rider.points[1][4], 640, "the rider divider starts at the rider column")

    -- The row pools start below the dividers and keep the 22px pitch.
    T.eq(ui.statsLines.driver[1].points[1][5], -35, "the driver rows start below the divider")
    T.eq(ui.statsLines.driver[2].points[1][5], -35 - 22, "the rows keep the 22px pitch")
    T.eq(ui.statsLines.driver[1].points[1][4], 34, "the driver rows indent past the coin margin")

    -- Collect the rendered rows from each column pool.
    local function statsText(column)
        local parts = {}
        for _, label in ipairs(ui.statsLines[column]) do
            if label.text and label.text ~= "" then parts[#parts + 1] = label.text end
        end
        return table.concat(parts, "\n")
    end

    local driverText = statsText("driver")
    T.ok(driverText:find("Rides given: 3", 1, true), driverText)
    T.ok(driverText:find("Gold earned: " .. client.env.MuberX.Constants.GoldCode .. "2.50g", 1, true),
        "the earned amount rides in the shared gold: " .. driverText)
    T.ok(driverText:find("Average gold earned per ride: " .. client.env.MuberX.Constants.GoldCode .. "0.83g", 1, true),
        "the driver average is confirmed gold over rides given: " .. driverText)
    T.ok(driverText:find("Reviews received: 2 (avg 3.5/5)", 1, true), driverText)
    T.ok(driverText:find("Muber Eats served: 1", 1, true), driverText)
    T.ok(driverText:find("Requests received: 4", 1, true), driverText)
    T.ok(driverText:find("Request acceptance rate: 75%", 1, true), driverText)
    T.ok(driverText:find("Per city:", 1, true), driverText)
    T.ok(driverText:find("Stormwind: 2 portals, " .. client.env.MuberX.Constants.GoldCode .. "2g", 1, true),
        "the per-city gold tail rides in the shared gold")
    T.ok(driverText:find("Ironforge: 1 portal, " .. client.env.MuberX.Constants.GoldCode .. "0.50g", 1, true),
        driverText)
    -- the city table lists every own-faction city, always, so a
    -- city without data still shows its zero row.
    T.ok(driverText:find("Darnassus: 0 portals, " .. client.env.MuberX.Constants.GoldCode .. "0g", 1, true),
        driverText)
    T.ok(not driverText:find("As a Driver", 1, true), "the side title is no longer a pool row")

    local riderText = statsText("rider")
    T.ok(riderText:find("Rides taken: 3", 1, true), riderText)
    T.ok(riderText:find("Gold spent: " .. client.env.MuberX.Constants.GoldCode .. "4g", 1, true),
        "the spent amount rides in the shared gold: " .. riderText)
    T.ok(riderText:find("Average gold spent per ride: " .. client.env.MuberX.Constants.GoldCode .. "1.33g", 1, true),
        "the rider average is confirmed gold over rides taken: " .. riderText)
    T.ok(riderText:find("Reviews received: 0", 1, true), riderText)
    T.ok(riderText:find("Muber Eats requested: 2", 1, true), riderText)
    T.ok(riderText:find("Requests sent: 5", 1, true), riderText)
    T.ok(riderText:find("Request acceptance rate: 60%", 1, true), riderText)
    T.ok(riderText:find("Per city:", 1, true), riderText)
    T.ok(riderText:find("Stormwind: 4 requests, 2 accepted, " .. client.env.MuberX.Constants.GoldCode .. "3g", 1, true),
        riderText)
    T.ok(riderText:find("Ironforge: 0 requests, 0 accepted, " .. client.env.MuberX.Constants.GoldCode .. "0g", 1, true),
        riderText)
    T.ok(not riderText:find("As a Rider", 1, true), "the rider title is no longer a pool row")

    -- every stat row carries its own icon; the per-city
    -- subheader carries none. Rows 1-7 use the same icon in the
    -- same row on both sides: 1 rides (bundled portal art), 2 gold
    -- (coin), 3 average gold per ride (coin_01), 4 reviews (lit
    -- star), 5 Muber Eats (conjured food), 6 requests (sealed
    -- letter), 7 acceptance rate (note). Then the subheader and
    -- the city rows.
    local Icons = client.env.MuberX.Constants
    T.eq(ui.statsIcons.driver[1].texture, Icons.HeaderIcon,
        "the driver rides row carries the bundled portal art")
    T.eq(ui.statsIcons.driver[1].atlas, nil, "the rides row draws no atlas")
    T.ok(ui.statsIcons.driver[1].shown, "the rides row icon shows")
    T.eq(ui.statsIcons.driver[2].texture, Icons.CoinIcon, "the gold-earned row carries the coin")
    T.eq(ui.statsIcons.driver[3].texture, Icons.Coin01Icon, "the average-gold row carries the coin_01 icon")
    T.eq(ui.statsIcons.driver[4].atlas, Icons.StarAtlasLit, "the reviews row carries the lit Auction House star")
    T.eq(ui.statsIcons.driver[4].texture, nil, "the reviews row draws no texture")
    T.eq(ui.statsIcons.driver[5].texture, Icons.MuberXEatsIcons.Food,
        "the Muber Eats row carries the conjured-food icon")
    T.eq(ui.statsIcons.driver[6].texture, Icons.RequestIcon, "the requests row carries the sealed-letter icon")
    T.eq(ui.statsIcons.driver[7].texture, Icons.Note01Icon, "the acceptance-rate row carries the note_01 icon")
    T.ok(not ui.statsIcons.driver[8].shown, "the per-city subheader carries no icon")
    T.eq(ui.statsIcons.driver[9].texture, Icons.Portals[1].icon,
        "the Stormwind row carries the city portal icon")
    T.eq(ui.statsIcons.driver[10].texture, Icons.Portals[2].icon,
        "the Ironforge row carries the city portal icon")
    T.eq(ui.statsIcons.driver[11].texture, Icons.Portals[3].icon,
        "the Darnassus row carries the city portal icon")
    T.eq(ui.statsIcons.rider[1].texture, Icons.HeaderIcon,
        "the rider rides row carries the bundled portal art")
    T.eq(ui.statsIcons.rider[1].atlas, nil, "the rider rides row draws no atlas")
    T.eq(ui.statsIcons.rider[2].texture, Icons.CoinIcon, "the gold-spent row carries the coin")
    T.eq(ui.statsIcons.rider[3].texture, Icons.Coin01Icon, "the average-gold row carries the coin_01 icon")
    T.eq(ui.statsIcons.rider[4].atlas, Icons.StarAtlasLit, "the rider reviews row carries the lit Auction House star")
    T.eq(ui.statsIcons.rider[4].texture, nil, "the rider reviews row draws no texture")
    T.eq(ui.statsIcons.rider[5].texture, Icons.MuberXEatsIcons.Food,
        "the rider Muber Eats row carries the conjured-food icon")
    T.eq(ui.statsIcons.rider[6].texture, Icons.RequestIcon, "the requests row carries the sealed-letter icon")
    T.eq(ui.statsIcons.rider[7].texture, Icons.Note01Icon, "the acceptance-rate row carries the note_01 icon")
    T.eq(ui.statsIcons.rider[2].vertexColor[1], 1, "texture rows reset to untinted white")
    T.ok(not ui.statsIcons.rider[8].shown, "the rider subheader carries no icon")
    T.eq(ui.statsIcons.rider[9].texture, Icons.Portals[1].icon,
        "the rider city rows carry the city portal icons")
    T.clean(world)
end)

T.test(" v2: the city table is faction-specific", function()
    -- The playtest: a Horde client must not show Alliance city stats
    -- and vice versa. The filter runs at render time, so a stray per-city
    -- record from the other faction never reaches the table.
    local world = T.newWorld()
    local client = world:addClient("H", { faction = "Horde", db = {
        stats = {
            driver = { perCity = { SW = { portals = 5, gold = 5 }, ORG = { portals = 2, gold = 2 } } },
            rider = { perCity = { DN = { requests = 3, accepted = 1, gold = 1 } } },
        },
    } })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("statistics")

    local function statsText(column)
        local parts = {}
        for _, label in ipairs(ui.statsLines[column]) do
            if label.text and label.text ~= "" then parts[#parts + 1] = label.text end
        end
        return table.concat(parts, "\n")
    end

    local driverText = statsText("driver")
    local gold = client.env.MuberX.Constants.GoldCode
    T.ok(driverText:find("Orgrimmar: 2 portals, " .. gold .. "2g", 1, true), driverText)
    T.ok(driverText:find("Undercity: 0 portals, " .. gold .. "0g", 1, true), driverText)
    T.ok(driverText:find("Thunder Bluff: 0 portals, " .. gold .. "0g", 1, true), driverText)
    T.ok(not driverText:find("Stormwind", 1, true),
        "a stray Alliance per-city record never renders on a Horde client")
    T.ok(not driverText:find("Ironforge", 1, true), "no Alliance city rows on a Horde client")
    T.ok(not driverText:find("Darnassus", 1, true), "no Alliance city rows on a Horde client")

    local riderText = statsText("rider")
    T.ok(riderText:find("Orgrimmar: 0 requests, 0 accepted, " .. gold .. "0g", 1, true), riderText)
    T.ok(not riderText:find("Darnassus", 1, true),
        "a stray Alliance rider record never renders on a Horde client")

    -- The bundled portal art fronts the rides row for both factions,
    -- matching the rider column's rides row.
    T.eq(ui.statsIcons.driver[1].texture, client.env.MuberX.Constants.HeaderIcon,
        "the bundled portal art fronts the rides row")
    T.clean(world)
end)

T.test(" v3: the city rows align with the icons and the subheader shares the margin", function()
    -- Beta.7 playtest: the city rows carried a hand-computed two-space
    -- indent that pushed their text off the icon column, the icon hung
    -- above the text baseline, and the "Per city:" subheader started at
    -- the text column instead of the icon column. The city text now starts
    -- on the column like every other row, each icon centers vertically on
    -- its label line through its anchor, and the subheader left-aligns
    -- with the icon column.
    local world = T.newWorld()
    local client = world:addClient("M", { spells = H.ALLIANCE_MAGE_SPELLS, db = {
        stats = {
            driver = { perCity = { SW = { portals = 2, gold = 2 } } },
            rider = { perCity = { SW = { requests = 4, accepted = 2, gold = 3 } } },
        },
    } })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("statistics")

    -- The city rows carry no indent: the text starts on the city name.
    -- With no rides or requests the derived rows still show (as
    -- "No rides yet" / "No requests yet"), so the city rows sit
    -- at the same index in both columns.
    T.eq(ui.statsLines.driver[9].text:sub(1, 9), "Stormwind",
        "the driver city row starts on the city name: " .. tostring(ui.statsLines.driver[9].text))
    T.eq(ui.statsLines.rider[9].text:sub(1, 9), "Stormwind",
        "the rider city row starts on the city name: " .. tostring(ui.statsLines.rider[9].text))

    -- The stat rows stay on the text column past the icon margin.
    T.eq(ui.statsLines.driver[1].points[1][4], 34, "the stat rows keep the text column")
    T.eq(ui.statsLines.rider[1].points[1][4], 662, "the rider stat rows keep the text column")

    -- The icon-less subheader left-aligns with the icon column instead.
    T.eq(ui.statsLines.driver[8].points[1][4], 12, "the driver subheader shares the icon margin")
    T.eq(ui.statsLines.rider[8].points[1][4], 640, "the rider subheader shares the icon margin")

    -- The icon centers vertically on the label line through its anchor:
    -- CENTER-to-LEFT of the label, its center 10px left of the label's
    -- left edge (the 16px icon then clears the Modern card border).
    local icon = ui.statsIcons.driver[2]
    T.eq(icon.points[1][1], "CENTER", "the icon centers on the label line")
    T.eq(icon.points[1][2], ui.statsLines.driver[2], "the icon anchors to its label")
    T.eq(icon.points[1][3], "LEFT", "the icon sits left of the label text")
    T.eq(icon.points[1][4], -10, "the icon center clears the label by its half-width")
    T.eq(icon.points[1][5], 0, "the icon shares the label's vertical centre")
    T.clean(world)
end)

T.test("F9: Stats shows average gold per ride on both sides and the request acceptance rate", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local db = client.env.MuberXDB
    db.stats.driver.portals = 4
    db.stats.driver.gold = 10
    db.stats.rider.requests = 4
    db.stats.rider.accepted = 3
    db.stats.rider.gold = 7
    local ui = H.openWindow(client)
    ui:SelectTab("statistics")
    local texts = {}
    for _, line in ipairs(ui.statsLines.driver) do texts[#texts + 1] = line.text end
    for _, line in ipairs(ui.statsLines.rider) do texts[#texts + 1] = line.text end
    local joined = table.concat(texts, "\n")
    T.ok(joined:find("Average gold earned per ride:", 1, true), "driver column shows the average gold earned per ride")
    T.ok(joined:find("Average gold spent per ride:", 1, true), "rider column shows the average gold spent per ride")
    T.ok(joined:find("2.50g", 1, true), "the driver average is gold over rides given")
    T.ok(joined:find("2.33g", 1, true), "the rider average is gold over rides taken")
    T.ok(joined:find("Request acceptance rate: 75%", 1, true), "rider column shows the request acceptance rate")
    T.clean(world)
end)

T.test("derived rows stay on their matched rows with no rides or requests", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("statistics")

    T.eq(ui.statsLines.driver[3].text, "Average gold earned per ride: No rides yet",
        "the driver average row stays put with no rides")
    T.eq(ui.statsLines.rider[3].text, "Average gold spent per ride: No rides yet",
        "the rider average row stays put with no rides")
    T.eq(ui.statsLines.driver[7].text, "Request acceptance rate: No requests yet",
        "the driver acceptance row stays put with no requests")
    T.eq(ui.statsLines.rider[7].text, "Request acceptance rate: No requests yet",
        "the rider acceptance row stays put with no requests")
    T.eq(ui.statsLines.driver[8].text, "Per city:", "the driver Per city row keeps its index")
    T.eq(ui.statsLines.rider[8].text, "Per city:", "the rider Per city row keeps its index")
    T.clean(world)
end)

T.test("Stats shows ride history but no On MuberX directory entries", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local NS = client.env.MuberX
    local db = client.env.MuberXDB
    NS.State.presence = { seedmage1 = { name = "Seed Mage 1", zone = "Thunder Bluff", level = 60, seen = NS.Util.Now() } }
    db.outgoing = { { driver = "Seed Mage 2", portalCode = "UC", price = 3, status = "Accepted", created = NS.Util.Now() } }
    local ui = H.openWindow(client)
    ui:SelectTab("statistics")
    T.eq(ui.statsExtraHeader.text, "Ride History (latest 10)", "the extra section heads as ride history with its cap")
    local joined = ""
    for _, label in ipairs(ui.statsExtraLines) do
        if label.shown then joined = joined .. "\n" .. label.text end
    end
    T.ok(joined:find("Ride: Seed Mage 2", 1, true), "ride history still renders")
    T.ok(not joined:find("On MuberX", 1, true), "no On MuberX directory entries render")
    T.clean(world)
end)

T.test("a non-driver sees no driver column and a full-width rider column", function()
    local world = T.newWorld()
    local client = world:addClient("G", { class = "Warrior", faction = "Alliance", db = {
        stats = {
            driver = { portals = 9, gold = 9, reviewsReceived = 9, reviewPoints = 45, muberxXEats = 9 },
            rider = {
                requests = 5, accepted = 3, gold = 4, muberxXEatsRequested = 2,
                perCity = { SW = { requests = 4, accepted = 2, gold = 3 } },
            },
        },
    } })
    T.settle(world)
    local ok, today = pcall(os.date, "%Y-%m-%d")
    if ok then
        client.env.MuberXDB.statsByDay = { [today] = {
            ["driver.portals"] = 3, ["driver.gold"] = 7, ["rider.requests"] = 2 } }
    end
    local ui = H.openWindow(client)
    ui:SelectTab("statistics")

    T.eq(ui.statsHeaders.driver, nil, "no driver header for a non-driver")
    T.eq(ui.statsHeaderDividers.driver, nil, "no driver divider for a non-driver")
    T.eq(ui.statsLines.driver, nil, "no driver row pool for a non-driver")
    T.eq(ui.statsIcons.driver, nil, "no driver icon pool for a non-driver")

    T.eq(ui.statsHeaders.rider.text, "As a Rider", "the rider header remains")
    T.eq(ui.statsHeaders.rider.points[1][4], 34, "the rider header takes the driver slot")
    T.eq(ui.statsHeaders.rider.points[1][5], -12, "the rider header keeps the header row")
    T.eq(ui.statsHeaderDividers.rider.width, 1228, "the rider divider spans the full width")
    T.eq(ui.statsHeaderDividers.rider.points[1][4], 12, "the rider divider starts at the left margin")
    T.eq(ui.statsHeaderDividers.rider.points[1][5], -28, "the rider divider keeps its row")
    T.eq(ui.statsLines.rider[1].width, 1206, "the rider rows span to the right margin")
    T.eq(ui.statsLines.rider[1].points[1][4], 34, "the rider rows take the driver slot")
    T.eq(ui.statsLines.rider[8].points[1][4], 12, "the rider Per city subheader shares the icon margin")

    local riderText = ""
    for _, label in ipairs(ui.statsLines.rider) do
        if label.text and label.text ~= "" then riderText = riderText .. "\n" .. label.text end
    end
    T.ok(riderText:find("Requests sent: 5", 1, true), "rider rows still render: " .. riderText)
    T.ok(riderText:find("Request acceptance rate: 60%", 1, true), "the rider rate renders: " .. riderText)
    T.ok(riderText:find("Stormwind: 4 requests, 2 accepted,", 1, true), "rider city rows render: " .. riderText)

    T.eq(ui.statsExtraLines[1].text, "Today: 2 requests sent",
        "the Today line drops the driver half for a rider")
    T.ok(ui.statsExtraLines[1].shown, "the Today line still shows")
    T.clean(world)
end)

T.test("a Modern non-driver widens the rider column to the full card", function()
    local world = T.newWorld()
    local client = world:addClient("G", { class = "Warrior", db = {
        settings = { appearance = "Modern" },
        stats = { rider = { requests = 1, accepted = 1, gold = 1 } },
    } })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("statistics")

    T.eq(ui.statsHeaders.driver, nil, "no driver header for a Modern non-driver")
    T.eq(ui.statsHeaders.rider.points[1][4], 38, "the Modern rider header takes the driver slot")
    T.eq(ui.statsHeaderDividers.rider.width, 1208, "the Modern rider divider spans the full card")
    T.eq(ui.statsHeaderDividers.rider.points[1][4], 20, "the Modern rider divider insets 8px from the card edge")
    T.eq(ui.statsLines.rider[1].width, 1202, "the Modern rider rows span to the right margin")
    T.eq(ui.statsLines.rider[1].points[1][4], 38, "the Modern rider rows take the driver slot")
    T.eq(ui.statsLines.rider[8].points[1][4], 20, "the Modern rider subheader starts on the divider line")
    T.clean(world)
end)

T.test("a driver who has never driven still sees the zeroed driver column", function()
    local world = T.newWorld()
    local client = world:addClient("M", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ok, today = pcall(os.date, "%Y-%m-%d")
    if ok then
        client.env.MuberXDB.statsByDay = { [today] = {
            ["driver.portals"] = 0, ["driver.gold"] = 0, ["rider.requests"] = 0 } }
    end
    local ui = H.openWindow(client)
    ui:SelectTab("statistics")

    T.eq(ui.statsHeaders.driver.text, "As a Driver", "the driver header shows for a driver")
    local driverText = ""
    for _, label in ipairs(ui.statsLines.driver) do
        if label.text and label.text ~= "" then driverText = driverText .. "\n" .. label.text end
    end
    T.ok(driverText:find("Rides given: 0", 1, true), "zeroed driver rows render: " .. driverText)
    T.ok(driverText:find("Gold earned:", 1, true), "the gold row renders: " .. driverText)
    T.ok(driverText:find("Reviews received: 0", 1, true), "the reviews row renders: " .. driverText)
    T.eq(ui.statsExtraLines[1].text, "Today: 0 portals, 0g, 0 requests sent",
        "the Today line keeps both halves for a driver")
    T.clean(world)
end)
