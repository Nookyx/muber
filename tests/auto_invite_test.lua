-- Auto-invite on accept: pre-checks (already grouped, party full),
-- result-aware combat deferral, failure whisper, the manual
-- Re-invite on Accepted rows, and the autoInvite setting.
local T, H = ...

local function driverAndRider(world)
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    T.ok(driver.env.MuberX.Services.SetOnline(true))
    T.settle(world)
    return driver, rider
end

local function requestAndAccept(world, driver, rider)
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.ok(driver.env.MuberX.Services.ReplyToRequest(1, true))
    T.settle(world)
end

local function textsContaining(world, needle)
    local found = {}
    for _, text in ipairs(world:visibleTexts()) do
        if text:find(needle, 1, true) then found[#found + 1] = text end
    end
    return found
end

local function inviteWhispers(driver)
    local found = {}
    for _, chat in ipairs(driver.plainChats or {}) do
        if chat.target == "Test B" and chat.text:find("invite", 1, true) then
            found[#found + 1] = chat
        end
    end
    return found
end

T.test("autoInvite defaults on and sanitizes corrupt values", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    T.eq(client.env.MuberXDB.settings.autoInvite, true, "autoInvite defaults on")

    local corrupt = world:addClient("Corrupt", { db = { settings = { autoInvite = "yes" } } })
    T.settle(world)
    T.eq(corrupt.env.MuberXDB.settings.autoInvite, true, "a non-boolean autoInvite coerces to a boolean")
    T.clean(world)
end)

T.test("Settings carries the auto-invite row for a Mage and toggles the setting", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("settings")
    T.ok(ui.autoInviteCheck, "a Mage Settings carries the auto-invite checkbox")
    T.eq(ui.autoInviteCheck.checked, true, "the checkbox starts checked (default on)")
    ui.autoInviteCheck:GetScript("OnClick")(ui.autoInviteCheck)
    T.eq(client.env.MuberXDB.settings.autoInvite, false, "unchecking writes autoInvite off")
    T.eq(ui.autoInviteCheck.checked, false, "the refresh syncs the unchecked state")
    T.clean(world)

    local world2 = T.newWorld()
    local rider = world2:addClient("Rider", { class = "Warrior" })
    T.settle(world2)
    local ui2 = H.openWindow(rider)
    ui2:SelectTab("settings")
    T.eq(ui2.autoInviteCheck, nil, "a non-Mage Settings carries no auto-invite row")
    T.clean(world2)
end)

T.test("auto-invite off: accept whispers terms but sends no invite", function()
    local world = T.newWorld()
    local driver, rider = driverAndRider(world)
    driver.env.MuberXDB.settings.autoInvite = false
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.ok(driver.env.MuberX.Services.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(#(driver.invites or {}), 0, "auto-invite off sends no invite")
    T.eq(#driver.plainChats, 1, "the terms whisper still goes out")
    T.ok(#textsContaining(world, "auto-invite is off") >= 1, "the driver is told auto-invite is off")
    T.eq(driver.env.MuberXDB.incoming[1].inviteState, "off", "the record marks the ride as not auto-invited")
    T.clean(world)
end)

T.test("accept with the rider already in the party sends no invite", function()
    local world = T.newWorld()
    local driver, rider = driverAndRider(world)
    driver.env.SetGroupForTests(2, { "Test B" }, false)
    requestAndAccept(world, driver, rider)
    T.eq(#(driver.invites or {}), 0, "no InviteUnit call for a rider already in the group")
    T.eq(driver.env.MuberXDB.incoming[1].inviteState, nil, "already grouped is a success, no invite state")
    T.ok(#textsContaining(world, "already in your group") >= 1, "the driver is told the rider is already grouped")
    T.clean(world)
end)

T.test("accept with the rider at raid slot 40 sends no invite", function()
    local world = T.newWorld()
    local driver, rider = driverAndRider(world)
    local roster = {}
    for index = 1, 39 do roster[index] = "Rider " .. index end
    roster[40] = "Test B"
    driver.env.SetGroupForTests(40, roster, true)
    requestAndAccept(world, driver, rider)
    T.eq(#(driver.invites or {}), 0, "the roster scan covers all 40 raid slots")
    T.eq(driver.env.MuberXDB.incoming[1].inviteState, nil, "already grouped is a success, no invite state")
    T.clean(world)
end)

T.test("accept with a full party fails fast and whispers the rider", function()
    local world = T.newWorld()
    local driver, rider = driverAndRider(world)
    driver.env.SetGroupForTests(5, { "Member One", "Member Two", "Member Three", "Member Four" }, false)
    requestAndAccept(world, driver, rider)
    T.eq(#(driver.invites or {}), 0, "no InviteUnit call when the party is full")
    T.eq(driver.env.MuberXDB.incoming[1].inviteState, "failed", "the record marks the invite as failed")
    T.ok(#textsContaining(world, "party is full") >= 1, "the driver is told the party is full")
    T.eq(#inviteWhispers(driver), 1, "the rider gets one failure whisper")
    T.ok(inviteWhispers(driver)[1].text:find("full", 1, true), "the whisper names the full party")
    T.clean(world)
end)

T.test("accept with a rejected invite marks the record failed and whispers the rider", function()
    local world = T.newWorld()
    local driver, rider = driverAndRider(world)
    driver.env.SetInviteResultForTests("false")
    requestAndAccept(world, driver, rider)
    T.eq(#driver.invites, 1, "the invite was attempted")
    T.eq(driver.env.MuberXDB.incoming[1].inviteState, "failed", "the record marks the invite as failed")
    T.eq(#inviteWhispers(driver), 1, "the rider gets one failure whisper")
    T.clean(world)
end)

T.test("accept in combat defers, and a full party on flush reports failure", function()
    local world = T.newWorld()
    local driver, rider = driverAndRider(world)
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    driver.env.SetInCombatLockdownForTests(true)
    T.ok(driver.env.MuberX.Services.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(#(driver.invites or {}), 0, "no invite fires during combat lockdown")
    T.eq(driver.env.MuberXDB.incoming[1].inviteState, "deferred", "the record marks the invite as deferred")
    driver.env.SetGroupForTests(5, { "Member One", "Member Two", "Member Three", "Member Four" }, false)
    driver.env.SetInCombatLockdownForTests(false)
    driver:fire("PLAYER_REGEN_ENABLED")
    T.settle(world)
    T.eq(#(driver.invites or {}), 0, "the flushed attempt sees the full party and does not call InviteUnit")
    T.eq(driver.env.MuberXDB.incoming[1].inviteState, "failed", "the flush reports the real outcome, not silence")
    T.ok(#textsContaining(world, "party is full") >= 1, "the driver hears the flushed failure")
    T.clean(world)
end)

T.test("manual re-invite works with auto-invite off and clears the state", function()
    local world = T.newWorld()
    local driver, rider = driverAndRider(world)
    driver.env.MuberXDB.settings.autoInvite = false
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.ok(driver.env.MuberX.Services.ReplyToRequest(1, true))
    T.settle(world)
    T.eq(#(driver.invites or {}), 0, "auto-invite off sent no invite")
    T.ok(driver.env.MuberX.Services.InviteRider(driver.env.MuberXDB.incoming[1]),
        "manual re-invite is accepted with auto-invite off")
    T.settle(world)
    T.eq(#driver.invites, 1, "the manual re-invite called InviteUnit")
    T.eq(driver.invites[1], "Test B", "the re-invite names the rider")
    T.eq(driver.env.MuberXDB.incoming[1].inviteState, nil, "a successful re-invite clears the state")
    T.clean(world)
end)

T.test("a Cannot find player line after an invite marks the record failed", function()
    local world = T.newWorld()
    local driver, rider = driverAndRider(world)
    requestAndAccept(world, driver, rider)
    T.eq(#driver.invites, 1, "the invite was attempted")
    T.eq(driver.env.MuberXDB.incoming[1].inviteState, nil, "a sent invite is unverified, no button yet")
    T.ok(#textsContaining(world, "sent them an invite") >= 1, "the driver is told the invite was sent, not that it landed")
    T.eq(#inviteWhispers(driver), 0, "no failure whisper before the failure line")
    driver:systemText("Cannot find player 'Test B'.")
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].inviteState, "failed", "the failure line marks the record failed")
    T.ok(#textsContaining(world, "could not be sent") >= 1, "the driver is told the invite did not go through")
    T.eq(#inviteWhispers(driver), 1, "the rider gets one failure whisper")
    T.clean(world)
end)

T.test("a No player named line after an invite also marks the record failed", function()
    local world = T.newWorld()
    local driver, rider = driverAndRider(world)
    requestAndAccept(world, driver, rider)
    driver:systemText("No player named 'Test B' is currently playing.")
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].inviteState, "failed", "the second wording marks the record failed")
    T.clean(world)
end)

T.test("invite failures while probing do not trip the not-found suspect pause", function()
    local world = T.newWorld()
    local driver, rider = driverAndRider(world)
    local Discovery = driver.env.MuberX.Mesh.Discovery
    T.ok(Discovery.Discover("Probe Bait", "LEGACY", "Someone"), "probe candidate seeded")
    world:advance(10)
    T.ok(Discovery.Probe("Probe Bait", true), "probe sent, the flow window is open")
    T.settle(world)
    requestAndAccept(world, driver, rider)
    for _ = 1, 3 do
        driver:systemText("Cannot find player 'Test B'.")
        driver:systemText("No player named 'Test B' is currently playing.")
    end
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].inviteState, "failed", "the invite failure still marks the record")
    T.eq(driver.env.MuberX.State.notFoundSuspectStreak or 0, 0, "invite failures do not build the suspect streak")
    T.ok((driver.env.MuberX.State.notFoundSuspectUntil or 0) <= world.time, "no suspect pause from invite failures")
    T.clean(world)
end)

T.test("a failure line for another name or a secret line leaves the invite unverified", function()
    local world = T.newWorld()
    local driver, rider = driverAndRider(world)
    requestAndAccept(world, driver, rider)
    driver:systemText("Cannot find player 'Someone Else'.")
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].inviteState, nil, "an unrelated failure line does not mark the record")
    driver:systemSecretText("Cannot find player 'Test B'.")
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].inviteState, nil, "a secret failure line cannot be read, so nothing is marked")
    T.clean(world)
end)

T.test("a failure line after the verification window does not mark the record", function()
    local world = T.newWorld()
    local driver, rider = driverAndRider(world)
    requestAndAccept(world, driver, rider)
    world:advance(11)
    driver:systemText("Cannot find player 'Test B'.")
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].inviteState, nil, "a stale failure line is not correlated with the attempt")
    T.clean(world)
end)

T.test("manual re-invite refuses a record that is not Accepted", function()
    local world = T.newWorld()
    local driver, rider = driverAndRider(world)
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(driver.env.MuberX.Services.InviteRider(driver.env.MuberXDB.incoming[1]), false,
        "a Pending record cannot be re-invited")
    T.eq(#(driver.invites or {}), 0, "no invite fires for a Pending record")
    T.clean(world)
end)

T.test("Accepted row shows the Invite button only after a failed attempt", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    client.env.MuberXDB.incoming = {
        { rider = "Rider One", portalCode = "SW", price = 1, status = "Accepted", created = 0, inviteState = "failed" },
        { rider = "Rider Two", portalCode = "SW", price = 1, status = "Accepted", created = 0 },
    }
    local ui = H.openWindow(client)
    ui:SelectTab("offerRides")
    T.ok(ui.requestRows[1].invite, "a failed Accepted row carries an Invite button")
    T.eq(ui.requestRows[1].invite.shown, true, "the Invite button shows after a failed attempt")
    T.eq(ui.requestRows[2].invite.shown, false, "a clean Accepted row hides the Invite button")
    T.ok(not T.overlaps(T.rect(ui.requestRows[1].cancel), T.rect(ui.requestRows[1].invite)),
        "Invite does not overlap Cancel")
    T.ok(not T.overlaps(T.rect(ui.requestRows[1].invite), T.rect(ui.requestRows[1].complete)),
        "Invite does not overlap Complete")
    T.clean(world)
end)

T.test("/muberx debug reports auto-invite state and failed attempts", function()
    local world = T.newWorld()
    local driver, rider = driverAndRider(world)
    driver.env.SetGroupForTests(5, { "Member One", "Member Two", "Member Three", "Member Four" }, false)
    requestAndAccept(world, driver, rider)
    driver.env.SlashCmdList.MUBERX("debug")
    local lines = textsContaining(world, "Auto-invite:")
    T.eq(#lines, 1, "debug prints one auto-invite line")
    T.ok(lines[1]:find("failed invite attempts this session: 1", 1, true), "the line counts failed attempts")
    T.ok(lines[1]:find("last: full", 1, true), "the line names the last failure reason")
    T.clean(world)
end)
