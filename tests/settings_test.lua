-- Settings-tab behavior tests (MUB-68/69): the request chime, the
-- auto-join switch, the minimap switch and the auto-invite on accept.
-- Everything runs through the module boundary or the widget scripts.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 } -- Portal: SW, IF, DN

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

-- ---------------------------------------------------------------------------
-- MUB-69: the auto-invite rides with the accept.

T.test("MUB-69: accepting a request invites the requester", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)

    T.ok(mage.env.Muber.Services.SetOnline(true))
    T.settle(world)
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)

    -- Accept: the invite carries the requester's full name.
    T.ok(mage.env.Muber.Services.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(#mage.invites, 1, "the accept invited once")
    T.eq(mage.invites[1], "Test B", "the invite names the requester")

    -- Decline sends no invite.
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "IF"))
    T.settle(world)
    T.ok(mage.env.Muber.Services.ReplyToRequest(1, false))
    T.settle(world)
    T.eq(#mage.invites, 1, "the decline invited nobody")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- MUB-68: the request chime.

T.test("MUB-68: a new request chimes for the driver and the switch silences it", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)

    T.ok(mage.env.Muber.Services.SetOnline(true))
    T.settle(world)
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)

    -- The default setting is on: the new request played the invite chime.
    T.eq(mage.sounds and mage.sounds[1], mage.env.SOUNDKIT.IG_PLAYER_INVITE,
        "the request chime played")

    -- Switch off: the next request stays silent.
    mage.env.MuberDB.settings.requestSound = false
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "IF"))
    T.settle(world)
    T.eq(#mage.sounds, 1, "no chime while the switch is off")
    T.clean(world)
end)

T.test("MUB-68: the chime never plays for a non-mage", function()
    local world = T.newWorld()
    local warrior = world:addClient("W", { class = "Warrior" })
    T.settle(world)
    T.eq(warrior.env.Muber.Services.PlayRequestSound(), false,
        "PlayRequestSound refuses for a non-mage")
    T.eq(warrior.sounds, nil, "no sound was played")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- MUB-68: the auto-join switch.

T.test("MUB-68: the auto-join switch gates the automatic joins, manual connect still works", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { settings = { autoJoin = false } } })
    T.settle(world)

    -- Login ran, but with the switch off nothing joined MuberNet.
    local joined = false
    for _, entry in ipairs(client.channelList) do
        if entry[2] == "MuberNet" then joined = true end
    end
    T.eq(joined, false, "no automatic join with the switch off")
    T.ok(not client.env.Muber.Transport.joined, "Transport reports not joined")

    -- The manual connect still joins.
    T.ok(client.env.Muber.Transport.Reconnect(), "the manual connect joins")
    joined = false
    for _, entry in ipairs(client.channelList) do
        if entry[2] == "MuberNet" then joined = true end
    end
    T.eq(joined, true, "the channel is joined after the manual connect")
    T.clean(world)
end)

T.test("MUB-68: the default client auto-joins MuberNet on login", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local joined = false
    for _, entry in ipairs(client.channelList) do
        if entry[2] == "MuberNet" then joined = true end
    end
    T.eq(joined, true, "the default settings join MuberNet at login")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- MUB-68: the minimap switch.

T.test("MUB-68: the minimap switch hides and shows the button", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { settings = { showMinimap = false } } })
    T.settle(world)

    -- The switch was off at login: no button was created at all.
    T.eq(client.env.Muber.MinimapButton.button, nil, "no button with the switch off")

    -- Toggling the switch on creates and shows it.
    client.env.MuberDB.settings.showMinimap = true
    client.env.Muber.MinimapButton:UpdateVisibility()
    T.ok(client.env.Muber.MinimapButton.button, "the button appears when switched on")
    T.eq(client.env.Muber.MinimapButton.button.shown, true, "the button is shown")

    -- Toggling off hides it again without destroying the frame.
    client.env.MuberDB.settings.showMinimap = false
    client.env.Muber.MinimapButton:UpdateVisibility()
    T.ok(client.env.Muber.MinimapButton.button, "the button frame survives hiding")
    T.eq(client.env.Muber.MinimapButton.button.shown, false, "the button hides when switched off")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- MUB-68: settings persistence and sanitization.

T.test("MUB-68: settings default on and keep an explicit off", function()
    local world = T.newWorld()
    local fresh = world:addClient("Fresh")
    T.settle(world)
    local settings = fresh.env.MuberDB.settings
    T.eq(settings.requestSound, true, "requestSound defaults on")
    T.eq(settings.autoJoin, true, "autoJoin defaults on")
    T.eq(settings.showMinimap, true, "showMinimap defaults on")
    T.clean(world)

    local world2 = T.newWorld()
    local saved = world2:addClient("Saved", { db = { settings = { autoJoin = false } } })
    T.settle(world2)
    local settings2 = saved.env.MuberDB.settings
    T.eq(settings2.autoJoin, false, "an explicit off survives Initialize")
    T.eq(settings2.requestSound, true, "a missing switch falls back to on")
    T.eq(settings2.showMinimap, true, "a missing switch falls back to on")
    T.clean(world2)
end)

-- ---------------------------------------------------------------------------
-- MUB-68: the Settings tab itself.

T.test("MUB-68: the Settings tab carries the three switches", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)

    T.eq(ui.tabOrder[5], "settings", "the settings tab sits last")
    ui:SelectTab("settings")
    T.eq(ui.activeTab, "settings", "the settings tab selects")

    -- The three checkboxes exist and mirror the saved state.
    T.ok(ui.requestSoundCheck, "the request-sound checkbox exists for a mage")
    T.eq(ui.requestSoundCheck.checked, true, "the sound check mirrors the saved on state")
    T.eq(ui.autoJoinCheck.checked, true, "the auto-join check mirrors the saved on state")
    T.eq(ui.showMinimapCheck.checked, true, "the minimap check mirrors the saved on state")

    -- Clicking a check writes the setting and applies it.
    ui.showMinimapCheck:GetScript("OnClick")(ui.showMinimapCheck)
    T.eq(client.env.MuberDB.settings.showMinimap, false, "the click persisted the off state")
    T.eq(client.env.Muber.MinimapButton.button.shown, false, "the click hid the minimap button")
    ui.showMinimapCheck:GetScript("OnClick")(ui.showMinimapCheck)
    T.eq(client.env.MuberDB.settings.showMinimap, true, "the second click persisted the on state")
    T.eq(client.env.Muber.MinimapButton.button.shown, true, "the button shows again")

    ui.autoJoinCheck:GetScript("OnClick")(ui.autoJoinCheck)
    T.eq(client.env.MuberDB.settings.autoJoin, false, "the auto-join click persisted")
    T.clean(world)
end)

T.test("MUB-68: the request-sound row is not built for a non-mage", function()
    local world = T.newWorld()
    local client = world:addClient("W", { class = "Warrior" })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("settings")
    T.eq(ui.requestSoundCheck, nil, "no sound row, no reserved space")
    T.ok(ui.autoJoinCheck, "the auto-join row still exists")
    T.ok(ui.showMinimapCheck, "the minimap row still exists")
    T.clean(world)
end)