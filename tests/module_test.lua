-- Module registry and load-order smoke tests.
local T = ...

T.test("all TOC modules register", function()
    local world = T.newWorld()
    local client = world:addClient("Alice")
    local NS = client.env.Muber
    T.ok(NS, "Muber namespace exists")
    -- 35 TOC files minus Core/Module.lua and Muber.lua, which never declare.
    local count = 0
    for _ in pairs(NS.Modules) do count = count + 1 end
    T.eq(count, 33)
    for _, name in ipairs({
        "Core.Constants", "Core.Theme", "Core.Layout", "Core.Util", "Core.Net.Channel", "Core.Protocol", "Core.Database",
        "Core.Net.Transport", "Core.Net.Presence", "Core.Net.Discovery",
        "Core.Net.NotFound", "Core.Net.Bootstrap", "Core.Net.Beacons",
        "Core.Net.VersionCheck", "Core.Net.Inbox", "Core.Net.Diagnostics",
        "Services.PortalServices", "Services.Sounds", "Services.Bookings",
        "UI.Widgets", "UI.MainFrame", "UI.DriverRows", "UI.RequestRidePanel", "UI.RequestRideTab", "UI.FavoritesTab",
        "UI.OfferRidesTab", "UI.OfferRequests", "UI.StatisticsTab", "UI.SettingsTab", "UI.MinimapButton",
        "Core.Commands",
    }) do
        T.ok(NS.Modules[name], "module registered: " .. name)
    end
    T.clean(world)
end)

T.test("MuberDB initialized with defaults on ADDON_LOADED", function()
    local world = T.newWorld()
    local client = world:addClient("Alice")
    T.settle(world)
    local db = client.env.MuberDB
    T.ok(type(db) == "table", "MuberDB is a table")
    T.eq(db.schemaVersion, 2)
    T.eq(db.online, false)
    T.eq(db.free, false)
    T.eq(db.defaultPrice, 1)
    T.eq(db.network.enabled, true)
    T.ok(type(db.network.peers) == "table", "network.peers table")
    T.ok(client.env.Muber.State.initialized, "State.initialized set")
    T.clean(world)
end)

T.test("module registry rejects duplicates and bad dependencies", function()
    local world = T.newWorld()
    local client = world:addClient("Alice")
    local NS = client.env.Muber

    local okDuplicate = pcall(NS.Module, "Core.Constants", {})
    T.ok(not okDuplicate, "re-declaring a module fails")

    local okMissing = pcall(NS.Module, "Test.Bad", { "Does.Not.Exist" })
    T.ok(not okMissing, "declaring with an unknown dependency fails")

    local okUnknown = pcall(NS.Mod, "No.Such.Module")
    T.ok(not okUnknown, "looking up an unknown module fails")

    T.clean(world)
end)

T.test("the load message shows whatever NS.Version holds (Policy B suffix)", function()
    -- The in-game version print must read NS.Version, never a
    -- hardcoded string, so a prerelease suffix carried in the TOC and
    -- NS.Version (Policy B) shows up in game automatically.
    local world = T.newWorld()
    local client = world:addClient("Alice")
    T.settle(world)
    local NS = client.env.Muber
    local needle = "Loaded v" .. NS.Version
    local found = false
    for _, text in ipairs(client.chatTexts) do
        if text:find(needle, 1, true) then found = true end
    end
    T.ok(found, "load message contains the NS.Version string: " .. needle)
    T.clean(world)
end)

T.test("slash commands are registered", function()
    local world = T.newWorld()
    local client = world:addClient("Alice")
    T.eq(client.env.SLASH_MUBER1, "/muber")
    T.eq(client.env.SLASH_MUBER2, "/mu")
    T.ok(type(client.env.SlashCmdList.MUBER) == "function", "SlashCmdList.MUBER is a function")
    T.clean(world)
end)

T.test("the WHO Mage search module is removed", function()
    -- WHO discovery is gone: the module file is no longer in the TOC, so it
    -- never registers. Muber finds Mages through MuberNet and known contacts
    -- only. Saved WHO candidates are left to expire on their own (no migration).
    local world = T.newWorld()
    local client = world:addClient("Alice")
    local NS = client.env.Muber
    T.ok(NS.Modules["Core.WhoDiscovery"] == nil, "Core.WhoDiscovery module is not registered")
    T.ok(NS.WhoDiscovery == nil, "NS.WhoDiscovery is not exposed")
    T.clean(world)
end)