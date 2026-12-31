-- Find sort dropdown tests: the service ordering keys, the
-- second-row Sort control and Favorites-first placement, the
-- persisted preference, and favorites-first inside the zone groups.

local T, H = ...

local function names(result)
    local out = {}
    for _, listing in ipairs(result) do out[#out + 1] = listing.name end
    return out
end

T.test("ListingsForFinder keeps the here-first cheapest order by default", function()
    local world = T.newWorld()
    local client = world:addClient("Solo") -- zone: Stormwind City
    T.settle(world)
    local Services = client.env.MuberX.Services

    H.injectListings(client, {
        { name = "Away Cheap", zone = "Thunder Bluff", prices = { SW = 1 } },
        { name = "Here Expensive", zone = "Stormwind City", prices = { SW = 9 } },
        { name = "Here Cheap", zone = "Stormwind City", prices = { SW = 2 } },
        { name = "Away Expensive", zone = "Thunder Bluff", prices = { SW = 5 } },
    })

    local result = Services.ListingsForFinder()
    T.eq(names(result)[1], "Here Cheap", "the here group sorts by price first")
    T.eq(names(result)[2], "Here Expensive", "the here group stays ahead of away drivers")
    T.eq(names(result)[3], "Away Cheap", "the away group sorts by price")
    T.eq(names(result)[4], "Away Expensive", "the dearest away driver sorts last")
    T.eq(names(Services.ListingsForFinder(nil, "Bogus"))[1], "Here Cheap",
        "an unknown sort key falls back to Cheapest")
    T.clean(world)
end)

T.test("ListingsForFinder Highest rated orders by rating inside each zone group", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local Services = client.env.MuberX.Services

    H.injectListings(client, {
        { name = "Here Low", zone = "Stormwind City", prices = { SW = 1 }, rating = 3 },
        { name = "Here Unrated", zone = "Stormwind City", prices = { SW = 0.5 } },
        { name = "Here High", zone = "Stormwind City", prices = { SW = 9 }, rating = 5 },
        { name = "Away High", zone = "Thunder Bluff", prices = { SW = 1 }, rating = 4.9 },
        { name = "Away Low", zone = "Thunder Bluff", prices = { SW = 0 }, rating = 2 },
    })

    local result = Services.ListingsForFinder(nil, "Highest rated")
    T.eq(names(result)[1], "Here High", "the highest-rated here driver sorts first")
    T.eq(names(result)[2], "Here Low", "then the next here rating")
    T.eq(names(result)[3], "Here Unrated", "unrated drivers sort last in the group, not as zero")
    T.eq(names(result)[4], "Away High", "the away group follows, rated first")
    T.eq(names(result)[5], "Away Low", "the lowest away rating sorts last")
    T.clean(world)
end)

T.test("Highest rated ties break by price, never by rating count", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local Services = client.env.MuberX.Services

    H.injectListings(client, {
        { name = "Veteran", zone = "Stormwind City", prices = { SW = 5 }, rating = 4.5, ratingCount = 10 },
        { name = "Newcomer", zone = "Stormwind City", prices = { SW = 2 }, rating = 4.5, ratingCount = 1 },
    })

    local result = Services.ListingsForFinder(nil, "Highest rated")
    T.eq(names(result)[1], "Newcomer", "equal ratings order by price, not by rating count")
    T.eq(names(result)[2], "Veteran", "the dearer equal-rating driver follows")
    T.clean(world)
end)

T.test("ListingsForFinder Name orders by name key inside each zone group", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local Services = client.env.MuberX.Services

    H.injectListings(client, {
        { name = "Zed", zone = "Stormwind City", prices = { SW = 1 }, rating = 5 },
        { name = "Ab", zone = "Stormwind City", prices = { SW = 9 }, rating = 1 },
        { name = "Mid", zone = "Thunder Bluff", prices = { SW = 0 } },
        { name = "Bo", zone = "Thunder Bluff", prices = { SW = 8 } },
    })

    local result = Services.ListingsForFinder(nil, "Name")
    T.eq(names(result)[1], "Ab", "name order ignores price and rating")
    T.eq(names(result)[2], "Zed", "the here group stays first, alphabetical")
    T.eq(names(result)[3], "Bo", "the away group follows, alphabetical")
    T.eq(names(result)[4], "Mid", "the away alphabetical order completes")
    T.clean(world)
end)

T.test("ListingsForFinder Cheapest uses the filtered city's price", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local Services = client.env.MuberX.Services

    H.injectListings(client, {
        { name = "Zed", zone = "Thunder Bluff", prices = { SW = 5, IF = 2 } },
        { name = "Ab", zone = "Thunder Bluff", prices = { SW = 5 } },
        { name = "Mid", zone = "Thunder Bluff", prices = { SW = 3 } },
    })

    local result = Services.ListingsForFinder("SW", "Cheapest")
    T.eq(names(result)[1], "Mid", "the filtered price sorts (3g)")
    T.eq(names(result)[2], "Ab", "equal filtered prices fall back to the name key")
    T.eq(names(result)[3], "Zed", "Zed's SW price is 5, not its 2g IF price")
    T.clean(world)
end)

T.test("the Sort dropdown saves the choice and reorders the visible list", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)

    H.injectListings(client, {
        { name = "Alpha", zone = "Stormwind City", prices = { SW = 9 }, rating = 5 },
        { name = "Bravo", zone = "Stormwind City", prices = { SW = 1 }, rating = 2 },
    })
    ui:Refresh()
    T.eq(ui.findVisible[1], "Bravo", "Cheapest is the default sort")
    T.eq(ui.findVisible[2], "Alpha", "the dearer driver follows")

    ui.sortDropdown:select("Highest rated")
    T.eq(client.env.MuberXDB.settings.findSort, "Highest rated", "the pick persists")
    T.eq(ui.sortDropdown.button.text, "Highest rated", "the button label follows the pick")
    T.eq(ui.findVisible[1], "Alpha", "the highest-rated driver moves first")
    T.eq(ui.findVisible[2], "Bravo", "the lower-rated driver follows")

    ui.sortDropdown:select("Name")
    T.eq(client.env.MuberXDB.settings.findSort, "Name", "the Name pick persists")
    T.eq(ui.findVisible[1], "Alpha", "name order puts Alpha first")
    T.eq(ui.findVisible[2], "Bravo", "name order puts Bravo second")
    T.clean(world)
end)

T.test("favorites-first stays inside the zone groups on the second row", function()
    local world = T.newWorld()
    local client = world:addClient("Solo") -- zone: Stormwind City
    T.settle(world)
    local ui = H.openWindow(client)
    local Services = client.env.MuberX.Services

    H.injectListings(client, {
        { name = "Here Plain", zone = "Stormwind City", prices = { SW = 1 } },
        { name = "Away Favorite", zone = "Thunder Bluff", prices = { SW = 1 } },
        { name = "Here Favorite", zone = "Stormwind City", prices = { SW = 9 } },
    })
    Services.ToggleFavorite("Away Favorite")
    Services.ToggleFavorite("Here Favorite")
    ui.findFavoritesFirst = true
    ui:Refresh()

    T.eq(ui.findVisible[1], "Here Favorite", "the here favorite leads its group")
    T.eq(ui.findVisible[2], "Here Plain", "the here group stays ahead of away favorites")
    T.eq(ui.findVisible[3], "Away Favorite", "the away favorite leads only its own group")
    T.eq(#ui.findSectionHeaders, 2, "one section header per group")
    T.eq(ui.findSectionHeaders[1].text, "In your zone (2)", "the here header counts both here drivers")
    T.eq(ui.findSectionHeaders[2].text, "Elsewhere (1)", "the away header follows")
    T.clean(world)
end)

T.test("the second row carries the Sort dropdown and the Favorites-first checkbox", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)

    T.ok(ui.sortDropdown and ui.sortDropdown.button, "the Sort dropdown is built")
    T.eq(ui.sortDropdown.button.points[1][1], "LEFT", "the sort dropdown chains LEFT to its label")
    T.eq(ui.sortDropdown.button.points[1][2], ui.sortLabel, "the sort dropdown chains to the Sort label")
    T.eq(ui.findFavFirstCheck.points[1][1], "LEFT", "the Favorites-first checkbox chains LEFT")
    T.eq(ui.findFavFirstCheck.points[1][2], ui.sortDropdown.button,
        "the Favorites-first checkbox chains right of the sort dropdown")
    T.eq(ui.findFavFirstCheck.points[1][4], 12, "with a 12px gap")
    T.eq(ui.findFavFirstLabel.points[1][2], ui.findFavFirstCheck,
        "the Favorites-first label still anchors to its checkbox")
    T.eq(ui.ratingDropdown.button.points[1][2], ui.ratingLabel,
        "the rating dropdown chains to its label")
    T.eq(ui.ratingLabel.points[1][2], ui.findHereOnlyLabel,
        "the Rating label chains right of the here-only label on the first row")
    T.clean(world)
end)

T.test("checkbox labels ride their checkbox vertical centre, and the rows sit one pitch up", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)

    -- Both checkbox labels carry a single LEFT anchor with y 0: the
    -- label midpoint rides the checkbox midpoint, never a hand-computed
    -- TOP offset that drifts with font height.
    for _, label in ipairs({ ui.findHereOnlyLabel, ui.findFavFirstLabel }) do
        T.eq(#label.points, 1, "the checkbox label carries one anchor only")
        T.eq(label.points[1][1], "LEFT", "the checkbox label anchors LEFT")
        T.eq(label.points[1][5], 0, "the checkbox label rides the checkbox centre")
    end
    T.eq(ui.sortLabel.text, "Sort:", "the sort row label carries the colon, like Filters:")
    T.eq(ui.sortDropdown.button.points[2][5], -38, "the sort row sits 32px below the filter row top")
    T.eq(ui.findHereOnlyCheck.points[2][5], -6, "the filter row sits on the shared first-row top")
    T.clean(world)
end)

T.test("the column headers keep 34px below the sort row and the list grows with it", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)

    T.eq(ui.findHeaders[1].points[1][5], -72, "the headers sit 34px below the sort row top")
    T.eq(ui.driverScroll.points[1][5], -95, "the list starts 6px below the divider")
    T.eq(ui.driverScroll.height, 353, "the Classic viewport shows eleven full rows")
    T.clean(world)
end)

T.test("the saved sort choice re-syncs the dropdown on refresh", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { settings = { findSort = "Name" } } })
    T.settle(world)
    local ui = H.openWindow(client)

    T.eq(ui.sortDropdown.button.text, "Name", "a saved sort choice shows on the dropdown")
    T.clean(world)
end)

T.test("a corrupt saved sort choice sanitizes to Cheapest", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { settings = { findSort = "Nearest" } } })
    T.settle(world)
    T.eq(client.env.MuberXDB.settings.findSort, "Cheapest", "an unknown saved sort falls back")
    local ui = H.openWindow(client)
    T.eq(ui.sortDropdown.button.text, "Cheapest", "the dropdown shows the fallback")
    T.clean(world)
end)
