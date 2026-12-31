-- Beta.15 fix round: Default Price label color, the Classic Find
-- request-row state leak, Settings Network spacing, and the
-- version/footer order swap.

local T, H = ...


T.test("Default Price labels use the standard white font object", function()
    local world = T.newWorld()
    local _, ui = H.openAppearance(world, "Classic", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.eq(ui.defaultPriceLabel.fontObject, "GameFontHighlight", "portal Default Price label is white, not gold")
    T.eq(ui.eatsDefaultLabel.fontObject, "GameFontHighlight", "Muber Eats Default Price label is white, not gold")
    T.clean(world)
end)

T.test("a Classic Find build after a Modern build keeps its own row top", function()
    local world = T.newWorld()
    local client, ui = H.openAppearance(world, "Modern", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.eq(ui.requestPortalRows[1].check.points[1][5], -450, "Modern portal rows start at -450")
    -- Rebuild as Classic (appearance switch): the row top must reset,
    -- not leak the Modern value above the Classic box top (-454).
    client.env.MuberXDB.settings.appearance = "Classic"
    client.env.MuberX.UI:Rebuild()
    local rebuilt = client.env.MuberX.UI
    T.eq(rebuilt.requestPortalRows[1].check.points[1][5], -498, "Classic portal rows start at -498 after a Modern build")
    T.eq(rebuilt.foodCheck.points[1][5], -498, "Classic Muber Eats checks start at -498 after a Modern build")
    T.clean(world)
end)

T.test("Settings keeps the status lines inside Diagnostics, above the test buttons", function()
    local world = T.newWorld()
    local _, ui = H.openAppearance(world, "Classic", { spells = H.ALLIANCE_MAGE_SPELLS })
    ui:SelectTab("settings")
    T.eq(ui.connectButton.points[1][5], ui.settingsSectionHeaders.Network.points[1][5] - 20,
        "the Connect button leads the Network section, 20px below its header")
    T.eq(ui.networkLines[1].points[1][5], ui.settingsSectionHeaders.Diagnostics.points[1][5] - 20,
        "the first status line sits 20px below the Diagnostics header")
    T.eq(ui.networkLines[2].points[1][5] - ui.networkLines[1].points[1][5], -24,
        "the status lines step down at a 24px pitch")
    T.eq(ui.networkTestButton.points[1][5] - ui.networkLines[3].points[1][5], -24,
        "the Diagnostics buttons follow the last status line at one pitch")
    T.clean(world)
end)

T.test("the installed version sits above the grey presence footer", function()
    local world = T.newWorld()
    local _, ui = H.openAppearance(world, "Classic", { spells = H.ALLIANCE_MAGE_SPELLS })
    ui:SelectTab("settings")
    T.ok(ui.versionLabel.points[1][5] > ui.networkFooter.points[1][5],
        "the version label sits above the footer (less negative y)")
    T.clean(world)
end)
