-- Beta.8 fix round: Classic/Default renames, the single top-right
-- status bubble in both appearances, gold Modern headers, and the
-- Modern single-row Find / Favorites filter rows.

local T, H = ...


T.test("appearance names are Classic and Modern, Classic is default", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local appearance = client.env.MuberX.Appearance
    T.eq(appearance.Names()[1], "Classic", "Classic is first")
    T.eq(appearance.Names()[2], "Modern", "Modern is second")
    T.eq(appearance.Get("Classic"), "Classic", "known appearance passes through")
    T.eq(appearance.Get("No Such"), "Classic", "unknown appearance reads as Classic")
    T.eq(appearance.Get("Default"), "Classic", "the old Default name reads as Classic")
    T.eq(appearance.Current(), "Classic", "fresh save defaults to Classic")
    T.eq(appearance.IsModern("Classic"), false, "IsModern rejects Classic")
    T.eq(client.env.MuberXDB.settings.appearance, "Classic", "fresh database defaults appearance to Classic")
    T.eq(client.env.MuberXDB.settings.theme, "Default", "fresh database defaults theme to Default")
    T.clean(world)
end)

T.test("saved unknown appearance falls back to Classic", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { settings = { appearance = "Default" } } })
    T.settle(world)
    T.eq(client.env.MuberXDB.settings.appearance, "Classic", "unknown appearance Default falls back to Classic")
    T.clean(world)
end)

T.test("theme names are Dark, Default, Midnight, Warm Tavern", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local theme = client.env.MuberX.Theme
    T.eq(#theme.Names(), 4, "four themes")
    T.eq(theme.Names()[1], "Dark", "Dark is the first theme alphabetically")
    T.eq(theme.Names()[4], "Warm Tavern", "Warm Tavern is the last theme")
    T.eq(theme.Get("High Contrast").Surface[1], 0.137, "unknown theme falls back to the Default tokens")
    T.eq(theme.Get("Classic").WindowTint[1], 1, "unknown theme falls back to the Default tokens")
    T.eq(theme.Get("Dark").Surface[1], 0.039, "Dark carries its own surface")
    T.clean(world)
end)

T.test("saved theme names fall back when unknown", function()
    local world = T.newWorld()
    local cases = {
        { saved = "Classic", want = "Default" },
        { saved = "Light", want = "Default" },
        { saved = "High Contrast", want = "Default" },
        { saved = "Dark", want = "Dark" },
    }
    for _, case in ipairs(cases) do
        local client = world:addClient("C" .. case.saved, { db = { settings = { theme = case.saved } } })
        T.settle(world)
        T.eq(client.env.MuberXDB.settings.theme, case.want,
            "saved theme " .. case.saved .. " falls back to " .. case.want)
    end
    T.clean(world)
end)

T.test("both appearances carry the header status bubble and connect toggle", function()
    for _, appearance in ipairs({ "Classic", "Modern" }) do
        local world = T.newWorld()
        local _, ui = H.openAppearance(world, appearance, { spells = H.ALLIANCE_MAGE_SPELLS })
        T.ok(ui.statusPill, appearance .. " shell carries the status bubble")
        T.ok(ui.statusPillText, appearance .. " bubble carries text")
        T.ok(ui.statusDot, appearance .. " bubble carries the presence dot")
        T.ok(ui.connectButton, appearance .. " Settings carries the connect toggle")
        T.eq(ui.connectButton.points[1][5], ui.settingsSectionHeaders.Network.points[1][5] - 20,
        "the toggle leads the Network section, 20px below its header")
        T.eq(ui.statusText, nil, appearance .. " Find status row is gone")
        T.eq(ui.muberxNetLabel, nil, appearance .. " Find status label is gone")
        T.clean(world)
    end
end)

T.test("Modern header draws the portal portrait frame", function()
    local world = T.newWorld()
    local client, ui = H.openAppearance(world, "Modern")
    T.ok(ui.frame.portraitIcon, "Modern header carries the portal portrait icon")
    T.eq(ui.frame.portraitIcon.texture, client.env.MuberX.Constants.HeaderIcon, "the portrait icon is the bundled portal art")
    T.eq(ui.frame.portraitIcon.points[1][1], "TOPLEFT", "the portrait icon anchors top-left like the template portrait")
    T.clean(world)
end)

T.test("Modern Find uses one 24px filter row without a search label", function()
    local world = T.newWorld()
    local _, ui = H.openAppearance(world, "Modern", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.eq(ui.findSearchEdit.width, 200, "Modern search field matches Classic width")
    T.eq(ui.findSearchEdit.height, 24, "Modern search field matches Classic height")
    T.eq(ui.searchLabel, nil, "Modern search carries no label")
    T.eq(ui.findHeaders[1].points[1][5], -72, "Modern headers sit on the Classic row")
    T.eq(ui.findHeaderDivider.points[1][5], -88, "Modern divider sits 16px below the header top")
    T.eq(ui.driverScroll.points[1][5], -95, "Modern list starts 6px below the divider")
    T.eq(ui.manualNote.points[1][5], -606, "Modern manual note stays inside the content")
    T.clean(world)
end)

T.test("Modern headers use gold text", function()
    local world = T.newWorld()
    local client, ui = H.openAppearance(world, "Modern", { spells = H.ALLIANCE_MAGE_SPELLS })
    local gold = client.env.MuberX.Theme.Gold()
    T.eq(ui.findHeaders[1].textColor[1], gold[1], "Find header uses gold")
    T.eq(ui.findHeaders[1].textColor[2], gold[2], "Find header gold green channel")
    T.eq(ui.settingsSectionHeaders.Network.textColor[1], gold[1], "settings section header uses gold")
    T.clean(world)
end)

T.test("Modern Favorites filter row is 24px and the Rating/Status header does not wrap", function()
    local world = T.newWorld()
    local _, ui = H.openAppearance(world, "Modern", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.eq(ui.favSearchEdit.width, 200, "Modern favorites search matches Classic width")
    T.eq(ui.favSearchEdit.height, 24, "Modern favorites search matches Classic height")
    T.eq(ui.favHeaders[1].points[1][5], -48, "Modern favorites headers sit on the Classic row")
    T.eq(ui.favHeaderDivider.points[1][5], -64, "Modern favorites divider sits 16px below the header top")
    T.eq(ui.favScroll.points[1][5], -71, "Modern favorites list starts 6px below the divider")
    T.eq(ui.favHeaders[2].width, 120, "Rating/Status header has room for its text")
    T.eq(ui.favHeaders[2].wordWrap, false, "Rating/Status header never wraps")
    T.clean(world)
end)

T.test("Modern Offer Rides offer form is one card covering the Driver note", function()
    local world = T.newWorld()
    local _, ui = H.openAppearance(world, "Modern", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.ok(ui.offerCard, "Modern Offer Rides carries a single offer card")
    T.eq(ui.offerCard.fill.width, 1236, "the offer card spans both columns")
    T.eq(ui.offerCard.fill.points[1][4], 8, "the offer card insets 8px from the left margin")
    T.eq(ui.offerCard.fill.points[1][5], -412, "the offer card starts above the header top")
    T.eq(ui.offerCard.fill.height, 179, "the offer card reaches past the Driver note row")
    T.clean(world)
end)

T.test("Modern Statistics rows use the Classic pitch and cards align", function()
    local world = T.newWorld()
    local _, ui = H.openAppearance(world, "Modern", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.eq(ui.statsHeaderDividers.driver.width, 588, "driver divider fits inside its card")
    T.eq(ui.statsHeaderDividers.driver.points[1][4], 20, "driver divider is inset 8px from the card edge")
    T.eq(ui.statsHeaderDividers.rider.width, 588, "rider divider fits inside its card")
    T.eq(ui.statsExtraHeader.points[1][5], -356, "ride-history header sits below the stat cards")
    T.eq(ui.statsExtraLines[1].points[1][5], -380, "first ride-history line uses the Classic pitch")
    T.eq(ui.statsExtraLines[2].points[1][5], -402, "ride-history lines step 22px")
    T.clean(world)
end)
