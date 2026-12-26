-- Modern alignment and text fixes (MUB-134, beta.4 playtest feedback):
-- secondary flat buttons carry theme text, tab/pill text is themed,
-- and request-card / ride-history internals sit inside their cards.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 }

local function openModern(world, name, opts)
    opts = opts or {}
    opts.db = opts.db or {}
    opts.db.settings = opts.db.settings or {}
    opts.db.settings.appearance = "Modern"
    local client = world:addClient(name or "Solo", opts)
    T.settle(world)
    client.env.SlashCmdList.MUBER("")
    return client, client.env.Muber.UI
end

T.test("Modern secondary buttons color their text with TextPrimary", function()
    local world = T.newWorld()
    local client, ui = openModern(world, "Solo", { spells = ALLIANCE_MAGE_SPELLS })
    local primary = client.env.Muber.Theme.TextPrimary()
    T.eq(ui.scanButton:GetFontString().textColor[1], primary[1], "Scan text uses TextPrimary")
    T.eq(ui.scanButton:GetFontString().textColor[2], primary[2], "Scan text green channel uses TextPrimary")
    T.eq(ui.requestButton:GetFontString().textColor[1], 0, "primary Request Portal text uses AccentText")
    T.clean(world)
end)

T.test("Modern tab and pill text use TextPrimary", function()
    local world = T.newWorld()
    local client, ui = openModern(world, "Solo", { spells = ALLIANCE_MAGE_SPELLS })
    local primary = client.env.Muber.Theme.TextPrimary()
    T.eq(ui.tabs.find.button.labelText.textColor[1], primary[1], "tab label uses TextPrimary")
    T.eq(ui.statusPillText.textColor[1], primary[1], "status pill text uses TextPrimary")
    T.clean(world)
end)

T.test("Modern Find driver line and Request button sit inside the request card", function()
    local world = T.newWorld()
    local _, ui = openModern(world, "Solo", { spells = ALLIANCE_MAGE_SPELLS })
    -- Request card top is tab -392; its first inner row is 12px below.
    T.eq(ui.selectedInfo.points[1][5], -404, "selectedInfo inside the request card")
    T.eq(ui.requestButton.points[1][5], -404, "Request Portal inside the request card")
    T.clean(world)
end)

T.test("Modern Statistics ride-history header and divider sit inside their card", function()
    local world = T.newWorld()
    local _, ui = openModern(world, "Solo", { spells = ALLIANCE_MAGE_SPELLS })
    -- Card top is tab -380; header 12px below it, first line 12px below
    -- the divider (16px below the header).
    T.eq(ui.statsExtraHeader.points[1][5], -368, "ride-history header inside the card")
    T.eq(ui.statsExtraLines[1].points[1][5], -392, "first ride-history line inside the card")
    T.clean(world)
end)

T.test("Modern Portals free check aligns with the default-price row", function()
    local world = T.newWorld()
    local _, ui = openModern(world, "Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.eq(ui.freeCheck.points[1][5], -560, "free check on the -560 default-price row")
    T.eq(ui.defaultPriceCoin.points[1][5], -560, "default-price coin on the same row")
    T.clean(world)
end)
