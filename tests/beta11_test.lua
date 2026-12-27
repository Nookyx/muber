-- Beta.11 fix round: Settings single card, Connect/Disconnect in
-- Settings, Modern title centering, disabled Modern buttons,
-- Favorites remove icon, Stats alignment, Find manual note.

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

T.test("beta.11: Modern title is vertically centered in the header bar", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Modern")
    T.eq(ui.titleText.points[1][4], 46, "Modern title keeps the swirl margin")
    T.eq(ui.titleText.points[1][5], -19, "Modern title centers in the 52px bar")
    T.clean(world)
end)

T.test("beta.11: Classic title stays in the template header band", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Classic")
    T.eq(ui.titleText.points[1][5], -5, "Classic title sits in the title band")
    T.clean(world)
end)

T.test("beta.11: Modern disabled buttons carry a dimmed disabled texture", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    T.eq(ui.scanButton.disabledTexture, 130871, "Scan carries the white8x8 disabled texture")
    local disabled = ui.scanButton:GetDisabledTexture()
    T.ok(disabled, "the disabled texture resolves")
    T.ok(disabled.colorTexture[1] < 0.6, "the disabled texture is dimmed")
    T.ok(ui.scanButton:GetScript("OnDisable"), "Modern buttons get an OnDisable handler")
    T.ok(ui.scanButton:GetScript("OnEnable"), "Modern buttons get an OnEnable handler")
    T.clean(world)
end)

T.test("beta.11: Modern Favorites rows use the remove icon, not a text button", function()
    local world = T.newWorld()
    local client, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    client.env.Muber.Services.ToggleFavorite("Zed Archer")
    ui:SelectTab("favorites")
    local row = ui.favRows[1]
    T.ok(row.removeIcon, "Modern favorites rows carry the remove icon")
    T.eq(row.removeIcon.texture, "Interface\\AddOns\\Muber\\Media\\Remove.tga", "the icon is the bundled Remove art")
    T.eq(row.removeButton.width, 20, "the remove control is the 20px icon button")
    T.eq(row.removeButton.text, nil, "the remove control carries no text label")
    T.clean(world)
end)

T.test("beta.11: Modern Stats dividers are inset 8px on both cards and rows start at the divider", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    ui:SelectTab("stats")
    T.eq(ui.statsHeaderDividers.provider.points[1][4], 20, "provider divider starts 8px inside its card")
    T.eq(ui.statsHeaderDividers.provider.width, 588, "provider divider fits inside its card")
    T.eq(ui.statsHeaderDividers.rider.points[1][4], 640, "rider divider starts 8px inside its card")
    T.eq(ui.statsHeaderDividers.rider.width, 588, "rider divider fits inside its card")
    T.eq(ui.statsLines.provider[1].points[1][4], 38, "provider text starts at divider plus 18")
    T.eq(ui.statsLines.rider[1].points[1][4], 658, "rider text starts at divider plus 18")
    T.clean(world)
end)

T.test("beta.11: Modern request card leaves a gap above the manual note", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    T.eq(ui.requestBox.fill.height, 196, "Modern request card is 196 tall")
    T.eq(ui.requestBox.fill.points[1][5] - ui.requestBox.fill.height, -588, "Modern request card ends at -588")
    T.eq(ui.manualNote.points[1][5], -600, "the manual note sits 12px below the card")
    T.clean(world)
end)

T.test("beta.11: Modern My Portals card has clear top padding over the headings", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    T.eq(ui.offerCard.fill.points[1][5], -454, "the card starts 16px above the header divider")
    T.eq(ui.offerCard.fill.points[1][5] - ui.offerCard.fill.height, -616, "the card still stops above the window bottom")
    T.clean(world)
end)

T.test("beta.11: Modern Settings is one card and Connect/Disconnect lives in Network", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    ui:SelectTab("settings")
    T.ok(ui.settingsCard, "Modern Settings carries a single card")
    T.eq(ui.settingsCard.fill.points[1][4], 4, "the card insets the content on the left")
    T.eq(ui.settingsCard.fill.width, 1240, "the card spans the tab with side padding")
    T.eq(ui.settingsCards, nil, "no per-section cards remain")
    T.ok(ui.connectButton, "Settings carries the Connect/Disconnect toggle")
    T.eq(ui.connectButton.height, 24, "the Settings toggle is 24 tall")
    T.eq(ui.connectButton.points[1][5], -32, "the toggle sits first in the Network section")
    T.clean(world)
end)

T.test("beta.11: Classic Settings also carries the Connect/Disconnect toggle in Network", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Classic", { spells = ALLIANCE_MAGE_SPELLS })
    ui:SelectTab("settings")
    T.ok(ui.connectButton, "Classic Settings carries the Connect/Disconnect toggle")
    T.eq(ui.connectButton.points[1][5], -32, "the toggle sits first in the Network section")
    T.eq(ui.settingsCard, nil, "Classic Settings keeps the template skin, no card")
    T.clean(world)
end)
