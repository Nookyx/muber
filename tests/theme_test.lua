-- W-06: built-in theme tokens and the Settings theme dropdown.

local T, H = ...


T.test("W-06: Default tokens equal today's literals and every theme resolves", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local theme = client.env.MuberX.Theme
    local classic = theme.Get("Default")
    T.eq(classic.Positive, "78c778", "Default positive is the shipped green")
    T.eq(classic.Negative, "cc7777", "Default negative is the shipped dusty rose")
    T.eq(classic.Gold, client.env.MuberX.Constants.GoldColor, "Default gold is the shared gold")
    for _, name in ipairs(theme.Names()) do
        local tokens = theme.Get(name)
        for _, key in ipairs({ "Gold", "Mage", "Positive", "Negative", "Warning", "Dim", "Hairline", "PanelFill", "Hover", "WindowTint", "InsetTint", "BorderTint", "PanelBorder", "RowFill" }) do
            T.ok(tokens[key] ~= nil, name .. " resolves " .. key)
        end
    end
    T.eq(theme.Get("No Such Theme").Positive, "78c778", "unknown theme falls back to Default")
    T.clean(world)
end)

T.test("every hex color token is exactly six digits, so |cff codes never leak", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local theme = client.env.MuberX.Theme
    for _, name in ipairs(theme.Names()) do
        local tokens = theme.Get(name)
        for _, key in ipairs({ "Mage", "Positive", "Negative", "Warning", "Dim" }) do
            T.ok(type(tokens[key]) == "string" and tokens[key]:match("^%x%x%x%x%x%x$"),
                name .. " " .. key .. " is a six-digit hex string: " .. tostring(tokens[key]))
        end
        T.ok(type(tokens.GoldCode) == "string" and tokens.GoldCode:match("^|cff%x%x%x%x%x%x$"),
            name .. " GoldCode is a six-digit |cff code: " .. tostring(tokens.GoldCode))
    end
    T.eq(theme.WarningCode(), "|cffffcc66", "the Default warning code parses as one color")
    T.clean(world)
end)

T.test("W-06: a corrupt saved theme falls back to Default on Initialize", function()
    local world = T.newWorld()
    local client = world:addClient("Alice", { db = { settings = { theme = "Rainbow" } } })
    T.settle(world)
    T.eq(client.env.MuberXDB.settings.theme, "Default", "unknown saved theme sanitized")
    T.clean(world)
end)

T.test("W-06: the theme dropdown saves the pick and repaints the menu label", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    client.env.SlashCmdList.MUBERX("")
    local ui = client.env.MuberX.UI
    T.ok(ui.themeMenuButton, "theme menu button exists")
    T.eq(ui.themeMenuButton.text, "Default", "menu reads the saved theme")
    ui.themeDropdown:select("Midnight")
    T.eq(client.env.MuberXDB.settings.theme, "Midnight", "pick persists")
    T.eq(ui.themeMenuButton.text, "Midnight", "menu label follows the pick")
    T.clean(world)
end)

T.test("F5: picking a theme rebuilds the window and stays on Settings", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    client.env.SlashCmdList.MUBERX("")
    local ui = client.env.MuberX.UI
    ui:SelectTab("settings")
    local oldFrame = ui.frame
    ui.themeDropdown:select("Midnight")
    T.eq(client.env.MuberXDB.settings.theme, "Midnight", "the choice saves")
    T.ok(ui.frame ~= oldFrame, "the window frame is rebuilt, not just refreshed")
    T.eq(ui.activeTab, "settings", "the rebuild returns to the Settings tab")
    T.ok(ui.themeMenuButton.text:find("Midnight", 1, true), "the menu button reads the new theme")
    T.clean(world)
end)

T.test("a theme pick tints the window frame art, not just dividers", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    client.env.MuberXDB.settings.classicBackground = "Flat"
    client.env.SlashCmdList.MUBERX("")
    local ui = client.env.MuberX.UI
    -- The flat panel multiplies the theme window tint over the
    -- shipped base color (fixture 0.08 grey at 0.9 alpha) and keeps
    -- the shipped alpha.
    T.eq(ui.frame.classicFlatPanel.TopSection.colorTexture[1], 0.08, "Default leaves the flat panel fill at the shipped base color")
    T.eq(ui.frame.classicFlatPanel.TopSection.colorTexture[4], 0.9, "the flat panel fill keeps the shipped alpha")
    ui:SelectTab("settings")
    ui.themeDropdown:select("Dark")
    T.eq(ui.frame.classicFlatPanel.TopSection.colorTexture[1], 0.6 * 0.08, "Dark darkens the flat panel fill")
    ui.themeDropdown:select("Midnight")
    T.eq(ui.frame.classicFlatPanel.TopSection.colorTexture[1], 0.55 * 0.08, "Midnight tints the flat panel fill blue")
    T.eq(ui.frame.classicFlatPanel.TopSection.colorTexture[2], 0.65 * 0.08, "the Midnight fill green follows")
    T.eq(ui.frame.classicFlatPanel.TopSection.colorTexture[4], 0.9, "theme picks keep the shipped alpha")
    T.eq(ui.frame.classicNineSlice.vertexColor[1], 0.7, "Midnight tints the NineSlice border")
    T.clean(world)
end)

T.test("themes carry panel and row-fill tokens; Default backs rows in a dark neutral", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local theme = client.env.MuberX.Theme
    local classic = theme.Get("Default")
    T.eq(classic.PanelFill[4], 0.45, "Default panel fill backs the select-a-driver box at its original alpha")
    T.eq(classic.PanelFill[1], 0, "Default panel fill is a dark neutral")
    T.eq(classic.PanelFill[2], 0, "Default panel fill stays neutral in green")
    T.eq(classic.PanelFill[3], 0, "Default panel fill stays neutral in blue")
    T.eq(classic.RowFill[4], 0.35, "Default row fill backs data rows at its original alpha")
    T.eq(classic.RowFill[1], 0, "Default row fill is a dark neutral")
    T.eq(classic.RowFill[2], 0, "Default row fill stays neutral in green")
    T.eq(classic.RowFill[3], 0, "Default row fill stays neutral in blue")
    T.eq(classic.PanelBorder[4], 0.25, "Default panel border keeps the hairline alpha")
    local midnight = theme.Get("Midnight")
    T.eq(midnight.PanelFill[4], 0.45, "Midnight panel fill is a soft navy panel")
    T.eq(midnight.RowFill[4], 0.35, "Midnight row fill sits at the spec card alpha")
    T.eq(midnight.PanelBorder[1], 0.6, "Midnight panel border takes the blue hairline")
    local warm = theme.Get("Warm Tavern")
    T.eq(warm.PanelFill[1], 0.25, "Warm Tavern panel fill is warm brown")
    T.clean(world)
end)

T.test("the window carries a shadow texture", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    client.env.SlashCmdList.MUBERX("")
    local ui = client.env.MuberX.UI
    T.ok(ui.shadowTex, "the window carries a shadow texture")
    T.eq(ui.shadowTex.colorTexture[1], 0, "the shadow is black")
    T.eq(ui.shadowTex.colorTexture[4], 0.35, "the shadow sits at 0.35 alpha")
    ui:SelectTab("settings")
    ui.themeDropdown:select("Midnight")
    T.eq(client.env.MuberX.Theme.MageCode(), "|cff7fb8ff", "Midnight driver names take the themed blue")
    T.clean(world)
end)

T.test("boxed panels fill and border through the theme, rows fill through RowFill", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    client.env.SlashCmdList.MUBERX("")
    local ui = client.env.MuberX.UI
    T.ok(ui.requestBox.fill, "Default boxed panels carry a backfill")
    T.eq(ui.requestBox.fill.colorTexture[4], 0.45, "Default fills the request box at its original alpha")
    ui:SelectTab("offerRides")
    client.env.MuberXDB.incoming[#client.env.MuberXDB.incoming + 1] = {
        rider = "Test B", portalCode = "SW", price = 5, status = "New", created = 0,
    }
    ui:Refresh()
    T.eq(ui.requestRows[1].fillTex.colorTexture[4], 0.35, "Default fills data rows at its original alpha")
    T.eq(ui.requestRows[1].fillTex.colorTexture[1], 0, "the Default row fill is black")
    ui:SelectTab("settings")
    ui.themeDropdown:select("Midnight")
    T.eq(ui.requestBox.fill.colorTexture[1], 0.08, "Midnight fills the request box navy")
    T.eq(ui.requestBox.fill.colorTexture[4], 0.45, "the Midnight panel fill alpha follows")
    T.eq(ui.requestBox.borders[1].colorTexture[1], 0.6, "Midnight borders the box in blue")
    ui:SelectTab("offerRides")
    T.eq(ui.requestRows[1].fillTex.colorTexture[4], 0.35, "Midnight fills data rows at card alpha")
    T.clean(world)
end)

T.test("the Modern portrait frame carries the bundled portal icon in a flat ring", function()
    local world = T.newWorld()
    local client, ui = H.openAppearance(world, "Modern")
    T.ok(ui.frame.portraitIcon, "the header carries the portrait icon")
    T.eq(ui.frame.portraitIcon.texture, "Interface\\AddOns\\MuberX\\Media\\MuberXPortal.tga",
        "the portrait icon is the bundled MuberXPortal art")
    T.eq(ui.frame.portraitIcon.texture, client.env.MuberX.Constants.HeaderIcon, "the portrait icon uses the shared HeaderIcon constant")
    T.eq(ui.frame.portraitIcon.atlas, nil, "the portrait icon draws no atlas")
    T.eq(ui.frame.portraitIcon.width, 54, "the portrait icon fills most of the disc")
    T.eq(ui.frame.portraitIcon.height, 54, "the portrait icon fills most of the disc")
    local border = client.env.MuberX.Theme.Border()
    T.eq(ui.frame.portraitRing.colorTexture[1], border[1], "the Modern disc ring wears the flat Border token")
    T.eq(ui.frame.portraitBg.colorTexture[1], 0, "the Modern disc interior is black")
    T.eq(ui.frame.portraitIcon.masks[1].points[1][2], ui.frame.portraitIcon, "the Modern icon clips to a circle of its own size")
    T.eq(ui.titleText.text, "MuberX - Mage Uber", "the title text is unchanged")
    T.clean(world)
end)
