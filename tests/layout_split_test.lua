-- MUB-134 Phase 5: Split layout. Find and Favorites become
-- master-detail panes; selection updates the detail immediately.
-- UI.selectedMage drives Find; UI.favSelected drives Favorites.

local T = ...

local function openSplit(world, name, opts)
    opts = opts or {}
    opts.db = opts.db or {}
    opts.db.settings = opts.db.settings or {}
    opts.db.settings.layout = "Split"
    local client = world:addClient(name or "Solo", opts)
    T.settle(world)
    client.env.SlashCmdList.MUBER("")
    return client, client.env.Muber.UI
end

T.test("MUB-134 Phase 5: Split Find master pane is 444 wide with detail at x 460", function()
    local world = T.newWorld()
    local _, ui = openSplit(world, "Solo")
    T.eq(ui.mageScroll.width, 444, "master pane is 444 wide")
    T.eq(ui.mageScroll.points[1][5], -80, "Default master pane starts at tab -80")
    T.eq(ui.splitDetail.width, 772, "detail pane is 772 wide")
    T.eq(ui.splitDetail.points[1][4], 460, "detail pane sits at x 460")
    T.eq(ui.splitDetail.points[1][5], -80, "detail pane shares the master top")
    T.eq(ui.requestBox.fill.shown, false, "Split hides the Standard request box")
    T.clean(world)
end)

T.test("MUB-134 Phase 5: Split Find master rows pitch 56 and detail follows selection", function()
    local world = T.newWorld()
    local client, ui = openSplit(world, "Solo")
    local NS = client.env.Muber
    NS.State.listings = {}
    NS.State.listings[NS.Util.NameKey("Aelindra")] = { name = "Aelindra", zone = "Stormwind", seen = NS.Util.Now(), prices = { SW = 1 }, rating = 4.5, whisperAddress = "Aelindra" }
    NS.State.listings[NS.Util.NameKey("Kael")] = { name = "Kael", zone = "Ironforge", seen = NS.Util.Now(), prices = { IF = 2 }, whisperAddress = "Kael" }
    ui:RefreshFind()
    T.eq(#ui.splitRows, 2, "two listings render two master rows")
    T.eq(ui.splitRows[1].height, 48, "master rows are 48 tall")
    T.eq(ui.splitRows[2].points[1][5], -56, "master rows pitch 56")
    T.ok(ui.splitRows[1].subText.text:find("Stormwind", 1, true), "master subline carries the zone")
    ui.selectedMage = "Aelindra"
    ui:RefreshFind()
    T.ok(ui.splitDetail.nameText.text:find("Aelindra", 1, true), "detail names the selected driver")
    T.eq(ui.splitDetail.ratingText.text, "4.5", "detail shows the rating number")
    T.eq(#ui.splitDetail.portalRows, 3, "detail builds a portal check pool")
    T.ok(ui.splitDetail.requestButton.shown, "detail shows the request button for a selection")
    T.clean(world)
end)

T.test("MUB-134 Phase 5: Split Find detail shows a hint with no selection", function()
    local world = T.newWorld()
    local _, ui = openSplit(world, "Solo")
    ui:RefreshFind()
    T.eq(ui.splitDetail.nameText.text, "Select a driver", "empty detail shows the hint")
    T.eq(ui.splitDetail.requestButton.shown, false, "no request button without a selection")
    T.clean(world)
end)

T.test("MUB-134 Phase 5: Split Favorites defaults favSelected to the first favorite", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { settings = { layout = "Split" } } })
    T.settle(world)
    client.env.Muber.Services.ToggleFavorite("Zed Archer")
    client.env.Muber.Services.ToggleFavorite("Abel Stone")
    client.env.SlashCmdList.MUBER("")
    local ui = client.env.Muber.UI
    ui:RefreshFavorites()
    T.eq(ui.favSelected, "Abel Stone", "detail defaults to the first alphabetical favorite")
    T.ok(ui.splitFavDetail.nameText.text:find("Abel Stone", 1, true), "detail names the defaulted favorite")
    T.eq(ui.favScroll.width, 444, "Favorites master pane is 444 wide")
    T.eq(ui.splitFavDetail.width, 772, "Favorites detail pane is 772 wide")
    T.clean(world)
end)

T.test("MUB-134 Phase 5: Split Favorites master click selects the detail", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { settings = { layout = "Split" } } })
    T.settle(world)
    client.env.Muber.Services.ToggleFavorite("Zed Archer")
    client.env.Muber.Services.ToggleFavorite("Abel Stone")
    client.env.SlashCmdList.MUBER("")
    local ui = client.env.Muber.UI
    ui:RefreshFavorites()
    ui.splitFavRows[2]:RunScript("OnClick")
    T.eq(ui.favSelected, "Zed Archer", "master click sets favSelected")
    T.ok(ui.splitFavDetail.nameText.text:find("Zed Archer", 1, true), "detail follows the master click")
    T.clean(world)
end)
