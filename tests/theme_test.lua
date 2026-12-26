-- W-06: built-in theme tokens and the Settings theme dropdown.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 }

T.test("W-06: Classic tokens equal today's literals and every theme resolves", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local theme = client.env.Muber.Theme
    local classic = theme.Get("Classic")
    T.eq(classic.Positive, "78c778", "Classic positive is the shipped green")
    T.eq(classic.Negative, "cc7777", "Classic negative is the shipped dusty rose")
    T.eq(classic.Gold, client.env.Muber.Constants.GoldColor, "Classic gold is the shared gold")
    for _, name in ipairs(theme.Names()) do
        local tokens = theme.Get(name)
        for _, key in ipairs({ "Gold", "Mage", "Positive", "Negative", "Warning", "Dim", "Hairline", "PanelFill", "Hover", "WindowTint", "InsetTint", "BorderTint", "PanelBorder", "RowFill", "Rune" }) do
            T.ok(tokens[key] ~= nil, name .. " resolves " .. key)
        end
    end
    T.eq(theme.Get("No Such Theme").Positive, "78c778", "unknown theme falls back to Classic")
    T.clean(world)
end)

T.test("MUB-121: every hex color token is exactly six digits, so |cff codes never leak", function()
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
    T.eq(theme.WarningCode(), "|cffffcc66", "the Classic warning code parses as one color")
    T.clean(world)
end)

T.test("W-06: a corrupt saved theme falls back to Classic on Initialize", function()
    local world = T.newWorld()
    local client = world:addClient("Alice", { db = { settings = { theme = "Rainbow" } } })
    T.settle(world)
    T.eq(client.env.MuberDB.settings.theme, "Classic", "unknown saved theme sanitized")
    T.clean(world)
end)

T.test("W-06: the theme dropdown saves the pick and repaints the menu label", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    client.env.SlashCmdList.MUBER("")
    local ui = client.env.Muber.UI
    T.ok(ui.themeMenuButton, "theme menu button exists")
    T.eq(ui.themeMenuButton.text, "Classic", "menu reads the saved theme")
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
    T.eq(ui.frame.InsetBg.vertexColor[1], 1, "Classic tints the inset art white (no visible change)")
    ui:SelectTab("settings")
    ui.themeDropdown:select("Midnight")
    T.eq(ui.frame.InsetBg.vertexColor[1], 0.45, "Midnight tints the inset background blue")
    T.eq(ui.frame.InsetBg.vertexColor[2], 0.55, "the Midnight inset green follows")
    T.eq(ui.frame.Bg.vertexColor[1], 0.55, "Midnight tints the outer rock background")
    T.eq(ui.frame.TopBorder.vertexColor[1], 0.7, "Midnight tints the frame borders")
    T.clean(world)
end)

T.test("themes carry panel, row-fill and rune tokens; Classic backs rows in a dark neutral and fades the rune in", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local theme = client.env.Muber.Theme
    local classic = theme.Get("Classic")
    T.eq(classic.PanelFill[4], 0.45, "Classic panel fill backs the select-a-driver box at the shared alpha")
    T.eq(classic.PanelFill[1], 0, "Classic panel fill is a dark neutral")
    T.eq(classic.PanelFill[2], 0, "Classic panel fill stays neutral in green")
    T.eq(classic.PanelFill[3], 0, "Classic panel fill stays neutral in blue")
    T.eq(classic.RowFill[4], 0.35, "Classic row fill backs data rows at the shared alpha")
    T.eq(classic.RowFill[1], 0, "Classic row fill is a dark neutral")
    T.eq(classic.RowFill[2], 0, "Classic row fill stays neutral in green")
    T.eq(classic.RowFill[3], 0, "Classic row fill stays neutral in blue")
    T.eq(classic.Rune[4], 0.30, "Classic rune layer fades in at the shared alpha")
    T.eq(classic.PanelBorder[4], 0.25, "Classic panel border keeps the hairline alpha")
    local midnight = theme.Get("Midnight")
    T.eq(midnight.PanelFill[4], 0.45, "Midnight panel fill is a soft navy panel")
    T.eq(midnight.RowFill[4], 0.35, "Midnight row fill sits at the spec card alpha")
    T.eq(midnight.Rune[4], 0.30, "Midnight rune layer fades in at the shared alpha")
    T.eq(midnight.PanelBorder[1], 0.6, "Midnight panel border takes the blue hairline")
    local warm = theme.Get("Warm Tavern")
    T.eq(warm.PanelFill[1], 0.25, "Warm Tavern panel fill is warm brown")
    T.eq(warm.Rune[2], 0.85, "Warm Tavern rune takes the warm tint")
    T.clean(world)
end)

T.test("the window carries a shadow and a theme-driven rune layer", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    client.env.SlashCmdList.MUBER("")
    local ui = client.env.Muber.UI
    T.ok(ui.shadowTex, "the window carries a shadow texture")
    T.eq(ui.shadowTex.colorTexture[1], 0, "the shadow is black")
    T.eq(ui.shadowTex.colorTexture[4], 0.35, "the shadow sits at 0.35 alpha")
    T.ok(ui.runeTex, "the window carries a rune texture")
    T.eq(ui.runeTex.layer, "ARTWORK", "the rune draws in ARTWORK, above the template inset art")
    T.eq(ui.runeTex.texture, client.env.Muber.Constants.StarIcon, "the rune layer uses the bundled star texture")
    T.eq(ui.runeTex.alpha, 0.30, "Classic fades the rune layer in at 0.30")
    ui:SelectTab("settings")
    ui.themeDropdown:select("Midnight")
    T.eq(ui.runeTex.alpha, 0.30, "Midnight fades the rune layer in at 0.30")
    T.eq(ui.runeTex.vertexColor[1], 0.6, "Midnight tints the rune blue")
    T.eq(client.env.Muber.Theme.MageCode(), "|cff7fb8ff", "Midnight mage names take the themed blue")
    T.clean(world)
end)

T.test("boxed panels fill and border through the theme, rows fill through RowFill", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    client.env.SlashCmdList.MUBER("")
    local ui = client.env.Muber.UI
    T.ok(ui.requestBox.fill, "Classic boxed panels carry a backfill")
    T.eq(ui.requestBox.fill.colorTexture[4], 0.45, "Classic fills the request box at the shared alpha")
    ui:SelectTab("portals")
    T.eq(ui.requestRows[1].fillTex.colorTexture[4], 0.35, "Classic fills data rows at the shared alpha")
    T.eq(ui.requestRows[1].fillTex.colorTexture[1], 0, "the Classic row fill is black")
    ui:SelectTab("settings")
    ui.themeDropdown:select("Midnight")
    T.eq(ui.requestBox.fill.colorTexture[1], 0.08, "Midnight fills the request box navy")
    T.eq(ui.requestBox.fill.colorTexture[4], 0.45, "the Midnight panel fill alpha follows")
    T.eq(ui.requestBox.borders[1].colorTexture[1], 0.6, "Midnight borders the box in blue")
    ui:SelectTab("portals")
    T.eq(ui.requestRows[1].fillTex.colorTexture[4], 0.35, "Midnight fills data rows at card alpha")
    T.clean(world)
end)
