-- W-06: built-in theme tokens and the Settings theme dropdown.

local T, H = ...


T.test("W-06: Default tokens equal today's literals and every theme resolves", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local theme = client.env.Muber.Theme
    local classic = theme.Get("Default")
    T.eq(classic.Positive, "78c778", "Default positive is the shipped green")
    T.eq(classic.Negative, "cc7777", "Default negative is the shipped dusty rose")
    T.eq(classic.Gold, client.env.Muber.Constants.GoldColor, "Default gold is the shared gold")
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
    local theme = client.env.Muber.Theme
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
    T.eq(client.env.MuberDB.settings.theme, "Default", "unknown saved theme sanitized")
    T.clean(world)
end)

T.test("W-06: the theme dropdown saves the pick and repaints the menu label", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    client.env.SlashCmdList.MUBER("")
    local ui = client.env.Muber.UI
    T.ok(ui.themeMenuButton, "theme menu button exists")
    T.eq(ui.themeMenuButton.text, "Default", "menu reads the saved theme")
    ui.themeDropdown:select("Midnight")
    T.eq(client.env.MuberDB.settings.theme, "Midnight", "pick persists")
    T.eq(ui.themeMenuButton.text, "Midnight", "menu label follows the pick")
    T.clean(world)
end)

T.test("F5: picking a theme rebuilds the window and stays on Settings", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    client.env.SlashCmdList.MUBER("")
    local ui = client.env.Muber.UI
    ui:SelectTab("settings")
    local oldFrame = ui.frame
    ui.themeDropdown:select("Midnight")
    T.eq(client.env.MuberDB.settings.theme, "Midnight", "the choice saves")
    T.ok(ui.frame ~= oldFrame, "the window frame is rebuilt, not just refreshed")
    T.eq(ui.activeTab, "settings", "the rebuild returns to the Settings tab")
    T.ok(ui.themeMenuButton.text:find("Midnight", 1, true), "the menu button reads the new theme")
    T.clean(world)
end)

T.test("a theme pick tints the window frame art, not just dividers", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    client.env.SlashCmdList.MUBER("")
    local ui = client.env.Muber.UI
    T.eq(ui.frame.InsetBg.vertexColor[1], 1, "Default tints the inset art at full brightness")
    ui:SelectTab("settings")
    ui.themeDropdown:select("Dark")
    T.eq(ui.frame.InsetBg.vertexColor[1], 0.55, "Dark darkens the inset art")
    ui.themeDropdown:select("Midnight")
    T.eq(ui.frame.InsetBg.vertexColor[1], 0.45, "Midnight tints the inset background blue")
    T.eq(ui.frame.InsetBg.vertexColor[2], 0.55, "the Midnight inset green follows")
    T.eq(ui.frame.Bg.vertexColor[1], 0.55, "Midnight tints the outer rock background")
    T.eq(ui.frame.TopBorder.vertexColor[1], 0.7, "Midnight tints the frame borders")
    T.clean(world)
end)

T.test("themes carry panel and row-fill tokens; Default backs rows in a dark neutral", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local theme = client.env.Muber.Theme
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
    client.env.SlashCmdList.MUBER("")
    local ui = client.env.Muber.UI
    T.ok(ui.shadowTex, "the window carries a shadow texture")
    T.eq(ui.shadowTex.colorTexture[1], 0, "the shadow is black")
    T.eq(ui.shadowTex.colorTexture[4], 0.35, "the shadow sits at 0.35 alpha")
    ui:SelectTab("settings")
    ui.themeDropdown:select("Midnight")
    T.eq(client.env.Muber.Theme.MageCode(), "|cff7fb8ff", "Midnight mage names take the themed blue")
    T.clean(world)
end)

T.test("boxed panels fill and border through the theme, rows fill through RowFill", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    client.env.SlashCmdList.MUBER("")
    local ui = client.env.Muber.UI
    T.ok(ui.requestBox.fill, "Default boxed panels carry a backfill")
    T.eq(ui.requestBox.fill.colorTexture[4], 0.45, "Default fills the request box at its original alpha")
    ui:SelectTab("portals")
    client.env.MuberDB.incoming[#client.env.MuberDB.incoming + 1] = {
        customer = "Test B", portalCode = "SW", price = 5, status = "New", created = 0,
    }
    ui:Refresh()
    T.eq(ui.requestRows[1].fillTex.colorTexture[4], 0.35, "Default fills data rows at its original alpha")
    T.eq(ui.requestRows[1].fillTex.colorTexture[1], 0, "the Default row fill is black")
    ui:SelectTab("settings")
    ui.themeDropdown:select("Midnight")
    T.eq(ui.requestBox.fill.colorTexture[1], 0.08, "Midnight fills the request box navy")
    T.eq(ui.requestBox.fill.colorTexture[4], 0.45, "the Midnight panel fill alpha follows")
    T.eq(ui.requestBox.borders[1].colorTexture[1], 0.6, "Midnight borders the box in blue")
    ui:SelectTab("portals")
    T.eq(ui.requestRows[1].fillTex.colorTexture[4], 0.35, "Midnight fills data rows at card alpha")
    T.clean(world)
end)

T.test("the header row carries the bundled portal icon in front of the title", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    client.env.SlashCmdList.MUBER("")
    local ui = client.env.Muber.UI
    T.ok(ui.headerIcon, "the header carries an icon texture")
    T.eq(ui.headerIcon.texture, "Interface\\AddOns\\Muber\\Media\\MuberPortal.tga",
        "the header icon is the bundled MuberPortal art")
    T.eq(ui.headerIcon.texture, client.env.Muber.Constants.HeaderIcon, "the header icon uses the shared HeaderIcon constant")
    T.eq(ui.headerIcon.atlas, nil, "the header icon no longer draws an atlas")
    T.eq(ui.headerIcon.width, 18, "the header icon reads at 18px in the default Classic appearance")
    T.eq(ui.headerIcon.height, 18, "the header icon reads at 18px in the default Classic appearance")
    T.eq(ui.headerIcon.layer, "OVERLAY", "the header icon draws on the title layer")
    T.eq(ui.headerIcon.points[1][1], "RIGHT", "the icon sits left of the title text")
    T.eq(ui.headerIcon.points[1][2], ui.titleText, "the icon anchors to the title")
    T.eq(ui.headerIcon.points[1][3], "LEFT", "the icon's right edge meets the title's left edge")
    T.eq(ui.headerIcon.points[1][4], -6, "the icon leaves a 6px gap before the title")
    T.eq(ui.headerIcon.points[1][5], 0, "the icon rides the title's vertical centre")
    T.eq(ui.titleText.text, "Muber - Mage Uber", "the title text is unchanged")
    T.clean(world)
end)
