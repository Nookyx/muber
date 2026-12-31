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

T.test("the title centers on the portrait frame in both appearances", function()
    for _, appearance in ipairs({ "Classic", "Modern" }) do
        local world = T.newWorld()
        local _, ui = H.openAppearance(world, appearance)
        T.eq(ui.titleText.points[1][1], "TOPLEFT", appearance .. " title anchors TOPLEFT")
        T.eq(ui.titleText.points[1][4], 72, appearance .. " title leaves room for the portrait frame")
        T.eq(ui.titleText.points[1][5], appearance == "Modern" and -6 or -5,
            appearance == "Modern" and "Modern title centers on the portrait frame midpoint"
                or "Classic title stays in the top row texture")
        T.eq(ui.titleText.fontObject, "GameFontNormal", appearance .. " title uses the profession title font")
        T.eq(ui.headerIcon, nil, appearance .. " carries no separate header icon")
        T.ok(ui.frame.portraitIcon, appearance .. " carries the portal art in the portrait frame")
        T.eq(ui.frame.portraitIcon.width, 54, appearance .. " portrait icon fills most of the disc")
        T.eq(ui.frame.portraitIcon.points[1][1], "TOPLEFT", appearance .. " portrait icon anchors top-left like the template portrait")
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

T.test("Modern mage pill widens and the rune icon centres on it", function()
    local world = T.newWorld()
    local _, ui = H.openAppearance(world, "Modern", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.eq(ui.statusPill.width, 216, "Modern mage pill is 216 wide")
    T.eq(ui.statusPill.points[1][4], 1000, "Modern mage pill anchors at x 1000")
    T.eq(ui.runeIcon.width, 16, "Modern rune icon stays 16px")
    T.eq(ui.runeIcon.points[1][5], -6, "Modern rune icon centres on the 28px pill")
    T.eq(ui.runeCountLabel.points[1][2], ui.statusPill, "the rune count pins to the bubble")
    T.clean(world)
end)

T.test("Modern title and status bubble stay direct children of the main frame", function()
    local world = T.newWorld()
    local _, ui = H.openAppearance(world, "Modern", { spells = H.ALLIANCE_MAGE_SPELLS })
    -- Modern has no NineSlice to draw over the header, so there is
    -- no header carrier: both stay parented to the main frame.
    T.eq(ui.frame.classicNineSlice, nil, "Modern builds no NineSlice")
    T.eq(ui.titleText.parent, ui.frame, "Modern title stays a direct child of the main frame")
    T.eq(ui.statusPill.parent, ui.frame, "Modern status bubble stays a direct child of the main frame")
    T.clean(world)
end)

T.test("Modern Offer Rides card covers the header divider and stops above the window bottom", function()
    local world = T.newWorld()
    local _, ui = H.openAppearance(world, "Modern", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.eq(ui.offerCard.fill.points[1][5], -412, "the card starts above the header top")
    T.eq(ui.offerCard.fill.height, 179, "the card stops 4px above the content bottom")
    T.eq(ui.offerCard.fill.points[1][5] - ui.offerCard.fill.height, -591, "the card bottom leaves a gap below the note row")
    T.clean(world)
end)
