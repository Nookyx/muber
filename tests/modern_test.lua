-- Phase 2: Modern appearance, Standard layout. The shell,
-- flat widgets and per-tab Modern geometry. Default appearance is
-- covered by the existing tab tests; here only Modern (and the
-- Default absence of the pill) is asserted.

local T, H = ...


local function openModern(world, name, opts)
    opts = opts or {}
    opts.db = opts.db or {}
    opts.db.settings = opts.db.settings or {}
    opts.db.settings.appearance = "Modern"
    local client = world:addClient(name or "Solo", opts)
    T.settle(world)
    client.env.SlashCmdList.MUBERX("")
    return client, client.env.MuberX.UI
end

T.test(" Phase 2: Modern shell is a plain frame with pill and flat x", function()
    local world = T.newWorld()
    local _, ui = openModern(world, "Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.eq(ui.frame.template, nil, "Modern shell uses no Blizzard template")
    T.ok(ui.frame.portraitIcon, "Modern shell draws the portal portrait icon")
    T.eq(ui.headerIcon, nil, "Modern shell carries no separate header icon")
    T.ok(ui.surfaceFill, "Modern shell draws a Surface fill")
    T.ok(ui.statusPill, "Modern shell carries the status pill")
    T.eq(ui.statusPill.width, 216, "mage pill is 216 wide, holding the offering segment")
    T.eq(ui.statusPill.height, 28, "pill is 28 tall")
    T.eq(ui.statusPill.points[1][4], 1000, "mage pill anchors at x 1000, right edge unchanged")
    T.eq(ui.statusPill.points[1][5], -12, "pill anchors at y -12")
    T.eq(ui.closeButton.normalTexture, 130871, "Modern close button uses the white8x8 state asset")
    T.eq(ui.closeButton.pushedTexture, 130871, "Modern close button has a pushed state texture")
    T.eq(ui.closeButton.highlightTexture, 130871, "Modern close button has a highlight state texture")
    T.ok(ui.closeButton:GetNormalTexture(), "Modern close button exposes its normal texture")
    T.ok(ui.statusPillText.text:find("Connected", 1, true), "pill mirrors the connected status string")
    T.clean(world)
end)

T.test(" Phase 2: Modern content frame and tab row follow geometry", function()
    local world = T.newWorld()
    local _, ui = openModern(world)
    local content = ui.tabs.requestRide.content
    T.eq(content.width, 1248, "Modern content is 1248 wide")
    T.eq(content.height, 620, "Modern content is 620 tall")
    T.eq(content.points[1][4], 16, "Modern content anchors at x 16")
    T.eq(content.points[1][5], -100, "Modern content anchors at y -100")
    local tabButton = ui.tabs.requestRide.button
    T.eq(tabButton.height, 34, "Modern tab row is 34 tall")
    T.eq(tabButton.points[1][5], -56, "Modern tab row starts at y -56")
    T.clean(world)
end)

T.test(" Phase 2: Classic shell carries the status bubble too", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    client.env.SlashCmdList.MUBERX("")
    local ui = client.env.MuberX.UI
    T.ok(ui.statusPill, "Classic shell carries the status bubble")
    T.ok(ui.statusDot, "Classic bubble carries the presence dot")
    T.ok(ui.connectButton, "Classic shell carries the connect toggle")
    T.ok(ui.frame.portraitFrame, "Classic shell carries the portrait frame")
    T.eq(ui.headerIcon, nil, "Classic shell carries no separate header icon")
    T.clean(world)
end)

T.test(" Phase 2: Modern Find uses the single filter row", function()
    local world = T.newWorld()
    local client, ui = openModern(world, "M", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.eq(ui.driverScroll.points[1][5], -95, "Modern driver list starts at tab -95")
    T.eq(ui.driverScroll.height, 305, "Modern driver viewport is 305")
    T.eq(ui.findSearchEdit.width, 200, "Modern search field is 200 wide")
    T.eq(ui.findSearchEdit.height, 24, "Modern search field is 24 tall")
    T.eq(ui.searchLabel, nil, "Modern search carries no label")
    T.eq(ui.priceDropdown.button.width, 110, "Price dropdown is 110 wide")
    T.ok(ui.findHereOnlyCheck and ui.findFavFirstCheck, "the Find rows carry both checks in Modern")
    T.eq(ui.findHeaders[1].points[1][5], -72, "Modern headers sit at tab -72")
    T.eq(ui.findHeaders[1].text, "Driver", "Modern headers use Title Case like Classic")
    T.eq(ui.requestBox.fill.points[1][5], -406, "Modern request card starts at tab -406")
    T.eq(ui.requestBox.fill.height, 196, "Modern request card is 196 tall")
    T.eq(ui.requestButton.normalTexture, 130871, "Request Portal uses the white8x8 state asset")
    local accent = client.env.MuberX.Theme.Accent()
    T.ok(math.abs(ui.requestButton:GetNormalTexture().colorTexture[1] - accent[1] * 0.45) < 0.01, "primary button fills dimmed Accent")
    T.eq(ui.requestButton:GetHighlightTexture().colorTexture[4], 0.45, "flat hover tints toward Accent at 0.45")
    T.eq(ui.requestButton:GetPushedTexture().colorTexture[4], 0.65, "flat pushed tints toward Accent at 0.65")
    T.eq(ui.requestButton:GetFontString().textColor[1], 1, "primary button text contrasts the dimmed Accent")
    T.clean(world)
end)

T.test(" Phase 2: Modern Favorites band, viewport and rows", function()
    local world = T.newWorld()
    local _, ui = openModern(world, "M", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.eq(ui.favSearchEdit.width, 200, "Modern favorites search is 200 wide")
    T.eq(ui.favSearchEdit.height, 24, "Modern favorites search is 24 tall")
    T.eq(ui.favScroll.height, 531, "Modern favorites viewport is 531")
    T.eq(ui.favScroll.points[1][5], -71, "Modern favorites scroll starts at tab -71")
    T.eq(ui.favHeaders[1].points[1][5], -48, "Modern favorites headers sit at tab -48")
    T.clean(world)
end)

T.test(" Phase 2: Modern Statistics and Settings geometry", function()
    local world = T.newWorld()
    local _, ui = openModern(world, "M", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.eq(ui.statsHeaders.driver.points[1][5], -24, "Modern stats headers sit at tab -24")
    T.eq(ui.statsHeaders.driver.text, "As a Driver", "Modern stats headers use Title Case")
    T.eq(ui.statsExtraHeader.points[1][5], -356, "Modern ride-history header sits inside its card at tab -356")
    T.eq(ui.settingsSectionHeaders.Network.text, "Network", "Modern settings headers use Title Case")
    T.eq(ui.settingsSectionHeaders.Appearance.points[1][5] < ui.settingsSectionHeaders.Behavior.points[1][5], true,
        "settings cards stack in section order")
    T.clean(world)
end)

T.test(" Phase 2: Modern Find row pitch matches Classic (30, 26 tall)", function()
    local world = T.newWorld()
    local driver = world:addClient("Mage", { spells = H.ALLIANCE_MAGE_SPELLS })
    driver.env.MuberXDB = driver.env.MuberXDB or {}
    T.settle(world)
    local client, ui = openModern(world, "Solo")
    -- A listing row is created on refresh; drive one listing in via the
    -- seed-free path: refresh with no listings still leaves no rows, so
    -- assert the geometry constants the build read instead.
    local geo = client.env.MuberX.Layout.CurrentGeometry()
    T.eq(geo.FindRowPitch, 30, "Modern Find pitch matches Classic")
    T.eq(geo.FindRowHeight, 26, "Modern Find row height matches Classic")
    T.eq(geo.FindViewport, 305, "Modern Find viewport is 305")
    T.eq(geo.FindRequestCardTop, 506, "Modern request card top is window-absolute 506")
    T.clean(world)
end)
