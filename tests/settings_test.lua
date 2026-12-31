-- Settings-tab behavior tests (/69): the request chime, the
-- auto-join switch, the minimap switch and the auto-invite on accept.
-- Everything runs through the module boundary or the widget scripts.

local T, H = ...


-- ---------------------------------------------------------------------------
-- the auto-invite rides with the accept.

T.test("accepting a request invites the requester", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)

    T.ok(driver.env.MuberX.Services.SetOnline(true))
    T.settle(world)
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"))
    T.settle(world)

    -- Accept: the invite carries the requester's full name.
    T.ok(driver.env.MuberX.Services.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(#driver.invites, 1, "the accept invited once")
    T.eq(driver.invites[1], "Test B", "the invite names the requester")

    -- Decline sends no invite.
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "IF"))
    T.settle(world)
    T.ok(driver.env.MuberX.Services.ReplyToRequest(1, false))
    T.settle(world)
    T.eq(#driver.invites, 1, "the decline invited nobody")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- the request chime.

T.test("accepting a request plays no chime for the driver", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)

    T.ok(driver.env.MuberX.Services.SetOnline(true))
    T.settle(world)
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.ok(driver.sounds and #driver.sounds >= 1, "the request chime played")

    -- The driver's own accept is silent: only the incoming request
    -- chimes for the driver (the rider hears the response chime).
    driver.sounds = {}
    T.ok(driver.env.MuberX.Services.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(#driver.sounds, 0, "the accept played no sound")
    T.eq(driver.env.MuberX.Services.PlayAcceptSound, nil, "no accept-sound entry point")
    T.clean(world)
end)

T.test("a new request chimes for the driver and the switch silences it", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)

    T.ok(driver.env.MuberX.Services.SetOnline(true))
    T.settle(world)
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"))
    T.settle(world)

    -- The default setting is on: the new request played the invite chime.
    T.eq(driver.sounds and driver.sounds[1], driver.env.SOUNDKIT.IG_PLAYER_INVITE,
        "the request chime played")

    -- Switch off: the next request stays silent.
    driver.env.MuberXDB.settings.requestSound = false
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "IF"))
    T.settle(world)
    T.eq(#driver.sounds, 1, "no chime while the switch is off")
    T.clean(world)
end)

T.test("the saved kit chimes and an unknown kit falls back to the default", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    T.ok(driver.env.MuberX.Services.SetOnline(true))
    T.settle(world)

    -- The picked kit chimes instead of the default invite.
    driver.env.MuberXDB.settings.requestSoundKit = "READY_CHECK"
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(driver.sounds[#driver.sounds], driver.env.SOUNDKIT.READY_CHECK,
        "the picked kit chimes for the new request")

    -- A kit missing from the client (or a corrupt choice) falls back to the
    -- default invite chime rather than silencing the request.
    driver.env.MuberXDB.settings.requestSoundKit = "NOT_A_KIT"
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "IF"))
    T.settle(world)
    T.eq(driver.sounds[#driver.sounds], driver.env.SOUNDKIT.IG_PLAYER_INVITE,
        "an unknown kit falls back to the default invite chime")
    T.clean(world)
end)

T.test("the Play audition ignores the switch and the non-driver refusal holds", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)

    -- The audition plays even with the request sound switched off: hearing
    -- a candidate is how the player chooses it.
    driver.env.MuberXDB.settings.requestSound = false
    T.ok(driver.env.MuberX.Services.PlaySoundTest("MAP_PING"),
        "the audition plays with the switch off")
    T.eq(driver.sounds[#driver.sounds], driver.env.SOUNDKIT.MAP_PING,
        "the auditioned kit played")

    -- With no explicit kit the audition plays the resolved saved kit.
    T.ok(driver.env.MuberX.Services.PlaySoundTest(),
        "the audition plays the saved kit")
    T.eq(driver.sounds[#driver.sounds], driver.env.SOUNDKIT.IG_PLAYER_INVITE,
        "the saved default kit played")

    -- The non-driver refusals cover the audition too.
    local warrior = world:addClient("W", { class = "Warrior" })
    T.settle(world)
    T.eq(warrior.env.MuberX.Services.PlayRequestSound(), false,
        "PlayRequestSound refuses for a non-driver")
    T.eq(warrior.env.MuberX.Services.PlaySoundTest("READY_CHECK"), false,
        "PlaySoundTest refuses for a non-driver")
    T.eq(warrior.sounds, nil, "no sound was played")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- the auto-join switch.

T.test("the auto-join switch gates the automatic joins, manual connect still works", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { settings = { autoJoin = false } } })
    T.settle(world)

    -- Login ran, but with the switch off nothing joined MuberXMesh.
    local joined = false
    for _, entry in ipairs(client.channelList) do
        if entry[2] == "MuberXMesh" then joined = true end
    end
    T.eq(joined, false, "no automatic join with the switch off")
    T.ok(not client.env.MuberX.Transport.joined, "Transport reports not joined")

    -- The manual connect still joins.
    T.ok(client.env.MuberX.Mesh.Channel.Reconnect(), "the manual connect joins")
    joined = false
    for _, entry in ipairs(client.channelList) do
        if entry[2] == "MuberXMesh" then joined = true end
    end
    T.eq(joined, true, "the channel is joined after the manual connect")
    T.clean(world)
end)

T.test("the default client auto-joins MuberXMesh on login", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local joined = false
    for _, entry in ipairs(client.channelList) do
        if entry[2] == "MuberXMesh" then joined = true end
    end
    T.eq(joined, true, "the default settings join MuberXMesh at login")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- the minimap switch.

T.test("the minimap switch hides and shows the button", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { settings = { showMinimap = false } } })
    T.settle(world)

    -- The switch was off at login: no button was created at all.
    T.eq(client.env.MuberX.MinimapButton.button, nil, "no button with the switch off")

    -- Toggling the switch on creates and shows it.
    client.env.MuberXDB.settings.showMinimap = true
    client.env.MuberX.MinimapButton:UpdateVisibility()
    T.ok(client.env.MuberX.MinimapButton.button, "the button appears when switched on")
    T.eq(client.env.MuberX.MinimapButton.button.shown, true, "the button is shown")

    -- Toggling off hides it again without destroying the frame.
    client.env.MuberXDB.settings.showMinimap = false
    client.env.MuberX.MinimapButton:UpdateVisibility()
    T.ok(client.env.MuberX.MinimapButton.button, "the button frame survives hiding")
    T.eq(client.env.MuberX.MinimapButton.button.shown, false, "the button hides when switched off")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- settings persistence and sanitization.

T.test("settings default on and keep an explicit off", function()
    local world = T.newWorld()
    local fresh = world:addClient("Fresh")
    T.settle(world)
    local settings = fresh.env.MuberXDB.settings
    T.eq(settings.requestSound, true, "requestSound defaults on")
    T.eq(settings.autoJoin, true, "autoJoin defaults on")
    T.eq(settings.showMinimap, true, "showMinimap defaults on")
    T.eq(settings.requestSoundKit, "IG_PLAYER_INVITE",
        "requestSoundKit defaults to the invite chime")
    T.clean(world)

    local world2 = T.newWorld()
    local saved = world2:addClient("Saved", { db = { settings = { autoJoin = false } } })
    T.settle(world2)
    local settings2 = saved.env.MuberXDB.settings
    T.eq(settings2.autoJoin, false, "an explicit off survives Initialize")
    T.eq(settings2.requestSound, true, "a missing switch falls back to on")
    T.eq(settings2.showMinimap, true, "a missing switch falls back to on")
    T.eq(settings2.requestSoundKit, "IG_PLAYER_INVITE",
        "a missing kit falls back to the default")
    T.clean(world2)

    -- A saved kit survives Initialize only when it is one of the grounded
    -- Constants.RequestSounds kits; a corrupt or unknown choice falls back
    -- to the default so a bad save can never silence the request chime.
    local world3 = T.newWorld()
    local kit = world3:addClient("Kit", { db = { settings = { requestSoundKit = "MAP_PING" } } })
    T.settle(world3)
    T.eq(kit.env.MuberXDB.settings.requestSoundKit, "MAP_PING",
        "a grounded kit survives Initialize")

    local world4 = T.newWorld()
    local corrupt = world4:addClient("Corrupt", { db = { settings = { requestSoundKit = "NOT_A_KIT" } } })
    T.settle(world4)
    T.eq(corrupt.env.MuberXDB.settings.requestSoundKit, "IG_PLAYER_INVITE",
        "an unknown kit falls back to the default")

    local world5 = T.newWorld()
    local nonString = world5:addClient("NonString", { db = { settings = { requestSoundKit = 42 } } })
    T.settle(world5)
    T.eq(nonString.env.MuberXDB.settings.requestSoundKit, "IG_PLAYER_INVITE",
        "a non-string kit falls back to the default")
    T.clean(world3)
    T.clean(world4)
    T.clean(world5)
end)

-- ---------------------------------------------------------------------------
-- the curated request-sound list. The chime pool is the
-- vanilla-to-Cata notification family: nothing from later expansions, no
-- pure menu or click sounds, alphabetical by label.

T.test("the sound list is the curated era-appropriate notification set", function()
    local world = T.newWorld()
    local client = world:addClient("A")
    T.settle(world)
    local kits = client.env.MuberX.Constants.RequestSounds

    -- The exact curated list, in alphabetical popup order.
    local expected = {
        "ALARM_CLOCK_WARNING_1", "ALARM_CLOCK_WARNING_2",
        "ALARM_CLOCK_WARNING_3", "RAID_BOSS_EMOTE_WARNING",
        "UI_RAID_BOSS_WHISPER_WARNING", "JEWEL_CRAFTING_FINALIZE",
        "FISHING_REEL_IN", "MAP_PING", "IG_CHAT_SCROLL_DOWN",
        "IG_PLAYER_INVITE", "PVP_ENTER_QUEUE", "IG_PVP_UPDATE",
        "IG_QUEST_LOG_ABANDON_QUEST", "IG_QUEST_LIST_COMPLETE",
        "PVP_THROUGH_QUEUE", "RAID_WARNING", "READY_CHECK",
        "ITEM_REPAIR", "LFG_ROLE_CHECK", "TELL_MESSAGE",
    }
    -- Labels are strictly increasing, so a new kit added out of
    -- order fails here until it is filed alphabetically.
    for i = 2, #kits do
        T.ok(kits[i - 1].label < kits[i].label, "sound labels are alphabetical: " .. kits[i - 1].label .. " < " .. kits[i].label)
    end
    T.eq(#kits, #expected, "the list carries exactly the curated kits")
    for i, kit in ipairs(expected) do
        T.eq(kits[i].kit, kit, "kit " .. i .. " is " .. kit)
    end

    -- Later-expansion kits stay out of the pool.
    local dropped = {
        "LFG_REWARDS", "QUEST_SESSION_READY_CHECK",
        "QUEST_SESSION_INDIVIDUAL_ACCEPT", "QUEST_SESSION_ACTIVATE",
        "UI_RAID_BOSS_DEFEATED", "UI_PERSONAL_LOOT_BANNER",
        "UI_EPICLOOT_TOAST", "UI_LEGENDARY_LOOT_TOAST",
        "UI_WARFORGED_ITEM_LOOT_TOAST", "UI_RAID_LOOT_TOAST_LESSER_ITEM_WON",
        "UI_PROFESSIONS_NEW_RECIPE_LEARNED_TOAST", "UI_WORLDQUEST_COMPLETE",
        "UI_SCENARIO_ENDING", "UI_DIG_SITE_COMPLETION_TOAST",
        "UI_GARRISON_TOAST_BUILDING_COMPLETE",
        "UI_GARRISON_TOAST_MISSION_COMPLETE",
        "UI_GARRISON_TOAST_FOLLOWER_GAINED",
        "UI_ORDERHALL_TALENT_READY_TOAST", "UI_NEED_ROLL_ONE_HUNDRED",
        "UI_COUNTDOWN_FINISHED",
    }
    local present = {}
    for _, entry in ipairs(kits) do present[entry.kit] = true end
    for _, kit in ipairs(dropped) do
        T.ok(not present[kit], "the dropped kit is absent: " .. kit)
    end

    -- The default remains in the list, in its alphabetical position.
    T.eq(client.env.MuberX.Constants.DefaultRequestSoundKit, "IG_PLAYER_INVITE",
        "the default kit is the party invite")
    T.ok(present["IG_PLAYER_INVITE"], "the default kit is in the popup list")
    T.clean(world)
end)

T.test("the picker defaults are unchanged by alphabetical ordering", function()
    local world = T.newWorld()
    local client = world:addClient("A")
    T.settle(world)
    local settings = client.env.MuberXDB.settings
    T.eq(settings.theme, "Default", "theme defaults to Default")
    T.eq(settings.appearance, "Classic", "appearance defaults to Classic")
    T.eq(client.env.MuberX.Appearance.Current(), "Classic", "Appearance.Current defaults to Classic")
    T.eq(client.env.MuberX.Appearance.ClassicBackground(), "Rock", "frame background defaults to Rock")
    T.eq(settings.requestSoundKit, "IG_PLAYER_INVITE", "request sound defaults to Party Invite")
    T.eq(settings.acceptSoundKit, "IG_QUEST_LIST_COMPLETE", "accept sound defaults to Quest Complete")
    T.eq(settings.declineSoundKit, "IG_QUEST_LOG_ABANDON_QUEST", "decline sound defaults to Quest Abandoned")
    T.eq(client.env.MuberX.Services.ResolveRequestSoundKit(), "IG_PLAYER_INVITE", "request resolver defaults to Party Invite")
    T.eq(client.env.MuberX.Services.ResolveAcceptSoundKit(), "IG_QUEST_LIST_COMPLETE", "accept resolver defaults to Quest Complete")
    T.eq(client.env.MuberX.Services.ResolveDeclineSoundKit(), "IG_QUEST_LOG_ABANDON_QUEST", "decline resolver defaults to Quest Abandoned")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- the Settings tab itself.

T.test("the Settings tab carries the three switches", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)

    T.eq(ui.tabOrder[5], "settings", "the settings tab sits last")
    ui:SelectTab("settings")
    T.eq(ui.activeTab, "settings", "the settings tab selects")

    -- The three checkboxes exist and mirror the saved state.
    T.ok(ui.requestSoundCheck, "the request-sound checkbox exists for a driver")
    T.eq(ui.requestSoundCheck.checked, true, "the sound check mirrors the saved on state")
    T.eq(ui.autoJoinCheck.checked, true, "the auto-join check mirrors the saved on state")
    T.eq(ui.showMinimapCheck.checked, true, "the minimap check mirrors the saved on state")

    -- Clicking a check writes the setting and applies it.
    ui.showMinimapCheck:GetScript("OnClick")(ui.showMinimapCheck)
    T.eq(client.env.MuberXDB.settings.showMinimap, false, "the click persisted the off state")
    T.eq(client.env.MuberX.MinimapButton.button.shown, false, "the click hid the minimap button")
    ui.showMinimapCheck:GetScript("OnClick")(ui.showMinimapCheck)
    T.eq(client.env.MuberXDB.settings.showMinimap, true, "the second click persisted the on state")
    T.eq(client.env.MuberX.MinimapButton.button.shown, true, "the button shows again")

    ui.autoJoinCheck:GetScript("OnClick")(ui.autoJoinCheck)
    T.eq(client.env.MuberXDB.settings.autoJoin, false, "the auto-join click persisted")
    T.clean(world)
end)

T.test("the sound picker offers the kit menu, the popup and the Play audition", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("settings")

    -- The picker row: the native menu button reads the saved kit's label
    -- and Play auditions the saved kit.
    T.ok(ui.soundMenuButton, "the sound menu button exists for a driver")
    T.eq(ui.soundMenuButton.template, "WowStyle1DropdownTemplate",
        "the sound button uses the native template")
    T.eq(ui.soundMenuButton.text, "Party Invite",
        "the menu button reads the default kit's label")
    T.ok(ui.soundPlayButton, "the Play audition button exists")

    -- The radio menu carries every grounded kit, in Constants order.
    local kits = client.env.MuberX.Constants.RequestSounds
    T.ok(ui.soundDropdown.button.menuRegistered, "the kit radio menu registered")
    T.eq(#ui.soundDropdown.button.menuEntries, #kits, "the menu lists every grounded kit")
    T.eq(ui.soundDropdown.button.menuEntries[1][1], "Alarm 1", "the first entry is the alphabetically first kit")
    T.eq(ui.soundDropdown.button.menuIsSelected("IG_PLAYER_INVITE"), true, "the saved kit is selected")

    -- Picking an entry persists it, auditions it and moves the button
    -- label; the Menu manager closes the menu on the pick.
    ui.soundDropdown:select("READY_CHECK")
    T.eq(client.env.MuberXDB.settings.requestSoundKit, "READY_CHECK",
        "the pick persisted the kit")
    T.eq(client.sounds[#client.sounds], client.env.SOUNDKIT.READY_CHECK,
        "the pick auditioned the picked kit")
    T.eq(ui.soundMenuButton.text, "Ready Check",
        "the menu button reads the new kit")

    -- The Play button auditions the saved kit even with the switch off.
    client.sounds = {}
    client.env.MuberXDB.settings.requestSound = false
    ui.soundPlayButton:GetScript("OnClick")(ui.soundPlayButton)
    T.eq(#client.sounds, 1, "Play auditioned exactly one kit")
    T.eq(client.sounds[1], client.env.SOUNDKIT.READY_CHECK,
        "Play played the saved kit")
    T.clean(world)
end)

T.test("the request-sound row is not built for a non-driver", function()
    local world = T.newWorld()
    local client = world:addClient("W", { class = "Warrior" })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("settings")
    T.eq(ui.requestSoundCheck, nil, "no sound row, no reserved space")
    T.eq(ui.soundMenuButton, nil, "no sound picker for a non-driver")
    T.eq(ui.soundPlayButton, nil, "no Play button for a non-driver")
    T.eq(ui.soundDropdown, nil, "no sound dropdown for a non-driver")
    T.ok(ui.autoJoinCheck, "the auto-join row still exists")
    T.ok(ui.showMinimapCheck, "the minimap row still exists")
    T.clean(world)
end)
T.test("F8: Settings carries gold section headers at the normal row pitch", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("settings")
    local headers = ui.settingsSectionHeaders
    T.eq(headers.Network.text, "Network", "the Network section heads the connection controls")
    T.eq(headers.Behavior.text, "Behavior", "the Behavior section heads the switches")
    T.eq(headers.Appearance.text, "Appearance", "the Appearance section heads the theme picker")
    T.eq(headers.Diagnostics.text, "Diagnostics", "the Diagnostics section heads the test buttons")
    T.eq(headers.Network.textColor[1], 1, "section headers wear the selection gold")
    T.eq(headers.Network.textColor[2], 0.82, "section headers keep the gold green")
    -- The popup draws at FULLSCREEN_DIALOG strata and closes on
    -- click-away, so the next row keeps the normal 28px pitch. The
    -- response rows sit between the request picker and auto-join.
    T.eq(ui.autoJoinCheck.points[1][5], ui.connectButton.points[1][5] - 32,
        "the auto-join row follows the Connect button, 8px below its 24px height")
    T.eq(headers.Diagnostics.points[1][5], ui.themeButtonY - 36,
        "the Diagnostics heading sits one section gap below the Theme row")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- Response alerts: the accept/decline chime controls, for every class.

T.test("the response-sound row and both kit pickers exist for a non-driver", function()
    local world = T.newWorld()
    local client = world:addClient("W", { class = "Warrior" })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("settings")

    T.ok(ui.responseSoundCheck, "the response-sound checkbox exists for a rider")
    T.eq(ui.responseSoundCheck.checked, true, "the response check mirrors the saved on state")
    T.ok(ui.acceptSoundMenuButton, "the accept picker exists for a rider")
    T.eq(ui.acceptSoundMenuButton.text, "Quest Complete",
        "the accept picker reads the quest-complete default")
    T.ok(ui.declineSoundMenuButton, "the decline picker exists for a rider")
    T.eq(ui.declineSoundMenuButton.text, "Quest Abandoned",
        "the decline picker reads the quest-failed default")
    T.ok(ui.acceptSoundPlayButton, "the accept Play button exists for a rider")
    T.ok(ui.declineSoundPlayButton, "the decline Play button exists for a rider")
    T.clean(world)
end)

T.test("the response pickers sit on indented subrows under the toggle", function()
    local world = T.newWorld()
    local client = world:addClient("W", { class = "Warrior" })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("settings")

    T.ok(ui.acceptSoundLabel, "the accept picker carries a label")
    T.eq(ui.acceptSoundLabel.text, "accepted:", "the accept subrow is labelled")
    T.eq(ui.acceptSoundLabel.points[1][1], "LEFT", "the accept label anchors LEFT")
    T.eq(ui.acceptSoundLabel.points[1][2], ui.acceptSoundMenuButton,
        "the accept label anchors to its menu button")
    T.eq(ui.acceptSoundLabel.points[1][5], 0, "the accept label rides the button's vertical center")
    T.ok(ui.declineSoundLabel, "the decline picker carries a label")
    T.eq(ui.declineSoundLabel.text, "declined:", "the decline subrow is labelled")
    T.eq(ui.declineSoundLabel.points[1][2], ui.declineSoundMenuButton,
        "the decline label anchors to its menu button")
    T.eq(ui.responseSoundCheck.points[1][5] - ui.acceptSoundMenuButton.points[1][5], 28,
        "the accept picker sits one row pitch below the toggle")
    T.eq(ui.acceptSoundMenuButton.points[1][5] - ui.declineSoundMenuButton.points[1][5], 28,
        "the decline picker sits one row pitch below the accept picker")
    T.eq(ui.declineSoundMenuButton.points[1][5] - ui.showMinimapCheck.points[1][5], 28,
        "the minimap switch follows the decline picker at one row pitch")
    T.clean(world)
end)

T.test("response kit picks persist and audition for a non-driver", function()
    local world = T.newWorld()
    local client = world:addClient("W", { class = "Warrior" })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("settings")

    ui.acceptSoundDropdown:select("READY_CHECK")
    T.eq(client.env.MuberXDB.settings.acceptSoundKit, "READY_CHECK",
        "the accept pick persisted")
    T.eq(client.sounds[#client.sounds], client.env.SOUNDKIT.READY_CHECK,
        "the accept pick auditioned")

    ui.declineSoundDropdown:select("MAP_PING")
    T.eq(client.env.MuberXDB.settings.declineSoundKit, "MAP_PING",
        "the decline pick persisted")
    T.eq(client.sounds[#client.sounds], client.env.SOUNDKIT.MAP_PING,
        "the decline pick auditioned")

    -- Play auditions the saved kit even with the switch off.
    client.sounds = {}
    client.env.MuberXDB.settings.responseSound = false
    ui.acceptSoundPlayButton:GetScript("OnClick")(ui.acceptSoundPlayButton)
    T.eq(#client.sounds, 1, "accept Play auditioned exactly one kit")
    T.eq(client.sounds[1], client.env.SOUNDKIT.READY_CHECK,
        "accept Play played the saved kit")
    T.clean(world)
end)

T.test("the response-sound row exists for a driver alongside the request row", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("settings")

    T.ok(ui.requestSoundCheck, "the driver request row still exists")
    T.ok(ui.responseSoundCheck, "the response row exists for a driver too")
    T.eq(ui.acceptSoundMenuButton.text, "Quest Complete",
        "the accept picker defaults to quest complete for a driver")
    T.eq(ui.declineSoundMenuButton.text, "Quest Abandoned",
        "the decline picker defaults to quest failed for a driver")
    T.clean(world)
end)
