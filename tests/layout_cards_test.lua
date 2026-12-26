-- MUB-134 Phase 4: Cards layout. Find and Favorites become two-column
-- card grids; My Portals request and offer rows become 48px cards.
-- The Find request card stays fixed below the grid.

local T = ...

local function openCards(world, name, opts)
    opts = opts or {}
    opts.db = opts.db or {}
    opts.db.settings = opts.db.settings or {}
    opts.db.settings.layout = "Cards"
    local client = world:addClient(name or "Solo", opts)
    T.settle(world)
    client.env.SlashCmdList.MUBER("")
    return client, client.env.Muber.UI
end

T.test("MUB-134 Phase 4: Cards Find grid renders two-column cards", function()
    local world = T.newWorld()
    local _, ui = openCards(world, "Solo")
    T.eq(ui.mageScroll.height, 344, "Default Cards grid height derives from the request card top")
    T.eq(ui.mageScroll.points[1][5], -98, "Default Cards grid starts at tab -98")
    T.eq(ui.findHeaders[1].shown, false, "Cards hides the table headers")
    T.eq(ui.findHeaderDivider.shown, false, "Cards hides the header divider")
    T.eq(#(ui.findCards or {}), 0, "no cards before any listings arrive")
    T.clean(world)
end)

T.test("MUB-134 Phase 4: Cards Find cards place by column and row", function()
    local world = T.newWorld()
    local client, ui = openCards(world, "Solo")
    local NS = client.env.Muber
    NS.State.listings = {}
    NS.State.listings[NS.Util.NameKey("Aelindra")] = { name = "Aelindra", zone = "Stormwind", seen = NS.Util.Now(), prices = { SW = 1 }, rating = 4.5, whisperAddress = "Aelindra" }
    NS.State.listings[NS.Util.NameKey("Kael")] = { name = "Kael", zone = "Ironforge", seen = NS.Util.Now(), prices = { IF = 2 }, whisperAddress = "Kael" }
    NS.State.listings[NS.Util.NameKey("Lyra")] = { name = "Lyra", zone = "Orgrimmar", seen = NS.Util.Now(), prices = { OR = 1 }, whisperAddress = "Lyra" }
    ui:RefreshFind()
    T.eq(#ui.findCards, 3, "three listings render three cards")
    T.eq(ui.findCards[1].width, 388, "cards are 388 wide")
    T.eq(ui.findCards[1].height, 144, "cards are 144 tall")
    T.eq(ui.findCards[2].points[1][4], 404, "second card sits in column 2 at x 404")
    T.eq(ui.findCards[2].points[1][5], 0, "second card stays in row 1")
    T.eq(ui.findCards[3].points[1][4], 0, "third card wraps to column 1")
    T.eq(ui.findCards[3].points[1][5], -160, "third card pitches 160 below row 1")
    T.ok(ui.findCards[1].nameText.text:find("Aelindra", 1, true), "card name shows the driver")
    T.eq(ui.mageScrollChild.height, 320, "scroll child height is ceil(3/2) * 160")
    T.ok(ui.requestBox, "the request card stays built below the grid")
    T.clean(world)
end)

T.test("MUB-134 Phase 4: Modern Cards grid keeps the request card visible", function()
    local world = T.newWorld()
    local _, ui = openCards(world, "Solo", { db = { settings = { appearance = "Modern" } } })
    T.eq(ui.mageScroll.height, 262, "Modern Cards grid is 262 tall")
    T.eq(ui.mageScroll.points[1][5], -118, "Modern Cards grid starts at tab -118")
    T.eq(ui.requestBox.fill.points[1][5], -392, "Modern request card still starts at tab -392")
    T.clean(world)
end)

T.test("MUB-134 Phase 4: Cards Favorites renders cards with whisper and remove", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { settings = { layout = "Cards" } } })
    T.settle(world)
    client.env.Muber.Services.ToggleFavorite("Aelindra")
    local ui = client.env.Muber.UI
    client.env.SlashCmdList.MUBER("")
    ui:RefreshFavorites()
    T.eq(#(ui.favCards or {}), 1, "one favorite renders one card")
    local card = ui.favCards[1]
    T.eq(card.width, 388, "favorite cards are 388 wide")
    T.eq(card.whisperButton.width, 120, "card Whisper button is 120 wide")
    T.eq(card.whisperButton.points[1][5], -122, "card Whisper sits at y -122")
    T.eq(card.removeButton.points[1][4], 256, "card Remove sits at x 256")
    T.eq(card.noteEdit.points[1][5], -86, "card note box sits at y -86")
    T.eq(ui.favScroll.height, 538, "Cards Favorites viewport is 538")
    T.eq(ui.favScroll.points[1][5], -98, "Default Cards Favorites grid starts at tab -98")
    T.clean(world)
end)

T.test("MUB-134 Phase 4: Cards My Portals request rows are 48px cards", function()
    local world = T.newWorld()
    local _, ui = openCards(world, "Solo", { spells = { 10059, 11416, 11419 } })
    local first = ui.requestRows[1]
    T.eq(first.height, 48, "Cards request rows are 48 tall")
    T.eq(first.accept.height, 28, "Cards Accept buttons are 28 tall")
    T.eq(ui.requestRows[2].points[1][5], -136, "Cards request rows pitch 52")
    T.eq(ui.portalHeaders[1].shown, false, "Cards omits the portal header band")
    T.ok(ui.portalRows[1].holder.fillTex, "Cards offer rows carry a card fill")
    T.clean(world)
end)
