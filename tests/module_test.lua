-- Module registry and load-order smoke tests.
local T = ...

T.test("all TOC modules register", function()
    local world = T.newWorld()
    local client = world:addClient("Alice")
    local NS = client.env.MuberX
    T.ok(NS, "MuberX namespace exists")
    -- 35 TOC files minus Core/Module.lua and MuberX.lua, which never declare.
    local count = 0
    for _ in pairs(NS.Modules) do count = count + 1 end
    T.eq(count, 33)
    for _, name in ipairs({
        "Core.Constants", "Core.Theme", "Core.Layout", "Core.Util", "Core.Mesh.Channel", "Core.Protocol", "Core.Database",
        "Core.Mesh.Transport", "Core.Mesh.Presence", "Core.Mesh.Discovery",
        "Core.Mesh.NotFound", "Core.Mesh.Bootstrap", "Core.Mesh.Beacons",
        "Core.Mesh.VersionCheck", "Core.Mesh.Inbox", "Core.Mesh.Diagnostics",
        "Services.PortalServices", "Services.Sounds", "Services.Bookings",
        "UI.Widgets", "UI.MainFrame", "UI.DriverRows", "UI.RequestRidePanel", "UI.RequestRideTab", "UI.FavoritesTab",
        "UI.OfferRidesTab", "UI.OfferRequests", "UI.StatisticsTab", "UI.SettingsTab", "UI.MinimapButton",
        "Core.Commands",
    }) do
        T.ok(NS.Modules[name], "module registered: " .. name)
    end
    T.clean(world)
end)

T.test("MuberXDB initialized with defaults on ADDON_LOADED", function()
    local world = T.newWorld()
    local client = world:addClient("Alice")
    T.settle(world)
    local db = client.env.MuberXDB
    T.ok(type(db) == "table", "MuberXDB is a table")
    T.eq(db.schemaVersion, 2)
    T.eq(db.online, false)
    T.eq(db.free, false)
    T.eq(db.defaultPrice, 1)
    T.eq(db.network.enabled, true)
    T.ok(type(db.network.peers) == "table", "network.peers table")
    T.ok(client.env.MuberX.State.initialized, "State.initialized set")
    T.clean(world)
end)

T.test("module registry rejects duplicates and bad dependencies", function()
    local world = T.newWorld()
    local client = world:addClient("Alice")
    local NS = client.env.MuberX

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
    local NS = client.env.MuberX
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
    T.eq(client.env.SLASH_MUBERX1, "/muberx")
    T.eq(client.env.SLASH_MUBERX2, "/mx")
    T.ok(type(client.env.SlashCmdList.MUBERX) == "function", "SlashCmdList.MUBERX is a function")
    T.clean(world)
end)

T.test("the WHO Mage search module is removed", function()
    -- WHO discovery is gone: the module file is no longer in the TOC, so it
    -- never registers. MuberX finds Mages through MuberXMesh and known contacts
    -- only. Saved WHO candidates are left to expire on their own (no migration).
    local world = T.newWorld()
    local client = world:addClient("Alice")
    local NS = client.env.MuberX
    T.ok(NS.Modules["Core.WhoDiscovery"] == nil, "Core.WhoDiscovery module is not registered")
    T.ok(NS.WhoDiscovery == nil, "NS.WhoDiscovery is not exposed")
    T.clean(world)
end)