-- Phase 1: Appearance and Theme axes, merged geometry,
-- surface tokens, and the settings defaults.

local T = ...

local function openSettings(world, client)
    client.env.SlashCmdList.MUBERX("")
    local ui = client.env.MuberX.UI
    ui:SelectTab("settings")
    return ui
end

T.test("Appearance names, Get fallback and IsModern", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local appearance = client.env.MuberX.Appearance
    T.eq(#appearance.Names(), 2, "two appearances")
    T.eq(appearance.Names()[1], "Classic", "Classic is first")
    T.eq(appearance.Names()[2], "Modern", "Modern is second")
    T.eq(appearance.Get("Modern"), "Modern", "known appearance passes through")
    T.eq(appearance.Get("No Such"), "Classic", "unknown appearance reads as Classic")
    T.eq(appearance.Current(), "Classic", "fresh save defaults to Classic")
    T.eq(appearance.IsModern("Modern"), true, "IsModern names Modern")
    T.eq(appearance.IsModern("Classic"), false, "IsModern rejects Classic")
    T.eq(appearance.IsModern(), false, "IsModern with no argument reads the saved value")
    T.clean(world)
end)

T.test("picker name lists are alphabetical", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local appearance = client.env.MuberX.Appearance
    local theme = client.env.MuberX.Theme
    -- Exact alphabetical order, not just default-first: the accessors
    -- sort, so adding an option keeps the picker sorted.
    T.eq(appearance.Names()[1], "Classic", "appearance 1 is Classic")
    T.eq(appearance.Names()[2], "Modern", "appearance 2 is Modern")
    T.eq(appearance.ClassicBackgroundNames()[1], "Flat", "background 1 is Flat")
    T.eq(appearance.ClassicBackgroundNames()[2], "Marble", "background 2 is Marble")
    T.eq(appearance.ClassicBackgroundNames()[3], "Rock", "background 3 is Rock")
    T.eq(theme.Names()[1], "Dark", "theme 1 is Dark")
    T.eq(theme.Names()[2], "Default", "theme 2 is Default")
    T.eq(theme.Names()[3], "Midnight", "theme 3 is Midnight")
    T.eq(theme.Names()[4], "Warm Tavern", "theme 4 is Warm Tavern")
    for _, list in ipairs({ appearance.Names(), appearance.ClassicBackgroundNames(), theme.Names() }) do
        for i = 2, #list do
            T.ok(list[i - 1] < list[i], "picker list is strictly increasing: " .. list[i - 1] .. " < " .. list[i])
        end
    end
    T.clean(world)
end)

T.test("fresh database carries the axis defaults", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    T.eq(client.env.MuberXDB.schemaVersion, 2, "schema stamped to 2")
    T.eq(client.env.MuberXDB.settings.theme, "Default", "theme defaults to Default")
    T.eq(client.env.MuberXDB.settings.appearance, "Classic", "appearance defaults to Classic")
    T.clean(world)
end)

T.test("unknown theme and appearance values fall back to defaults", function()
    local world = T.newWorld()
    local client = world:addClient("Alice", {
        db = { settings = { theme = "Classic", appearance = "Ultraviolet" } },
    })
    T.settle(world)
    T.eq(client.env.MuberXDB.settings.theme, "Default", "unknown theme Classic falls back to Default")
    local lightClient = world:addClient("Bob", {
        db = { settings = { theme = "Light" } },
    })
    T.settle(world)
    T.eq(lightClient.env.MuberXDB.settings.theme, "Default", "unknown theme Light falls back to Default")
    T.eq(client.env.MuberXDB.settings.appearance, "Classic", "unknown appearance falls back")
    T.clean(world)
end)

T.test("every palette carries the Modern surface tokens", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local theme = client.env.MuberX.Theme
    T.eq(#theme.Names(), 4, "four palettes")
    T.eq(theme.Names()[1], "Dark", "Dark is the first palette alphabetically")
    for _, name in ipairs(theme.Names()) do
        local tokens = theme.Get(name)
        for _, key in ipairs({ "Surface", "SurfaceRaised", "SurfaceBar", "Border", "TextPrimary", "Accent" }) do
            T.ok(tokens[key] ~= nil, name .. " carries " .. key)
        end
    end
    T.eq(theme.Get("Dark").Surface[1], 0.039, "Dark surface matches the spec token")
    -- Default restores the original shipped literals: full-brightness
    -- tints and the original panel/row alphas.
    T.eq(theme.Get("Default").WindowTint[1], 1, "Default tints at full brightness")
    T.eq(theme.Get("Default").PanelFill[4], 0.45, "Default panel fill at its original alpha")
    T.eq(theme.Get("Default").RowFill[4], 0.35, "Default row fill at its original alpha")
    T.eq(theme.Get("Light").WindowTint[1], 1, "Get(Light) falls back to Default")
    T.eq(theme.Get("Light").PanelFill[4], 0.45, "Get(Light) reads Default tokens")
    T.clean(world)
end)

T.test("Geometry returns the Default/Standard source numbers", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local g = client.env.MuberX.Layout.Geometry("Classic")
    T.eq(g.ContentLeft, 14, "Classic content left")
    T.eq(g.ContentTop, -64, "Classic content top")
    T.eq(g.ContentWidth, 1252, "Classic content width")
    T.eq(g.ContentHeight, 644, "Classic content height")
    T.eq(g.FindListWidth, 1228, "Classic Find list width")
    T.eq(g.FindViewport, 353, "Classic Find viewport")
    T.eq(g.FindRowPitch, 30, "Classic Find row pitch")
    T.eq(g.FindRequestCardTop, -454, "Classic request card is content-relative")
    T.eq(g.FavoritesRowPitch, 46, "Classic Favorites row pitch")
    T.eq(g.CardWidth, nil, "Standard has no card geometry")
    T.eq(g.SidebarWidth, nil, "Standard has no rail geometry")
    T.clean(world)
end)

T.test("Geometry Modern/Standard uses the flat shell numbers", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local g = client.env.MuberX.Layout.Geometry("Modern")
    T.eq(g.ContentLeft, 16, "Modern content left")
    T.eq(g.ContentTop, -100, "Modern content top")
    T.eq(g.ContentWidth, 1248, "Modern content width")
    T.eq(g.ContentHeight, 620, "Modern content height")
    T.eq(g.HeaderHeight, 52, "Modern header bar height")
    T.eq(g.TabRowHeight, 34, "Modern tab row height")
    T.eq(g.FindListWidth, 1228, "Modern Find list width")
    T.eq(g.FindViewport, 305, "Modern Find viewport")
    T.eq(g.FindRowPitch, 30, "Modern Find row pitch")
    T.eq(g.FindRequestCardTop, 506, "Modern request card is window-absolute")
    T.eq(g.FindRequestCardHeight, 196, "Modern request card height")
    T.eq(g.FavoritesRowPitch, 48, "Modern Favorites row pitch")
    T.clean(world)
end)

T.test("Geometry returns Standard geometry per appearance, fresh each call", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local layout = client.env.MuberX.Layout
    local default = layout.Geometry("Classic")
    T.eq(default.ContentLeft, 14, "Classic content starts at x 14")
    T.eq(default.ContentWidth, 1252, "Classic content width")
    T.eq(default.FindListWidth, 1228, "Classic Find list width")
    T.eq(default.FindRowPitch, 30, "Classic Find row pitch")
    local modern = layout.Geometry("Modern")
    T.eq(modern.ContentLeft, 16, "Modern content starts at x 16")
    T.eq(modern.ContentWidth, 1248, "Modern content width")
    T.eq(modern.FindRowPitch, 30, "Modern Find row pitch")
    T.eq(modern.FindRequestCardTop, 506, "Modern request card is window-absolute")
    local again = layout.Geometry("Modern")
    T.ok(again ~= modern, "Geometry returns a fresh table each call")
    again.ContentLeft = 1
    T.eq(layout.Geometry("Modern").ContentLeft, 16, "mutating one result cannot poison the next")
    T.eq(layout.Geometry("Bogus").ContentLeft, 14, "unknown appearance falls back to Classic")
    T.clean(world)
end)

T.test("CurrentGeometry follows the saved appearance", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { settings = { appearance = "Modern" } } })
    T.settle(world)
    local g = client.env.MuberX.Layout.CurrentGeometry()
    T.eq(g.ContentLeft, 16, "saved Modern shifts the content")
    T.eq(g.ContentTop, -100, "saved Modern keeps its content top")
    T.clean(world)
end)

T.test("Settings builds Appearance and Theme dropdowns", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openSettings(world, client)
    T.ok(ui.appearanceMenuButton, "appearance menu button exists")
    T.ok(ui.themeMenuButton, "theme menu button exists")
    T.eq(ui.appearanceMenuButton.text, "Classic", "appearance button reads the saved appearance")
    T.eq(#ui.appearanceDropdown.button.menuEntries, 2, "one entry per appearance")
    T.clean(world)
end)

T.test("picking Appearance saves and rebuilds on Settings", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openSettings(world, client)
    local oldFrame = ui.frame
    ui.appearanceDropdown:select("Modern")
    T.eq(client.env.MuberXDB.settings.appearance, "Modern", "appearance pick persists")
    T.ok(ui.frame ~= oldFrame, "appearance pick rebuilds the window")
    T.eq(ui.activeTab, "settings", "rebuild stays on Settings")
    T.eq(ui.appearanceMenuButton.text, "Modern", "appearance button follows the pick")
    T.clean(world)
end)
