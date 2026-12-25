-- W-06: built-in theme tokens and the Settings theme dropdown.

local T = ...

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
        for _, key in ipairs({ "Gold", "Mage", "Positive", "Negative", "Warning", "Dim", "Hairline", "PanelFill", "Hover", "WindowTint", "InsetTint", "BorderTint" }) do
            T.ok(tokens[key] ~= nil, name .. " resolves " .. key)
        end
    end
    T.eq(theme.Get("No Such Theme").Positive, "78c778", "unknown theme falls back to Classic")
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
