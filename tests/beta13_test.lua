-- Beta.13 fix round: Modern button outlines and primary contrast,
-- Accept/Decline row clearance, and the card top sign fixes
-- (Settings Network header and Portals headings inside their cards).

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

T.test("beta.13: Modern buttons carry a Border outline so they read on any fill", function()
    local world = T.newWorld()
    local client, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    T.ok(ui.scanButton.borderStrips, "Scan carries outline strips")
    T.eq(#ui.scanButton.borderStrips, 4, "four outline strips per button")
    T.eq(ui.scanButton.borderStrips[1].height, 1, "top strip is 1px tall")
    T.eq(ui.scanButton.borderStrips[1].width, ui.scanButton.width, "top strip spans the button")
    local border = client.env.Muber.Theme.Border()
    T.eq(ui.scanButton.borderStrips[1].colorTexture[1], border[1], "outline uses the Border token")
    T.clean(world)
end)

T.test("beta.13: primary button text contrasts against its dimmed Accent fill", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Modern", {
        spells = ALLIANCE_MAGE_SPELLS,
        db = { settings = { appearance = "Modern", theme = "Midnight" } },
    })
    local fs = ui.requestButton:GetFontString()
    T.eq(fs.textColor[1], 1, "Midnight primary text contrasts the dimmed blue fill")
    T.eq(fs.textColor[2], 1, "Midnight primary text contrasts the dimmed blue fill")
    T.eq(fs.textColor[3], 1, "Midnight primary text contrasts the dimmed blue fill")
    T.clean(world)
end)

T.test("beta.13: the disabled primary state is a distinct ghost", function()
    local world = T.newWorld()
    local client, ui = openAppearance(world, "Modern", {
        spells = ALLIANCE_MAGE_SPELLS,
        db = { settings = { appearance = "Modern", theme = "Midnight" } },
    })
    local border = client.env.Muber.Theme.Border()
    local dim = client.env.Muber.Theme.DimRGB()
    local disabled = ui.requestButton:GetDisabledTexture()
    T.ok(math.abs(disabled.colorTexture[1] - border[1]) < 0.01, "disabled fill is the Border color")
    T.eq(disabled.colorTexture[4], 0.25, "disabled fill is translucent")
    ui.requestButton:GetScript("OnDisable")(ui.requestButton)
    local fs = ui.requestButton:GetFontString()
    T.eq(fs.textColor[1], dim[1], "disabled text uses Dim")
    ui.requestButton:GetScript("OnEnable")(ui.requestButton)
    T.eq(fs.textColor[1], 1, "re-enabled text returns to the contrast color")
    T.clean(world)
end)

T.test("beta.13: Accept and Decline sit inside their request row", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    local row = ui.requestRows[1]
    T.eq(row.accept.height, 16, "Accept is 16 tall, clear of the 22-tall row fill")
    T.eq(row.decline.height, 16, "Decline is 16 tall, clear of the 22-tall row fill")
    T.clean(world)
end)

T.test("beta.13: the Portals card covers the headings and the first icon row", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    T.eq(ui.offerCard.fill.points[1][5], -410, "the card starts 12px above the header top")
    T.eq(ui.offerCard.fill.height, 206, "the card ends 4px below the note row")
    T.eq(ui.offerCard.fill.points[1][5] - ui.offerCard.fill.height, -616, "the card bottom stays above the window edge")
    T.clean(world)
end)

T.test("beta.13: the Settings card starts above the Network header", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    ui:SelectTab("settings")
    T.eq(ui.settingsCard.fill.points[1][5], -4, "the card starts 8px above the Network header")
    T.ok(ui.settingsCard.fill.points[1][5] > ui.settingsSectionHeaders.Network.points[1][5],
        "the Network header sits inside the card")
    T.clean(world)
end)
