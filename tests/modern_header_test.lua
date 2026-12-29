-- Beta.10 fix round: Modern button font objects, the header title and
-- icon placement, the Classic borderless bubble, and Modern Settings
-- cards with real fills.

local T, H = ...


T.test("Modern buttons carry a normal font object so their labels render", function()
    local world = T.newWorld()
    local _, ui = H.openAppearance(world, "Modern", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.eq(ui.scanButton.normalFontObject, "GameFontNormal", "Scan carries GameFontNormal")
    T.eq(ui.requestButton.normalFontObject, "GameFontNormal", "Request Portal carries GameFontNormal")
    T.eq(ui.connectButton.normalFontObject, "GameFontNormal", "Connect carries GameFontNormal")
    T.clean(world)
end)

T.test("the title and swirl share one placement inside the window in both appearances", function()
    for _, appearance in ipairs({ "Classic", "Modern" }) do
        local world = T.newWorld()
        local _, ui = H.openAppearance(world, appearance)
        T.eq(ui.titleText.points[1][1], "TOPLEFT", appearance .. " title anchors TOPLEFT")
        T.eq(ui.titleText.points[1][4], 46, appearance .. " title leaves room for the swirl")
        T.eq(ui.titleText.points[1][5], appearance == "Modern" and -19 or -5,
            appearance .. " title sits centered (Modern) or in the header band (Classic)")
        T.eq(ui.headerIcon.points[1][1], "RIGHT", appearance .. " swirl anchors to the title")
        T.eq(ui.headerIcon.points[1][2], ui.titleText, appearance .. " swirl anchors to the title text")
        T.eq(ui.headerIcon.points[1][4], -6, appearance .. " swirl keeps its 6px gap to the title")
        T.eq(ui.headerIcon.points[1][5], 0, appearance .. " swirl shares the title centre")
        local iconSize = appearance == "Modern" and 24 or 18
        T.eq(ui.headerIcon.width, iconSize, appearance .. " header icon renders at " .. iconSize .. "px")
        T.eq(ui.headerIcon.height, iconSize, appearance .. " header icon renders at " .. iconSize .. "px")
        T.clean(world)
    end
end)

T.test("Classic bubble is borderless and fits the 24px header band", function()
    local world = T.newWorld()
    local _, ui = H.openAppearance(world, "Classic", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.eq(ui.statusPill.height, 22, "Classic bubble is 22 tall")
    T.eq(ui.statusPill.points[1][5], -1, "Classic bubble sits in the header band")
    T.eq(ui.statusPillFill, nil, "Classic bubble has no fill")
    T.eq(ui.statusPillStrips, nil, "Classic bubble has no border strips")
    T.eq(ui.statusDot.width, 12, "Classic bubble still carries the dot")
    T.clean(world)
end)

T.test("Modern My Portals card covers the header divider and stops above the window bottom", function()
    local world = T.newWorld()
    local _, ui = H.openAppearance(world, "Modern", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.eq(ui.offerCard.fill.points[1][5], -412, "the card starts above the header top")
    T.eq(ui.offerCard.fill.height, 179, "the card stops 4px above the content bottom")
    T.eq(ui.offerCard.fill.points[1][5] - ui.offerCard.fill.height, -591, "the card bottom leaves a gap below the note row")
    T.clean(world)
end)
