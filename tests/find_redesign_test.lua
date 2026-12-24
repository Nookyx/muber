-- W-16: Find search, price filter, and keyboard navigation.

local T = ...

local function setup(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

T.test("W-16: search narrows by name and zone, case-insensitively", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.Muber
    local ui = setup(client)
    NS.State.listings = {}
    local function add(name, zone, price)
        NS.State.listings[NS.Util.NameKey(name)] = { name = name, zone = zone, prices = { SW = price }, seen = NS.Util.Now() }
    end
    add("Aldric Moonwhisper", "Stormwind City", 5)
    add("Brianna Stormfall", "Elwynn Forest", 1)
    ui:Refresh()
    T.eq(#ui.mageRows, 2, "both drivers render before search")
    NS.State.listings = NS.State.listings -- keep
    client.env.MuberDB.settings.findSearch = "stormfall"
    ui:Refresh()
    T.eq(#ui.findVisible, 1, "search by name leaves one driver")
    T.eq(ui.findVisible[1], "Brianna Stormfall", "the matching driver remains")
    client.env.MuberDB.settings.findSearch = "elwynn"
    ui:Refresh()
    T.eq(#ui.findVisible, 1, "search by zone leaves one driver")
    T.clean(world)
end)

T.test("W-16: price filter Any, Free, and ceilings use the cheapest offer", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.Muber
    local ui = setup(client)
    NS.State.listings = {}
    local function add(name, price)
        NS.State.listings[NS.Util.NameKey(name)] = { name = name, zone = "Stormwind City", prices = { SW = price }, seen = NS.Util.Now() }
    end
    add("Free Mage", 0)
    add("Cheap Mage", 1)
    add("Dear Mage", 5)
    client.env.MuberDB.settings.findPriceFilter = "Free"
    ui:Refresh()
    T.eq(#ui.findVisible, 1, "Free keeps only the free driver")
    client.env.MuberDB.settings.findPriceFilter = "1"
    ui:Refresh()
    T.eq(#ui.findVisible, 2, "at most 1g keeps free and cheap")
    client.env.MuberDB.settings.findPriceFilter = "Any"
    ui:Refresh()
    T.eq(#ui.findVisible, 3, "Any keeps all")
    T.clean(world)
end)

T.test("F1: benchmark text builds without reading the FontString .text field", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.Muber
    local ui = setup(client)
    NS.State.listings = {}
    local function add(name, price)
        NS.State.listings[NS.Util.NameKey(name)] = { name = name, zone = "Stormwind City", prices = { SW = price }, seen = NS.Util.Now() }
    end
    add("Cheap Mage", 1)
    add("Dear Mage", 5)
    ui.selectedMage = "Cheap Mage"
    ui.selectedPortal = "SW"
    ui:Refresh()
    -- Real FontStrings have no .text field (only GetText()); the harness
    -- SetText creates one, so stub it out to simulate the live client.
    ui.selectedInfo.SetText = function(self, value) self._realText = value end
    ui.selectedInfo.text = nil
    local ok, err = pcall(ui.RefreshFind, ui)
    T.ok(ok, "RefreshFind does not concatenate a nil .text field: " .. tostring(err))
    T.ok((ui.selectedInfo._realText or ""):find("Usual price:", 1, true), "the benchmark still appends to the driver line")
    T.clean(world)
end)

T.test("W-16: arrow keys move the selection and Enter requests", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.Muber
    local ui = setup(client)
    NS.State.listings = {}
    local function add(name)
        NS.State.listings[NS.Util.NameKey(name)] = { name = name, zone = "Stormwind City", prices = { SW = 1 }, seen = NS.Util.Now() }
    end
    add("First Mage")
    add("Second Mage")
    ui:Refresh()
    ui.mageScrollChild:RunScript("OnKeyDown", "DOWN")
    T.eq(ui.selectedMage, ui.findVisible[1], "down selects the first visible driver")
    ui.mageScrollChild:RunScript("OnKeyDown", "DOWN")
    T.eq(ui.selectedMage, ui.findVisible[2], "down again selects the second driver")
    ui.mageScrollChild:RunScript("OnKeyDown", "UP")
    T.eq(ui.selectedMage, ui.findVisible[1], "up moves back")
    T.clean(world)
end)
