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

T.test("MUB-68: the saved kit chimes and an unknown kit falls back to the default", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)
    T.ok(mage.env.Muber.Services.SetOnline(true))
    T.settle(world)

    -- The picked kit chimes instead of the default invite.
    mage.env.MuberDB.settings.requestSoundKit = "READY_CHECK"
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(mage.sounds[#mage.sounds], mage.env.SOUNDKIT.READY_CHECK,
        "the picked kit chimes for the new request")

    -- A kit missing from the client (or a corrupt choice) falls back to the
    -- default invite chime rather than silencing the request.
    mage.env.MuberDB.settings.requestSoundKit = "NOT_A_KIT"
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "IF"))
    T.settle(world)
    T.eq(mage.sounds[#mage.sounds], mage.env.SOUNDKIT.IG_PLAYER_INVITE,
        "an unknown kit falls back to the default invite chime")
    T.clean(world)
end)

T.test("MUB-68: the Play audition ignores the switch and the non-mage refusal holds", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)

    -- The audition plays even with the request sound switched off: hearing
    -- a candidate is how the player chooses it.
    mage.env.MuberDB.settings.requestSound = false
    T.ok(mage.env.Muber.Services.PlaySoundTest("MAP_PING"),
        "the audition plays with the switch off")
    T.eq(mage.sounds[#mage.sounds], mage.env.SOUNDKIT.MAP_PING,
        "the auditioned kit played")

    -- With no explicit kit the audition plays the resolved saved kit.
    T.ok(mage.env.Muber.Services.PlaySoundTest(),
        "the audition plays the saved kit")
    T.eq(mage.sounds[#mage.sounds], mage.env.SOUNDKIT.IG_PLAYER_INVITE,
        "the saved default kit played")

    -- The non-mage refusals cover the audition too.
    local warrior = world:addClient("W", { class = "Warrior" })
    T.settle(world)
    T.eq(warrior.env.Muber.Services.PlayRequestSound(), false,
        "PlayRequestSound refuses for a non-mage")
    T.eq(warrior.env.Muber.Services.PlaySoundTest("READY_CHECK"), false,
        "PlaySoundTest refuses for a non-mage")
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
    T.eq(settings.requestSoundKit, "IG_PLAYER_INVITE",
        "requestSoundKit defaults to the invite chime")
    T.clean(world)

    local world2 = T.newWorld()
    local saved = world2:addClient("Saved", { db = { settings = { autoJoin = false } } })
    T.settle(world2)
    local settings2 = saved.env.MuberDB.settings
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
    T.eq(kit.env.MuberDB.settings.requestSoundKit, "MAP_PING",
        "a grounded kit survives Initialize")

    local world4 = T.newWorld()
    local corrupt = world4:addClient("Corrupt", { db = { settings = { requestSoundKit = "NOT_A_KIT" } } })
    T.settle(world4)
    T.eq(corrupt.env.MuberDB.settings.requestSoundKit, "IG_PLAYER_INVITE",
        "an unknown kit falls back to the default")

    local world5 = T.newWorld()
    local nonString = world5:addClient("NonString", { db = { settings = { requestSoundKit = 42 } } })
    T.settle(world5)
    T.eq(nonString.env.MuberDB.settings.requestSoundKit, "IG_PLAYER_INVITE",
        "a non-string kit falls back to the default")
    T.clean(world3)
    T.clean(world4)
    T.clean(world5)
end)

-- ---------------------------------------------------------------------------
-- MUB-68: the curated request-sound list. The chime pool is the
-- vanilla-to-Cata notification family: nothing from later expansions, no
-- pure menu or click sounds, default first.

T.test("MUB-68: the sound list is the curated era-appropriate notification set", function()
    local world = T.newWorld()
    local client = world:addClient("A")
    T.settle(world)
    local kits = client.env.Muber.Constants.RequestSounds

    -- The exact curated list, in popup order, default first.
    local expected = {
        "IG_PLAYER_INVITE", "READY_CHECK", "RAID_WARNING",
        "RAID_BOSS_EMOTE_WARNING", "UI_RAID_BOSS_WHISPER_WARNING",
        "TELL_MESSAGE", "IG_PVP_UPDATE", "PVP_ENTER_QUEUE",
        "PVP_THROUGH_QUEUE", "IG_QUEST_LIST_COMPLETE", "LFG_ROLE_CHECK",
        "ALARM_CLOCK_WARNING_1", "ALARM_CLOCK_WARNING_2",
        "ALARM_CLOCK_WARNING_3", "MAP_PING", "IG_CHAT_SCROLL_DOWN",
        "ITEM_REPAIR", "JEWEL_CRAFTING_FINALIZE", "FISHING_REEL_IN",
    }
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

    -- The default stays the first entry and remains in the list.
    T.eq(client.env.Muber.Constants.DefaultRequestSoundKit, "IG_PLAYER_INVITE",
        "the default kit is the party invite")
    T.eq(kits[1].kit, client.env.Muber.Constants.DefaultRequestSoundKit,
        "the default sits first in the popup order")
    T.clean(world)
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

T.test("MUB-68: the sound picker offers the kit menu, the popup and the Play audition", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("settings")

    -- The picker row: the menu button reads the saved kit's label, the Play
    -- button auditions it, and the popup starts hidden.
    T.ok(ui.soundMenuButton, "the sound menu button exists for a mage")
    T.eq(ui.soundMenuButton.text, "Party Invite",
        "the menu button reads the default kit's label")
    T.ok(ui.soundPlayButton, "the Play audition button exists")
    T.ok(ui.soundPopup, "the kit popup is built")
    T.eq(ui.soundPopup.shown, false, "the popup starts hidden")

    -- The menu button toggles the popup.
    ui.soundMenuButton:GetScript("OnClick")(ui.soundMenuButton)
    T.eq(ui.soundPopup.shown, true, "the menu button opens the popup")
    ui.soundMenuButton:GetScript("OnClick")(ui.soundMenuButton)
    T.eq(ui.soundPopup.shown, false, "a second click closes it")

    -- The popup carries every grounded kit, two per row in Constants order.
    local kits = client.env.Muber.Constants.RequestSounds
    T.eq(#ui.soundItems, #kits, "the popup lists every grounded kit")
    T.eq(ui.soundItems[1].label.text, "Party Invite", "the first item is the default kit")
    T.eq(ui.soundItems[1].width, 160, "the item is 160px wide")
    T.eq(ui.soundItems[1].height, 20, "the item is 20px tall")
    T.eq(ui.soundItems[2].points[1][4], 4 + 164, "the second column sits one pitch right")
    T.eq(ui.soundItems[2].points[1][5], -4, "the second column shares the first row")
    T.eq(ui.soundItems[3].points[1][4], 4, "the third item starts the second row")
    T.eq(ui.soundItems[3].points[1][5], -(4 + 22), "the second row sits one pitch down")

    -- Clicking an item selects it, auditions it, hides the popup and moves
    -- the menu button label; the selected item wears the gold border.
    ui.soundMenuButton:GetScript("OnClick")(ui.soundMenuButton)
    local readyItem
    for _, item in ipairs(ui.soundItems) do
        if item.kit == "READY_CHECK" then readyItem = item end
    end
    T.ok(readyItem, "the popup carries the Ready Check kit")
    readyItem:GetScript("OnClick")(readyItem)
    T.eq(client.env.MuberDB.settings.requestSoundKit, "READY_CHECK",
        "the item click persisted the kit")
    T.eq(client.sounds[#client.sounds], client.env.SOUNDKIT.READY_CHECK,
        "the click auditioned the picked kit")
    T.eq(ui.soundPopup.shown, false, "the popup hides after the pick")
    T.eq(ui.soundMenuButton.text, "Ready Check",
        "the menu button reads the new kit")
    T.ok(readyItem.goldBorder.parts[1].shown, "the picked item wears the gold border")
    T.ok(not ui.soundItems[1].goldBorder.parts[1].shown,
        "the former pick lost its border")

    -- The Play button auditions the saved kit even with the switch off.
    client.sounds = {}
    client.env.MuberDB.settings.requestSound = false
    ui.soundPlayButton:GetScript("OnClick")(ui.soundPlayButton)
    T.eq(#client.sounds, 1, "Play auditioned exactly one kit")
    T.eq(client.sounds[1], client.env.SOUNDKIT.READY_CHECK,
        "Play played the saved kit")
    T.clean(world)
end)

T.test("MUB-68: the request-sound row is not built for a non-mage", function()
    local world = T.newWorld()
    local client = world:addClient("W", { class = "Warrior" })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("settings")
    T.eq(ui.requestSoundCheck, nil, "no sound row, no reserved space")
    T.eq(ui.soundMenuButton, nil, "no sound picker for a non-mage")
    T.eq(ui.soundPlayButton, nil, "no Play button for a non-mage")
    T.eq(ui.soundPopup, nil, "no sound popup for a non-mage")
    T.ok(ui.autoJoinCheck, "the auto-join row still exists")
    T.ok(ui.showMinimapCheck, "the minimap row still exists")
    T.clean(world)
end)
T.test("F8: Settings carries gold section headers and reserves sound-popup space", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("settings")
    local headers = ui.settingsSectionHeaders
    T.eq(headers.Network.text, "Network", "the Network section heads the status lines")
    T.eq(headers.Behavior.text, "Behavior", "the Behavior section heads the switches")
    T.eq(headers.Appearance.text, "Appearance", "the Appearance section heads the theme picker")
    T.eq(headers.Diagnostics.text, "Diagnostics", "the Diagnostics section heads the test buttons")
    T.eq(headers.Network.textColor[1], 1, "section headers wear the selection gold")
    T.eq(headers.Network.textColor[2], 0.82, "section headers keep the gold green")
    -- The kit popup is 202px tall opening downward; the next row starts
    -- a full popup height below the picker so it never covers a row.
    T.eq(ui.autoJoinCheck.points[1][5], ui.soundMenuButton.points[1][5] - 230,
        "the auto-join row clears the sound popup footprint")
    T.clean(world)
end)
