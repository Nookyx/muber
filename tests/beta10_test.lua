-- Beta.10 fix round: Modern button font objects, the header title and
-- icon placement, the Classic borderless bubble, and Modern Settings
-- cards with real fills.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 }

local function openAppearance(world, appearance, opts)
    opts = opts or {}
    opts.db = opts.db or {}
    opts.db.settings = opts.db.settings or {}
    opts.db.settings.appearance = appearance
    local client = world:addClient("Solo", opts)
    T.settle(world)
    client.env.SlashCmdList.MUBER("")
    return client, client.env.Muber.UI
end

T.test("beta.10: Modern buttons carry a normal font object so their labels render", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    T.eq(ui.scanButton.normalFontObject, "GameFontNormal", "Scan carries GameFontNormal")
    T.eq(ui.requestButton.normalFontObject, "GameFontNormal", "Request Portal carries GameFontNormal")
    T.eq(ui.connectButton.normalFontObject, "GameFontNormal", "Connect carries GameFontNormal")
    T.clean(world)
end)

T.test("beta.10: the title and swirl share one placement inside the window in both appearances", function()
    for _, appearance in ipairs({ "Classic", "Modern" }) do
        local world = T.newWorld()
        local _, ui = openAppearance(world, appearance)
        T.eq(ui.titleText.points[1][1], "TOPLEFT", appearance .. " title anchors TOPLEFT")
        T.eq(ui.titleText.points[1][4], 46, appearance .. " title leaves room for the swirl")
        T.eq(ui.titleText.points[1][5], appearance == "Modern" and -19 or -5,
            appearance .. " title sits centered (Modern) or in the header band (Classic)")
        T.eq(ui.headerIcon.points[1][1], "RIGHT", appearance .. " swirl anchors to the title")
        T.eq(ui.headerIcon.points[1][2], ui.titleText, appearance .. " swirl anchors to the title text")
        T.eq(ui.headerIcon.points[1][4], -6, appearance .. " swirl keeps its 6px gap to the title")
        T.eq(ui.headerIcon.points[1][5], 0, appearance .. " swirl shares the title centre")
        T.clean(world)
    end
end)

T.test("beta.10: Classic bubble is borderless and fits the 24px header band", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Classic", { spells = ALLIANCE_MAGE_SPELLS })
    T.eq(ui.statusPill.height, 22, "Classic bubble is 22 tall")
    T.eq(ui.statusPill.points[1][5], -1, "Classic bubble sits in the header band")
    T.eq(ui.statusPillFill, nil, "Classic bubble has no fill")
    T.eq(ui.statusPillStrips, nil, "Classic bubble has no border strips")
    T.eq(ui.statusDot.width, 12, "Classic bubble still carries the dot")
    T.clean(world)
end)

T.test("beta.10: Modern My Portals card covers the header divider and stops above the window bottom", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    T.eq(ui.offerCard.fill.points[1][5], -454, "the card starts above the header divider")
    T.eq(ui.offerCard.fill.height, 162, "the card stops 4px above the content bottom")
    T.eq(ui.offerCard.fill.points[1][5] - ui.offerCard.fill.height, -616, "the card bottom leaves a gap below the note row")
    T.clean(world)
end)

-- (Superseded by beta.11: Modern Settings is now one card, not
-- per-section cards; see tests/beta11_test.lua.)
