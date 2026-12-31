-- Rider accept/decline alerts: the response chime on A/N, its
-- settings, and the minimap badge state. Two-client flows run
-- through the module boundary, like the settings tests.

local T, H = ...

local function driverAndRider(world, riderOpts)
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B", riderOpts)
    T.settle(world)
    T.ok(driver.env.MuberX.Services.SetOnline(true))
    T.settle(world)
    return driver, rider
end

local function requestAndAnswer(world, driver, rider, portalCode, accept)
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", portalCode))
    T.settle(world)
    rider.sounds = {}
    T.ok(driver.env.MuberX.Services.ReplyToRequest(1, accept))
    T.settle(world)
end

T.test("acceptance chimes the accept kit and decline the decline kit for the rider", function()
    local world = T.newWorld()
    local driver, rider = driverAndRider(world, {})

    requestAndAnswer(world, driver, rider, "SW", true)
    T.eq(#rider.sounds, 1, "acceptance played exactly one sound")
    T.eq(rider.sounds[1], rider.env.SOUNDKIT.IG_QUEST_LIST_COMPLETE,
        "acceptance played the quest-complete kit")

    requestAndAnswer(world, driver, rider, "IF", false)
    T.eq(#rider.sounds, 1, "decline played exactly one sound")
    T.eq(rider.sounds[1], rider.env.SOUNDKIT.IG_QUEST_LOG_ABANDON_QUEST,
        "decline played the quest-abandoned kit")
    T.clean(world)
end)

T.test("the response chime plays for a non-mage rider", function()
    local world = T.newWorld()
    local driver, rider = driverAndRider(world, { class = "Warrior" })

    requestAndAnswer(world, driver, rider, "SW", true)
    T.eq(rider.sounds[1], rider.env.SOUNDKIT.IG_QUEST_LIST_COMPLETE,
        "a warrior rider heard the acceptance")
    requestAndAnswer(world, driver, rider, "IF", false)
    T.eq(rider.sounds[1], rider.env.SOUNDKIT.IG_QUEST_LOG_ABANDON_QUEST,
        "a warrior rider heard the decline")
    T.clean(world)
end)

T.test("the response toggle silences both outcomes", function()
    local world = T.newWorld()
    local driver, rider = driverAndRider(world, {})
    rider.env.MuberXDB.settings.responseSound = false

    requestAndAnswer(world, driver, rider, "SW", true)
    T.eq(#rider.sounds, 0, "acceptance was silent with the toggle off")
    requestAndAnswer(world, driver, rider, "IF", false)
    T.eq(#rider.sounds, 0, "decline was silent with the toggle off")
    T.clean(world)
end)

T.test("picked accept and decline kits replace the defaults", function()
    local world = T.newWorld()
    local driver, rider = driverAndRider(world, {})
    rider.env.MuberXDB.settings.acceptSoundKit = "READY_CHECK"
    rider.env.MuberXDB.settings.declineSoundKit = "RAID_WARNING"

    requestAndAnswer(world, driver, rider, "SW", true)
    T.eq(rider.sounds[1], rider.env.SOUNDKIT.READY_CHECK,
        "acceptance played the picked kit")
    requestAndAnswer(world, driver, rider, "IF", false)
    T.eq(rider.sounds[1], rider.env.SOUNDKIT.RAID_WARNING,
        "decline played the picked kit")
    T.clean(world)
end)

T.test("a corrupt response kit falls back to the default", function()
    local world = T.newWorld()
    local driver, rider = driverAndRider(world, {})
    rider.env.MuberXDB.settings.declineSoundKit = "NOT_A_KIT"

    requestAndAnswer(world, driver, rider, "IF", false)
    T.eq(rider.sounds[1], rider.env.SOUNDKIT.IG_QUEST_LOG_ABANDON_QUEST,
        "an unknown decline kit fell back to the quest-abandoned default")
    T.clean(world)
end)

T.test("a reply matching no live record plays no chime", function()
    local world = T.newWorld()
    local driver, rider = driverAndRider(world, {})

    -- A second request answered twice: the first answer consumes the
    -- live record, so the stale duplicate must stay silent.
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.ok(driver.env.MuberX.Services.ReplyToRequest(1, true))
    T.settle(world)
    rider.sounds = {}
    -- Drive the stale reply through the inbox path directly: an A for
    -- a record that is no longer Pending must not chime.
    rider.env.MuberX.Services.HandleBookingMessage("Test A",
        { "A", rider.env.MuberX.Constants.ProtocolVersion, "SW" })
    T.eq(#rider.sounds, 0, "the stale acceptance played no sound")
    T.clean(world)
end)

T.test("the driver hears no chime on accepting or declining", function()
    local world = T.newWorld()
    local driver, rider = driverAndRider(world, {})

    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    driver.sounds = {}
    T.ok(driver.env.MuberX.Services.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(#driver.sounds, 0, "the accept played no driver chime")

    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "IF"))
    T.settle(world)
    driver.sounds = {}
    T.ok(driver.env.MuberX.Services.ReplyToRequest(1, false))
    T.settle(world)
    T.eq(#driver.sounds, 0, "the decline played no driver chime")
    T.clean(world)
end)

T.test("response settings default on with the quest kits", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    T.eq(client.env.MuberXDB.settings.responseSound, true,
        "responseSound defaults on")
    T.eq(client.env.MuberXDB.settings.acceptSoundKit, "IG_QUEST_LIST_COMPLETE",
        "acceptSoundKit defaults to quest complete")
    T.eq(client.env.MuberXDB.settings.declineSoundKit, "IG_QUEST_LOG_ABANDON_QUEST",
        "declineSoundKit defaults to the quest-abandoned kit")
    T.clean(world)
end)
