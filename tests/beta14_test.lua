-- Beta.14 fix round: the enabled Modern button takes the dimmed-base
-- treatment and disabled becomes a distinct ghost; the Portals card
-- widens so the header divider and icons stay inside it.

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

T.test("beta.14: enabled Modern buttons use the dimmed base fill with contrast text", function()
    local world = T.newWorld()
    local client, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    local surface = client.env.Muber.Theme.Surface()
    local accent = client.env.Muber.Theme.Accent()
    T.ok(math.abs(ui.scanButton:GetNormalTexture().colorTexture[1] - surface[1] * 0.55) < 0.01,
        "secondary enabled fill is dimmed Surface")
    T.ok(math.abs(ui.requestButton:GetNormalTexture().colorTexture[1] - accent[1] * 0.45) < 0.01,
        "primary enabled fill is dimmed Accent")
    T.eq(ui.scanButton:GetFontString().textColor[1], 1, "secondary enabled text contrasts the dimmed fill")
    T.eq(ui.requestButton:GetFontString().textColor[1], 1, "primary enabled text contrasts the dimmed fill")
    T.eq(ui.requestButton:GetHighlightTexture().colorTexture[4], 0.45, "primary hover tints toward the Accent")
    T.clean(world)
end)

T.test("beta.14: the disabled Modern button is a ghost, distinct from enabled", function()
    local world = T.newWorld()
    local client, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    local border = client.env.Muber.Theme.Border()
    local dim = client.env.Muber.Theme.DimRGB()
    local disabled = ui.scanButton:GetDisabledTexture()
    T.ok(math.abs(disabled.colorTexture[1] - border[1]) < 0.01, "disabled fill is the Border color")
    T.eq(disabled.colorTexture[4], 0.25, "disabled fill is translucent")
    T.ok(disabled.colorTexture[1] ~= ui.scanButton:GetNormalTexture().colorTexture[1],
        "disabled fill differs from the enabled fill")
    ui.scanButton:GetScript("OnDisable")(ui.scanButton)
    T.eq(ui.scanButton:GetFontString().textColor[1], dim[1], "disabled text uses Dim")
    T.eq(ui.scanButton.borderStrips[1].colorTexture[4], 0.6, "disabled outline dims")
    ui.scanButton:GetScript("OnEnable")(ui.scanButton)
    T.eq(ui.scanButton:GetFontString().textColor[1], 1, "re-enabled text returns to contrast")
    T.eq(ui.scanButton.borderStrips[1].colorTexture[4], 1, "re-enabled outline restores")
    T.clean(world)
end)

T.test("beta.14: the Portals card keeps the header divider and icons inside it", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    T.eq(ui.offerCard.fill.points[1][4], 8, "the card insets 8px from the content left")
    T.eq(ui.offerCard.fill.width, 1236, "the card spans to 4px short of the content right")
    T.ok(ui.offerCard.fill.points[1][4] + ui.offerCard.fill.width > 1240,
        "the card right edge passes the header divider's right edge")
    T.eq(ui.portalRows[1].icon.points[1][4], 2, "the first icon sits 2px inside its holder")
    T.eq(ui.portalRows[1].holder.points[1][4], 12, "the holder sits at the content margin")
    T.ok(14 - ui.offerCard.fill.points[1][4] >= 6,
        "the first icon sits at least 6px clear of the card's left border")
    T.clean(world)
end)
