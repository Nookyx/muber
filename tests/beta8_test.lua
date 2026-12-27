-- Beta.8 fix round: Classic/Default renames, the single top-right
-- status bubble in both appearances, gold Modern headers, and the
-- Modern single-row Find / Favorites filter rows.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 }

local function openWindow(world, name, opts)
    local client = world:addClient(name or "Solo", opts or {})
    T.settle(world)
    client.env.SlashCmdList.MUBER("")
    return client, client.env.Muber.UI
end

local function openAppearance(world, appearance, opts)
    opts = opts or {}
    opts.db = opts.db or {}
    opts.db.settings = opts.db.settings or {}
    opts.db.settings.appearance = appearance
    return openWindow(world, "Solo", opts)
end

T.test("beta.8: appearance names are Classic and Modern, Classic is default", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local appearance = client.env.Muber.Appearance
    T.eq(appearance.Names()[1], "Classic", "Classic is first")
    T.eq(appearance.Names()[2], "Modern", "Modern is second")
    T.eq(appearance.Get("Classic"), "Classic", "known appearance passes through")
    T.eq(appearance.Get("No Such"), "Classic", "unknown appearance reads as Classic")
    T.eq(appearance.Get("Default"), "Classic", "the old Default name reads as Classic")
    T.eq(appearance.CurrentName(), "Classic", "fresh save defaults to Classic")
    T.eq(appearance.IsModern("Classic"), false, "IsModern rejects Classic")
    T.eq(client.env.MuberDB.settings.appearance, "Classic", "fresh database defaults appearance to Classic")
    T.eq(client.env.MuberDB.settings.theme, "Default", "fresh database defaults theme to Default")
    T.clean(world)
end)

T.test("beta.8: saved appearance Default migrates to Classic", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { settings = { appearance = "Default" } } })
    T.settle(world)
    T.eq(client.env.MuberDB.settings.appearance, "Classic", "saved Default migrates to Classic")
    T.clean(world)
end)

T.test("beta.8: theme names are Default, Midnight, Warm Tavern, Dark", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local theme = client.env.Muber.Theme
    T.eq(#theme.Names(), 4, "four themes")
    T.eq(theme.Names()[1], "Default", "Default is the first theme")
    T.eq(theme.Names()[4], "Dark", "Dark is the last theme")
    T.eq(theme.Get("High Contrast").Surface[1], 0.039, "High Contrast aliases to the Dark tokens")
    T.eq(theme.Get("Classic").WindowTint[1], 1, "Classic aliases to the Default tokens")
    T.eq(theme.Get("Dark").Surface[1], 0.039, "Dark carries the High Contrast surface")
    T.clean(world)
end)

T.test("beta.8: saved theme names migrate on load", function()
    local world = T.newWorld()
    local cases = {
        { saved = "Classic", want = "Default" },
        { saved = "Light", want = "Default" },
        { saved = "High Contrast", want = "Dark" },
        { saved = "Dark", want = "Dark" },
    }
    for _, case in ipairs(cases) do
        local client = world:addClient("C" .. case.saved, { db = { settings = { theme = case.saved } } })
        T.settle(world)
        T.eq(client.env.MuberDB.settings.theme, case.want,
            "saved theme " .. case.saved .. " migrates to " .. case.want)
    end
    T.clean(world)
end)

T.test("beta.8: both appearances carry the header status bubble and connect toggle", function()
    for _, appearance in ipairs({ "Classic", "Modern" }) do
        local world = T.newWorld()
        local _, ui = openAppearance(world, appearance, { spells = ALLIANCE_MAGE_SPELLS })
        T.ok(ui.statusPill, appearance .. " shell carries the status bubble")
        T.ok(ui.statusPillText, appearance .. " bubble carries text")
        T.ok(ui.statusDot, appearance .. " bubble carries the presence dot")
        T.ok(ui.connectButton, appearance .. " shell carries the connect toggle")
        T.eq(ui.connectButton.points[1][1], "RIGHT", "the toggle anchors by its right edge")
        T.eq(ui.connectButton.points[1][2], ui.statusPill, "connect toggle anchors to the bubble")
        T.eq(ui.statusText, nil, appearance .. " Find status row is gone")
        T.eq(ui.muberNetLabel, nil, appearance .. " Find status label is gone")
        T.clean(world)
    end
end)

T.test("beta.8: Modern header draws the dungeon swirl icon", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Modern")
    T.ok(ui.headerIcon, "Modern header carries the dungeon swirl icon")
    T.eq(ui.headerIcon.points[1][1], "RIGHT", "header icon anchors to the title")
    T.eq(ui.headerIcon.points[1][2], ui.titleText, "header icon anchors to the title text")
    T.clean(world)
end)

T.test("beta.8: Modern Find uses one 24px filter row with a search label", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    T.eq(ui.findSearchEdit.width, 200, "Modern search field matches Classic width")
    T.eq(ui.findSearchEdit.height, 24, "Modern search field matches Classic height")
    T.ok(ui.searchLabel, "Modern search has a label")
    T.eq(ui.searchLabel.text:lower(), "search", "the search label reads Search")
    T.eq(ui.findHeaders[1].points[1][5], -66, "Modern headers sit on the Classic row")
    T.eq(ui.findHeaderDivider.points[1][5], -82, "Modern divider sits 16px below the header top")
    T.eq(ui.mageScroll.points[1][5], -89, "Modern list starts 6px below the divider")
    T.eq(ui.manualNote.points[1][5], -600, "Modern manual note stays inside the content")
    T.clean(world)
end)

T.test("beta.8: Modern headers use gold text", function()
    local world = T.newWorld()
    local client, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    local gold = client.env.Muber.Theme.Gold()
    T.eq(ui.findHeaders[1].textColor[1], gold[1], "Find header uses gold")
    T.eq(ui.findHeaders[1].textColor[2], gold[2], "Find header gold green channel")
    T.eq(ui.settingsSectionHeaders.Network.textColor[1], gold[1], "settings section header uses gold")
    T.clean(world)
end)

T.test("beta.8: Modern Favorites filter row is 24px and the Rating/Status header does not wrap", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    T.eq(ui.favSearchEdit.width, 200, "Modern favorites search matches Classic width")
    T.eq(ui.favSearchEdit.height, 24, "Modern favorites search matches Classic height")
    T.eq(ui.favHeaders[1].points[1][5], -48, "Modern favorites headers sit on the Classic row")
    T.eq(ui.favHeaderDivider.points[1][5], -64, "Modern favorites divider sits 16px below the header top")
    T.eq(ui.favScroll.points[1][5], -71, "Modern favorites list starts 6px below the divider")
    T.eq(ui.favHeaders[2].width, 120, "Rating/Status header has room for its text")
    T.eq(ui.favHeaders[2].wordWrap, false, "Rating/Status header never wraps")
    T.clean(world)
end)

T.test("beta.8: Modern My Portals offer form is one card covering the Driver note", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    T.ok(ui.offerCard, "Modern My Portals carries a single offer card")
    T.eq(ui.offerCard.fill.width, 1224, "the offer card spans both columns")
    T.eq(ui.offerCard.fill.points[1][4], 12, "the offer card starts at the left margin")
    T.eq(ui.offerCard.fill.points[1][5], -446, "the offer card starts above the header divider")
    T.eq(ui.offerCard.fill.height, 170, "the offer card reaches past the Driver note row")
    T.clean(world)
end)

T.test("beta.8: Modern Statistics rows use the Classic pitch and cards align", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    T.eq(ui.statsHeaderDividers.provider.width, 588, "provider divider fits inside its card")
    T.eq(ui.statsHeaderDividers.provider.points[1][4], 20, "provider divider is inset 8px from the card edge")
    T.eq(ui.statsHeaderDividers.rider.width, 588, "rider divider fits inside its card")
    T.eq(ui.statsExtraHeader.points[1][5], -356, "ride-history header sits below the stat cards")
    T.eq(ui.statsExtraLines[1].points[1][5], -380, "first ride-history line uses the Classic pitch")
    T.eq(ui.statsExtraLines[2].points[1][5], -402, "ride-history lines step 22px")
    T.clean(world)
end)
