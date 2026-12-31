-- Slash command dispatch tests.
local T = ...

local function textsContaining(world, needle)
    local found = {}
    for _, text in ipairs(world:visibleTexts()) do
        if text:find(needle, 1, true) then found[#found + 1] = text end
    end
    return found
end

T.test("/muberx with no argument opens the window", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    client.env.SlashCmdList.MUBERX("")
    local ui = client.env.MuberX.Modules["UI.MainFrame"]
    T.ok(ui.frame and ui.frame.shown, "main frame shown")
    T.clean(world)
end)

T.test("/muberx help prints usage", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    client.env.SlashCmdList.MUBERX("help")
    T.ok(#textsContaining(world, "/muberx") > 0, "help output mentions /muberx")
    T.ok(#textsContaining(world, "Stormwind") > 0, "help lists destinations")
    T.clean(world)
end)

T.test("/muberx status reports service and network state", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    client.env.SlashCmdList.MUBERX("status")
    T.ok(#textsContaining(world, "Portal service: NOT OFFERING") > 0, "status reports offline service")
    T.clean(world)
end)

T.test("/muberx price sets default and per-destination prices", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    client.env.SlashCmdList.MUBERX("price 5")
    T.eq(client.env.MuberXDB.defaultPrice, 5)

    client.env.SlashCmdList.MUBERX("price stormwind 3")
    T.eq(client.env.MuberXDB.prices.SW, 3)

    client.env.SlashCmdList.MUBERX("price 0.50")
    T.eq(client.env.MuberXDB.defaultPrice, 0.5, "decimal default price accepted")

    client.env.SlashCmdList.MUBERX("price stormwind 1.25")
    T.eq(client.env.MuberXDB.prices.SW, 1.25, "decimal per-destination price accepted")

    client.env.SlashCmdList.MUBERX("price nowhere 3")
    T.ok(#textsContaining(world, "Unknown portal destination") > 0, "unknown destination reported")
    T.clean(world)
end)

T.test("/muberx free and paid toggle the free flag", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    client.env.SlashCmdList.MUBERX("free")
    T.eq(client.env.MuberXDB.free, true)
    client.env.SlashCmdList.MUBERX("paid")
    T.eq(client.env.MuberXDB.free, false)
    T.clean(world)
end)

T.test("/muberx dest toggles learned portals", function()
    local world = T.newWorld()
    local learner = world:addClient("Learner", { spells = { 11419 } }) -- Portal: Darnassus
    local novice = world:addClient("Novice")
    T.settle(world)

    -- Learned faction portals are auto-enabled at login, so the first toggle
    -- turns Darnassus off and the second turns it back on.
    T.eq(learner.env.MuberXDB.destinations.DN, true)
    learner.env.SlashCmdList.MUBERX("dest darnassus")
    T.eq(learner.env.MuberXDB.destinations.DN, false)
    learner.env.SlashCmdList.MUBERX("dest darnassus")
    T.eq(learner.env.MuberXDB.destinations.DN, true)

    novice.env.SlashCmdList.MUBERX("dest darnassus")
    T.eq(novice.env.MuberXDB.destinations.DN, nil)
    T.ok(#textsContaining(world, "You haven't learned") > 0, "unlearned portal reported")

    novice.env.SlashCmdList.MUBERX("dest orgrimmar")
    T.ok(#textsContaining(world, "not available to your faction") > 0, "wrong-faction portal reported")
    T.clean(world)
end)

T.test("unknown commands fall back to help", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    client.env.SlashCmdList.MUBERX("bogus command")
    T.ok(#textsContaining(world, "/muberx") > 0, "help shown for unknown command")
    T.clean(world)
end)

T.test("/muberx debug prints the installed version and presence state", function()
    -- Bug reports need the version the player is running and the
    -- presence state; both must be in the report itself, not only
    -- in Settings or /muberx status.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    client.env.SlashCmdList.MUBERX("debug")
    local versionLines = textsContaining(world, "MuberX version:")
    T.ok(#versionLines == 1, "debug prints one version line")
    T.ok(versionLines[1]:find(client.env.MuberX.Constants.Version, 1, true), "the version line carries the installed version")
    T.ok(versionLines[1]:find(client.env.MuberX.Constants.ProtocolVersion, 1, true), "the version line carries the protocol version")
    local presenceLines = textsContaining(world, "presence")
    T.ok(#presenceLines >= 1, "debug prints the presence state")
    T.ok(#textsContaining(world, "Valid incoming MuberX packets") == 1, "debug prints the valid-packet count")
    T.ok(#textsContaining(world, "Network channel:") == 0, "no duplicate network-channel line beside Transport diagnostics")
    T.clean(world)
end)

T.test("/muberx debug appends the active driver count to the count rows", function()
    -- The driver count the status bubble used to carry (active
    -- listings) belongs in the network diagnostics rows, appended to
    -- the existing count rows, not as a new row.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.MuberX
    NS.State.listings = {
        testa = { name = "Test A", zone = "Stormwind City", prices = { SW = 5 }, seen = NS.Util.Now() },
        testb = { name = "Test B", zone = "Stormwind City", prices = { SW = 3 }, seen = NS.Util.Now() },
    }
    client.env.SlashCmdList.MUBERX("debug")
    local presence = textsContaining(world, "Presence:")
    T.eq(#presence, 1, "one Presence row")
    T.ok(presence[1]:find("2 driver(s)", 1, true), "Presence row carries the driver count: " .. presence[1])
    local discovery = textsContaining(world, "Automatic discovery:")
    T.eq(#discovery, 1, "one Automatic discovery row")
    T.ok(discovery[1]:find("2 driver listing(s)", 1, true),
        "Automatic discovery row carries the driver count: " .. discovery[1])
    T.clean(world)
end)

T.test("/muberx debug shows the region next to the realm identity", function()
    -- Forever has no realm: the identity line must say so and carry the
    -- region (GetCurrentRegionName) instead of a surname-as-realm value.
    local world = T.newWorld()
    local client = world:addClient("SplitDbg", { playerName = "Tinks Ashbourne", nameSplit = true, region = "EU" })
    T.settle(world)
    client.env.SlashCmdList.MUBERX("debug")
    local lines = textsContaining(world, "Realm identity:")
    T.ok(#lines == 1, "debug prints the realm identity line")
    T.ok(lines[1]:find("region: EU", 1, true), "the line carries the region")
    T.ok(lines[1]:find("hidden by client", 1, true), "Forever has no realm to show")
    T.clean(world)
end)