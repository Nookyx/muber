-- Beta.15 fix round: Default Price label color, the Classic Find
-- request-row state leak, Settings Network spacing, and the
-- version/footer order swap.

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

T.test("beta.15: Default Price labels use the standard white font object", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Classic", { spells = ALLIANCE_MAGE_SPELLS })
    T.eq(ui.defaultPriceLabel.fontObject, "GameFontHighlight", "portal Default Price label is white, not gold")
    T.eq(ui.eatsDefaultLabel.fontObject, "GameFontHighlight", "Muber Eats Default Price label is white, not gold")
    T.clean(world)
end)

T.test("beta.15: a Classic Find build after a Modern build keeps its own row top", function()
    local world = T.newWorld()
    local client, ui = openAppearance(world, "Modern", { spells = ALLIANCE_MAGE_SPELLS })
    T.eq(ui.requestPortalRows[1].check.points[1][5], -436, "Modern portal rows start at -436")
    -- Rebuild as Classic (appearance switch): the row top must reset,
    -- not leak the Modern value above the Classic box top (-454).
    client.env.MuberDB.settings.appearance = "Classic"
    client.env.Muber.UI:Rebuild()
    local rebuilt = client.env.Muber.UI
    T.eq(rebuilt.requestPortalRows[1].check.points[1][5], -498, "Classic portal rows start at -498 after a Modern build")
    T.eq(rebuilt.foodCheck.points[1][5], -498, "Classic Muber Eats checks start at -498 after a Modern build")
    T.clean(world)
end)

T.test("beta.15: Settings leaves a gap between the Connect button and the status lines", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Classic", { spells = ALLIANCE_MAGE_SPELLS })
    ui:SelectTab("settings")
    T.eq(ui.connectButton.points[1][5], -32, "the Connect button leads the Network section")
    T.eq(ui.networkLines[1].points[1][5], -64, "the first status line sits 8px below the button")
    T.eq(ui.networkLines[1].points[1][5] - (ui.connectButton.points[1][5] - ui.connectButton.height), -8,
        "an 8px gap separates the button from the first line")
    T.clean(world)
end)

T.test("beta.15: the installed version sits above the grey presence footer", function()
    local world = T.newWorld()
    local _, ui = openAppearance(world, "Classic", { spells = ALLIANCE_MAGE_SPELLS })
    ui:SelectTab("settings")
    T.ok(ui.versionLabel.points[1][5] > ui.networkFooter.points[1][5],
        "the version label sits above the footer (less negative y)")
    T.clean(world)
end)
