-- Beta.12 fix round: Stats Per-city alignment, Settings card padding,
-- Find row parity with Classic and scrollbar fit, Modern button
-- contrast against card fills.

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

T.test("beta.12: Modern Stats Per-city subheaders start at the divider x", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    ui:SelectTab("stats")
    T.eq(ui.statsLines.provider[5].points[1][4], 20, "provider Per-city subheader aligns with the divider")
    T.eq(ui.statsLines.rider[5].points[1][4], 640, "rider Per-city subheader aligns with the divider")
    T.clean(world)
end)

T.test("beta.12: Modern Settings card pads the Network header and the version label", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    ui:SelectTab("settings")
    local cardTop = ui.settingsCard.fill.points[1][5]
    T.eq(cardTop, -4, "the card starts 8px above the Network header")
    T.ok(cardTop > ui.settingsSectionHeaders.Network.points[1][5],
        "the Network header sits inside the card")
    local cardBottom = cardTop - ui.settingsCard.fill.height
    T.ok(cardBottom < ui.versionLabel.points[1][5] - 14,
        "the card ends below the version label with clearance")
    T.clean(world)
end)

T.test("beta.12: Modern Find rows match Classic pitch and height", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    T.eq(ui.mageScroll.height, 302, "Modern viewport fills the space above the request card")
    T.eq(ui.mageScroll.width, 1228, "Modern list width leaves room for the scrollbar")
    T.ok(T.rect(ui.mageScroll).right + 16 <= 1280,
        "the scrollbar stays inside the window")
    T.clean(world)
end)

T.test("beta.12: Modern Find geometry tokens equal Classic row metrics", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { settings = { appearance = "Modern" } } })
    T.settle(world)
    local Layout = client.env.Muber.Layout
    local modern = Layout.Geometry("Modern")
    local classic = Layout.Geometry("Classic")
    T.eq(modern.FindRowPitch, classic.FindRowPitch, "Modern row pitch equals Classic")
    T.eq(modern.FindRowHeight, classic.FindRowHeight, "Modern row height equals Classic")
    T.eq(modern.FindRowPitch, 30, "Modern row pitch is 30")
    T.eq(modern.FindRowHeight, 26, "Modern row height is 26")
    T.eq(modern.FindViewport, 302, "Modern viewport is 302")
    T.eq(modern.FindListWidth, 1228, "Modern list width is 1228")
    T.clean(world)
end)

T.test("beta.12: Modern secondary buttons contrast against the card fill", function()
    local world = T.newWorld()
    local client, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    local surface = client.env.Muber.Theme.Surface()
    local raised = client.env.Muber.Theme.SurfaceRaised()
    T.ok(math.abs(ui.scanButton:GetNormalTexture().colorTexture[1] - surface[1] * 0.55) < 0.01,
        "secondary button normal fill is dimmed Surface, not the card's SurfaceRaised")
    T.ok(surface[1] ~= raised[1] or surface[2] ~= raised[2] or surface[3] ~= raised[3],
        "Surface differs from SurfaceRaised in the current theme")
    T.clean(world)
end)
