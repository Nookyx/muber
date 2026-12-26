-- MUB-134 Phase 3: Sidebar layout. Shell only: a left rail replaces
-- the tab strip, content shifts to x 210 and narrows, and every tab
-- keeps its Standard arrangement. Works with both appearances.

local T = ...

local function openSidebar(world, name, appearance)
    local opts = {}
    opts.db = { settings = { layout = "Sidebar" } }
    if appearance then opts.db.settings.appearance = appearance end
    local client = world:addClient(name or "Solo", opts)
    T.settle(world)
    client.env.SlashCmdList.MUBER("")
    return client, client.env.Muber.UI
end

T.test("MUB-134 Phase 3: Sidebar rail stacks tab rows down the left edge", function()
    local world = T.newWorld()
    local _, ui = openSidebar(world, "Solo")
    local first = ui.tabs.find.button
    T.eq(first.width, 166, "rail rows are 166 wide")
    T.eq(first.height, 48, "rail rows are 48 tall")
    T.eq(first.points[1][4], 12, "rail rows anchor at x 12")
    T.eq(first.points[1][5], -60, "first rail row starts at y -60")
    local second = ui.tabs.favorites.button
    local pos = 0
    for i, id in ipairs(ui.tabOrder) do if id == "favorites" then pos = i - 1 end end
    T.eq(second.points[1][5], -60 - pos * 54, "favorites rail row pitches 54 per position")
    T.eq(ui.tabs.find.selectedBar.width, 2, "rail selection is a left strip")
    T.eq(ui.tabs.find.selectedBar.height, 48, "rail selection strip spans the row")
    T.ok(ui.sidebarDivider, "Sidebar draws the rail divider")
    T.eq(ui.sidebarDivider.width, 1, "rail divider is 1px wide")
    T.eq(ui.sidebarDivider.points[1][4], 190, "rail divider sits at x 190")
    T.ok(ui.railStatusText, "Sidebar pins a status line to the rail bottom")
    T.eq(ui.railStatusText.points[1][5], -684, "rail status sits near the rail bottom")
    T.clean(world)
end)

T.test("MUB-134 Phase 3: Sidebar content starts at x 210 and narrows", function()
    local world = T.newWorld()
    local _, ui = openSidebar(world, "Solo")
    local content = ui.tabs.find.content
    T.eq(content.points[1][4], 210, "Sidebar content anchors at x 210")
    T.eq(content.width, 1056, "Sidebar content is 1056 wide")
    T.eq(ui.mageScroll.width, 1032, "Find list narrows to 1032")
    T.ok(ui.findHeaders, "Find keeps its table headers in Sidebar")
    T.ok(ui.scanButton, "Find keeps its Scan control in Sidebar")
    T.ok(ui.requestPanel or ui.requestBox, "Find keeps its request panel in Sidebar")
    T.clean(world)
end)

T.test("MUB-134 Phase 3: Sidebar works with Modern appearance too", function()
    local world = T.newWorld()
    local _, ui = openSidebar(world, "Solo", "Modern")
    T.eq(ui.tabs.find.button.height, 48, "Modern Sidebar rail rows stay 48 tall")
    T.eq(ui.tabs.find.content.points[1][4], 210, "Modern Sidebar content anchors at x 210")
    T.eq(ui.tabs.find.content.height, 620, "Modern Sidebar content keeps 620 height")
    T.ok(ui.statusPill, "Modern Sidebar keeps the status pill")
    T.eq(ui.mageScroll.width, 1032, "Modern Find list narrows to 1032")
    T.clean(world)
end)

T.test("MUB-134 Phase 3: Sidebar Favorites list tracks the narrower content", function()
    local world = T.newWorld()
    local _, ui = openSidebar(world, "Solo")
    T.eq(ui.favScroll.width, 1032, "Favorites list narrows to 1032")
    T.eq(ui.favHeaderDivider.width, 1032, "Favorites divider spans the narrowed list")
    T.clean(world)
end)
