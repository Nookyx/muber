-- Main window and minimap button tests: control behavior, combat gating,
-- icons, and the two-client request flow through the UI.
local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 } -- Portal: SW, IF, DN

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

T.test("online toggle button flips the service state and its label", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)

    T.eq(ui.onlineButton.text, "Go Online")
    ui.onlineButton:RunScript("OnClick")
    T.eq(client.env.MuberDB.online, true)
    T.eq(ui.onlineButton.text, "Go Offline")
    ui.onlineButton:RunScript("OnClick")
    T.eq(client.env.MuberDB.online, false)
    T.eq(ui.onlineButton.text, "Go Online")
    T.clean(world)
end)

T.test("close button hides the window but not during combat lockdown", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    T.ok(ui.frame:IsShown(), "window open")

    client.env.SetInCombatLockdownForTests(true)
    ui.closeButton:RunScript("OnClick")
    T.ok(ui.frame:IsShown(), "close is blocked during lockdown")
    client.env.SetInCombatLockdownForTests(false)
    ui.closeButton:RunScript("OnClick")
    T.ok(not ui.frame:IsShown(), "close works out of combat")
    T.clean(world)
end)

T.test("main frame sits above other addon frames (HIGH strata)", function()
    -- Item 14 (beta.5 playtest): other addons covered the Muber frame because
    -- it inherited the default MEDIUM strata. HIGH puts it above most addon
    -- frames while staying below Blizzard's DIALOG popups.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    T.eq(ui.frame.strata, "HIGH", "main frame uses HIGH strata")
    T.clean(world)
end)

T.test("portal buttons carry city icons and explain unlearned portals via label and tooltip", function()
    -- Item 19 (beta.7 playtest): the "[NOT LEARNED]" prefix overflowed the
    -- 192px button. SetMotionScriptsWhileAllowed does not exist on Forever,
    -- so a disabled button can never fire OnEnter/OnLeave and show a
    -- tooltip; the button stays enabled, the label is a compact grey
    -- "Name (unlearned)", and the tooltip explains the state. Fails before
    -- the fix (old label form, disabled button, static build-time tooltip).
    local world = T.newWorld()
    local learner = world:addClient("Learner", { spells = { 10059 } }) -- only Stormwind
    T.settle(world)
    local ui = openWindow(learner)

    local portals = learner.env.Muber.Portals
    -- Item 18: only own-faction portals get buttons now (compact grid, no
    -- holes for the other faction).
    local own = {}
    for _, portal in ipairs(portals) do
        if portal.faction == learner.env.Muber.Util.Faction() then own[#own + 1] = portal end
    end
    T.eq(#ui.portalButtons, #own, "one button per own-faction destination")
    for index, portal in ipairs(own) do
        local button = ui.portalButtons[index]
        T.ok(portal.icon, portal.code .. " has an icon path")
        T.ok(portal.icon:find("spell_arcane_portal", 1, true), portal.code .. " icon is a city portal")
        T.ok(button.icon, portal.code .. " button has an icon control")
        T.eq(button.icon.texture, portal.icon, portal.code .. " button shows its icon")
        T.ok(button.shown, portal.code .. " button visible")
    end

    -- Stormwind is learned and enabled; Ironforge is unlearned.
    local sw, ironforge
    for index, portal in ipairs(own) do
        if portal.code == "SW" then sw = ui.portalButtons[index] end
        if portal.code == "IF" then ironforge = ui.portalButtons[index] end
    end
    T.ok(sw:IsEnabled(), "learned portal button enabled")
    T.ok(ironforge:GetText():find("Ironforge (unlearned)", 1, true), "unlearned label is the compact form")
    T.ok(not ironforge:GetText():find("NOT LEARNED", 1, true), "old overflowing prefix is gone")
    T.ok(ironforge:IsEnabled(), "unlearned portal button stays enabled so it can show a tooltip")

    -- Dynamic tooltip: the unlearned state explains the missing spell.
    ironforge:RunScript("OnEnter")
    local tip = learner.env.GameTooltip.text or ""
    T.ok(tip:find("haven't learned", 1, true), "unlearned tooltip explains the missing spell")

    -- Clicking an unlearned portal hits the SetDestination guard and prints
    -- the guidance instead of silently doing nothing.
    ironforge:RunScript("OnClick")
    local guidance = false
    for _, text in ipairs(world:visibleTexts("Learner")) do
        if text:find("You haven't learned Portal: Ironforge", 1, true) then guidance = true end
    end
    T.ok(guidance, "click prints the SetDestination guidance")

    -- Learn Ironforge mid-session and refresh: label and tooltip switch.
    learner.env.LearnSpellForTests(11416)
    ui:Refresh()
    T.ok(ironforge:IsEnabled(), "learned portal button enabled")
    T.ok(not ironforge:GetText():find("unlearned", 1, true), "learned label drops the unlearned marker")
    ironforge:RunScript("OnEnter")
    tip = learner.env.GameTooltip.text or ""
    T.ok(tip:find("Toggle", 1, true), "learned tooltip explains the toggle")
    T.ok(not tip:find("haven't learned", 1, true), "learned tooltip no longer claims the spell is missing")
    T.clean(world)
end)

T.test("horde portal grid is compact: three own-faction buttons, no empty row", function()
    -- Item 18 (beta.5 playtest): six buttons in fixed 2x3 slots left a fully
    -- empty first row and a hole beside Orgrimmar for a Horde player. Only
    -- the player's own faction portals are created now, compacted into three
    -- slots, and the price section below moves up 32px to close the gap.
    local world = T.newWorld()
    local horde = world:addClient("H", { faction = "Horde" })
    T.settle(world)
    local ui = openWindow(horde)

    T.eq(#ui.portalButtons, 3, "only own-faction portals get buttons")
    local expected = { { 445, -170 }, { 647, -170 }, { 445, -202 } }
    local labels = {}
    for index, button in ipairs(ui.portalButtons) do
        local point = button.points and button.points[1]
        T.ok(point, "button " .. index .. " is anchored")
        T.eq(point[4], expected[index][1], "button " .. index .. " x offset")
        T.eq(point[5], expected[index][2], "button " .. index .. " y offset")
        T.ok(button.shown, "button " .. index .. " visible")
        labels[#labels + 1] = button:GetText()
    end
    local text = table.concat(labels, "|")
    T.ok(text:find("Orgrimmar", 1, true), "Orgrimmar button present")
    T.ok(text:find("Undercity", 1, true), "Undercity button present")
    T.ok(text:find("Thunder Bluff", 1, true), "Thunder Bluff button present")
    T.ok(not text:find("Stormwind", 1, true), "no Alliance portal button")

    -- Price section moved up 32px; the requests column follows so the right
    -- column stays contiguous.
    T.eq(ui.defaultPriceEdit.points[1][5], -256, "price edit box moved up 32px")
    T.eq(ui.requestRows[1].points[1][5], -348, "first request row moved up 32px")
    T.clean(world)
end)

T.test("portal buttons keep a small highlight font so hover does not grow the label", function()
    -- Item 8: without SetHighlightFontObject the buttons fell back to the
    -- default (larger) highlight font on hover and the label visibly grew.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)

    for index, button in ipairs(ui.portalButtons) do
        T.eq(button.normalFontObject, "GameFontHighlightSmall", "normal font set, row " .. index)
        T.eq(button.highlightFontObject, "GameFontHighlightSmall", "highlight font set, row " .. index)
    end
    T.clean(world)
end)

-- Angle-based placement asserts (item 9): offsets are cos/sin of the saved
-- angle times (minimap half-size + radius), y up, LibDBIcon convention.
local function near(a, b)
    return type(a) == "number" and math.abs(a - (b or 0)) < 0.001
end

local function expectedOffset(client, angle)
    local layout = client.env.Muber.MinimapLayout
    local w = client.env.Minimap:GetWidth() / 2 + layout.Radius
    local h = client.env.Minimap:GetHeight() / 2 + layout.Radius
    local rad = math.rad(angle)
    return math.cos(rad) * w, math.sin(rad) * h
end

T.test("minimap button uses the faction portal atlas anchored to the Minimap at the default angle", function()
    local world = T.newWorld()
    local alliance = world:addClient("A")
    local horde = world:addClient("H", { faction = "Horde" })
    T.settle(world)

    local aButton = alliance.env.Muber.MinimapButton.button
    T.ok(aButton, "alliance client has a minimap button")
    T.eq(aButton.normalAtlas, "mageportalalliance")
    T.eq(aButton.points[1][1], "CENTER")
    T.eq(aButton.points[1][2], alliance.env.Minimap, "anchored to the Minimap frame")
    T.eq(aButton.points[1][3], "CENTER")
    local defaultAngle = alliance.env.Muber.MinimapLayout.DefaultAngle
    local ex, ey = expectedOffset(alliance, defaultAngle)
    T.ok(near(aButton.points[1][4], ex) and near(aButton.points[1][5], ey),
        "first-run button sits at the default angle (" .. defaultAngle .. ")")

    local hButton = horde.env.Muber.MinimapButton.button
    T.eq(hButton.normalAtlas, "mageportalhorde")
    T.clean(world)
end)

T.test("a saved minimap angle survives Database.Initialize and re-anchors the button", function()
    -- Per-character round-trip: the saved angle is what a previous session
    -- wrote, and Initialize must preserve it (CopyDefaults deep-merge).
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { minimap = { minimapPos = 270 } } })
    T.settle(world)

    T.eq(client.env.MuberDB.minimap.minimapPos, 270, "saved angle preserved through Initialize")
    local button = client.env.Muber.MinimapButton.button
    local ex, ey = expectedOffset(client, 270)
    T.ok(near(button.points[1][4], ex) and near(button.points[1][5], ey),
        "button anchored at the saved angle")
    T.clean(world)
end)

T.test("a schema 11 database without a minimap table migrates cleanly", function()
    -- v11 saves have no minimap field; Initialize must not error and must
    -- fill in the default.
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { schemaVersion = 11, online = true } })
    T.settle(world)

    T.eq(client.env.MuberDB.schemaVersion, 12, "schema stamped to 12")
    T.eq(client.env.MuberDB.minimap.minimapPos,
        client.env.Muber.MinimapLayout.DefaultAngle, "default angle filled in")
    T.ok(client.env.Muber.MinimapButton.button, "button still created after migration")
    T.clean(world)
end)

T.test("a corrupt or out-of-range saved angle falls back to the default", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { minimap = { minimapPos = "banana" } } })
    T.settle(world)
    T.eq(client.env.MuberDB.minimap.minimapPos,
        client.env.Muber.MinimapLayout.DefaultAngle, "non-numeric angle replaced")

    local world2 = T.newWorld()
    local client2 = world2:addClient("Solo", { db = { minimap = { minimapPos = 400 } } })
    T.settle(world2)
    T.eq(client2.env.MuberDB.minimap.minimapPos,
        client2.env.Muber.MinimapLayout.DefaultAngle, "out-of-range angle replaced")
    T.clean(world)
    T.clean(world2)
end)

T.test("/muber minimap reset restores the default angle and re-anchors the button", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { minimap = { minimapPos = 270 } } })
    T.settle(world)
    local NS = client.env.Muber
    local button = NS.MinimapButton.button

    client.env.SlashCmdList.MUBER("minimap reset")
    T.eq(NS.MinimapButton:SavedAngle(), NS.MinimapLayout.DefaultAngle, "angle reset in the DB")
    local ex, ey = expectedOffset(client, NS.MinimapLayout.DefaultAngle)
    T.ok(near(button.points[1][4], ex) and near(button.points[1][5], ey),
        "button re-anchored at the default angle")

    -- Bare "minimap" is usage help, not a reset: if it reset, the erroring
    -- stub below would surface as a "Command failed" chat line.
    NS.MinimapButton.ResetPosition = function() error("must not reset on bare usage") end
    client.env.SlashCmdList.MUBER("minimap")
    local failed = false
    for _, text in ipairs(client.chatTexts) do
        if text:find("Command failed", 1, true) then failed = true end
    end
    T.ok(not failed, "bare /muber minimap does not reset")
    T.clean(world)
end)

T.test("dragging the minimap button saves the cursor angle and re-anchors", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.Muber
    local button = NS.MinimapButton.button

    -- Cursor directly north of the minimap center: atan2(100, 0) = 90 degrees.
    client:SetCursor(0, 100)
    button:RunScript("OnDragStart")
    button:RunScript("OnUpdate")
    button:RunScript("OnDragStop")
    T.ok(near(NS.MinimapButton:SavedAngle(), 90), "drag saved 90 degrees, got " .. tostring(NS.MinimapButton:SavedAngle()))
    local ex, ey = expectedOffset(client, 90)
    T.ok(near(button.points[1][4], ex) and near(button.points[1][5], ey),
        "button re-anchored under the cursor")

    -- A second drag to the west: OnDragStop alone must also save.
    client:SetCursor(-100, 0)
    button:RunScript("OnDragStop")
    T.ok(near(NS.MinimapButton:SavedAngle(), 180), "second drag saved 180 degrees")
    T.clean(world)
end)

T.test("minimap drag saves the angle but never re-anchors during lockdown", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.Muber
    local button = NS.MinimapButton.button
    local pointCount = #button.points

    client.env.SetInCombatLockdownForTests(true)
    client:SetCursor(100, 0)
    button:RunScript("OnDragStop")
    T.ok(near(NS.MinimapButton:SavedAngle(), 0), "angle saved even while locked")
    T.eq(#button.points, pointCount, "no new anchor while locked")
    T.ok(near(button.points[1][4], expectedOffset(client, NS.MinimapLayout.DefaultAngle)),
        "anchor untouched while locked")

    -- Unlocked: the same drag re-anchors again.
    client.env.SetInCombatLockdownForTests(false)
    button:RunScript("OnDragStop")
    local ex, ey = expectedOffset(client, 0)
    T.ok(near(button.points[1][4], ex) and near(button.points[1][5], ey),
        "re-anchor resumes out of combat")
    T.clean(world)
end)

T.test("LibDBIcon grouping takes over the button when the library is installed", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    -- Install the fake between addClient (file load) and settle (PLAYER_LOGIN
    -- runs Ensure), mirroring a user who has LibDBIcon-1.0 loaded.
    local calls = {}
    local fakeLib = {
        Register = function(_, name, object, db)
            calls.name, calls.object, calls.db = name, object, db
        end,
        SetButtonToPosition = function(_, name, position)
            calls.positionName, calls.position = name, position
        end,
    }
    client.env.LibStub = function(major, silent)
        if major == "LibDBIcon-1.0" then return fakeLib end
        return nil
    end
    T.settle(world)
    local NS = client.env.Muber

    T.eq(calls.name, NS.Name, "registered under the addon name")
    T.ok(calls.object and calls.object.icon, "icon path handed to the library")
    T.eq(calls.object.icon, NS.Constants.MinimapButtonIcon, "icon is the file-path portal icon")
    T.eq(calls.db, client.env.MuberDB.minimap, "library drags write into MuberDB.minimap")
    T.ok(type(calls.object.OnClick) == "function", "click callback provided")
    T.eq(NS.MinimapButton.button, nil, "no own button when the library owns it")

    -- The library callback toggles the window like the own button does.
    calls.object.OnClick(nil, "LeftButton")
    T.ok(NS.UI.frame:IsShown(), "library OnClick opens the window")

    -- Reset goes through the library's public reposition method.
    client.env.MuberDB.minimap.minimapPos = 270
    client.env.SlashCmdList.MUBER("minimap reset")
    T.eq(client.env.MuberDB.minimap.minimapPos, NS.MinimapLayout.DefaultAngle, "DB reset")
    T.eq(calls.position, NS.MinimapLayout.DefaultAngle, "library repositioned")
    T.eq(calls.positionName, NS.Name, "reposition targeted the registered name")
    T.clean(world)
end)

T.test("a missing or broken LibStub falls back to the own minimap button", function()
    -- LibStub present but the library not registered (silent nil).
    local world = T.newWorld()
    local client = world:addClient("Solo")
    client.env.LibStub = function() return nil end
    T.settle(world)
    T.ok(client.env.Muber.MinimapButton.button, "own button when LibDBIcon is absent")
    T.clean(world)

    -- LibStub itself errors: the guard must swallow it and still draw the button.
    local world2 = T.newWorld()
    local client2 = world2:addClient("Solo")
    client2.env.LibStub = function() error("simulated broken LibStub") end
    T.settle(world2)
    T.ok(client2.env.Muber.MinimapButton.button, "own button when LibStub errors")
    T.clean(world2)
end)

T.test("own minimap button is named so button managers can list it", function()
    -- Item 17 (beta.7 playtest): MinimapButtonButton only lists minimap
    -- buttons whose frame has a non-nil name; Muber's own button was created
    -- unnamed and never appeared in the manager. Naming the frame makes it
    -- listable. Fails before the fix (the frame is unnamed).
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local button = client.env.Muber.MinimapButton.button
    T.eq(button:GetName(), "MuberMinimapButton", "own button carries a manager-visible name")
    T.clean(world)
end)

T.test("minimap button toggles the window and respects combat lockdown", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = client.env.Muber.UI
    local button = client.env.Muber.MinimapButton.button

    button:RunScript("OnClick")
    T.ok(ui.frame:IsShown(), "click opens the window")
    client.env.SetInCombatLockdownForTests(true)
    button:RunScript("OnClick")
    T.ok(ui.frame:IsShown(), "close is blocked during lockdown")
    client.env.SetInCombatLockdownForTests(false)
    button:RunScript("OnClick")
    T.ok(not ui.frame:IsShown(), "click closes the window out of combat")
    T.clean(world)
end)

T.test("minimap icon stays fully visible in both online states", function()
    -- Item 16 (beta.5 playtest): the "not offering" alpha dimming is removed;
    -- the icon must be 100% visible at all times. Before the fix the offline
    -- state set alpha 0.4, so this test fails until the dimming is gone.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local button = client.env.Muber.MinimapButton.button

    T.eq(client.env.MuberDB.online, false)
    client.env.Muber.Services.SetOnline(true)
    T.eq(client.env.MuberDB.online, true)
    T.ok(button.alpha == nil or button.alpha == 1, "fully visible while offering")
    client.env.Muber.Services.SetOnline(false)
    T.eq(client.env.MuberDB.online, false)
    T.ok(button.alpha == nil or button.alpha == 1, "fully visible while not offering")
    T.clean(world)
end)

T.test("minimap Refresh runs without error and no longer dims the icon", function()
    -- Regression test for the v0.11.0-beta.4 playtest error: the button used
    -- SetVertexColor, which does not exist on Button in Forever (SimpleRegionAPI
    -- only). The harness no longer provides it on Button, so a direct, unwrapped
    -- Refresh() call errors before the fix and passes after. Item 16: the
    -- refresh no longer dims the icon either; Refresh stays a no-op hook so
    -- the SetMinimapButton/UI:Refresh contract and the item-7 pcall hardening
    -- remain intact.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.Muber
    local button = NS.MinimapButton.button
    T.ok(button, "minimap button exists")

    -- Direct call, not through any pcall-wrapped path: an error propagates.
    NS.MinimapButton:Refresh()
    T.ok(button.alpha == nil or button.alpha == 1, "no dimming after direct refresh")
    client.env.MuberDB.online = true
    NS.MinimapButton:Refresh()
    T.ok(button.alpha == nil or button.alpha == 1, "no dimming while offering")
    T.clean(world)
end)

T.test("own minimap button escapes the LOW minimap cluster (LibDBIcon recipe)", function()
    -- Item 15 (beta.5 playtest): the minimap cluster is LOW strata and its
    -- backdrop art draws above the Minimap frame, so a default button parented
    -- to Minimap renders half-covered by the compass ring. The LibDBIcon
    -- recipe (MEDIUM strata + level 8) lifts the own button out of the
    -- cluster. When LibDBIcon is installed it governs its own buttons instead.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local button = client.env.Muber.MinimapButton.button
    T.ok(button, "own button exists without LibStub")
    T.eq(button.strata, "MEDIUM", "own button escapes the LOW cluster strata")
    T.eq(button.level, 8, "own button uses the LibDBIcon level")
    T.clean(world)
end)

T.test("location label shows the zone after a refresh (item 1 cascade guard)", function()
    -- The v0.11.0-beta.4 playtest showed "Location: Unknown" in Thunder Bluff:
    -- the SetVertexColor error in MinimapButton:Refresh() aborted UI:Refresh()
    -- before the location label (and every widget below it) could update. The
    -- initial label text is "Location: Unknown", so this test fails whenever
    -- the refresh chain breaks again, whatever widget causes the break.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    local text = ui.location.text
    T.ok(text:find("Stormwind City", 1, true), "location label shows the faked zone: " .. tostring(text))
    T.ok(not text:find("Unknown", 1, true), "location label is not the initial placeholder")
    T.clean(world)
end)

T.test("a failing minimap refresh cannot take down the panel refresh", function()
    -- Item 7 hardening: UI:Refresh() pcall-wraps the minimap refresh, so one
    -- widget's failure can never abort the location, mage and request updates
    -- again (the beta.4 single-point-of-failure pattern).
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    local minimap = client.env.Muber.MinimapButton
    local original = minimap.Refresh
    minimap.Refresh = function() error("simulated widget failure") end
    local ok = pcall(function() ui:Refresh() end)
    minimap.Refresh = original
    T.ok(ok, "UI:Refresh survives a broken minimap widget")
    T.ok(ui.location.text:find("Stormwind City", 1, true), "location label still updates")
    T.clean(world)
end)

T.test("mage rows list peers and a request round-trips through the window", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)
    mage.env.Muber.Services.SetOnline(true)
    T.settle(world)

    -- The customer opens the window and sees the mage listed.
    local ui = openWindow(customer)
    local row = ui.mageRows[1]
    T.ok(row.shown, "mage row visible")
    T.ok(row.text:find("Test A", 1, true), "row names the mage")

    -- Select the mage, set a 5g offer, and request Stormwind.
    row:RunScript("OnClick")
    T.eq(ui.selectedMage, "Test A")
    T.eq(ui.selectedPortal, "SW")
    ui.tipEdit:SetText("5")
    ui.requestButton:RunScript("OnClick")
    T.settle(world)
    T.eq(#mage.env.MuberDB.incoming, 1, "mage received the request")

    -- The mage opens the window: the request row appears; Accept replies.
    local mageUI = openWindow(mage)
    local requestRow = mageUI.requestRows[1]
    T.ok(requestRow.shown, "request row visible")
    T.ok(requestRow.label.text:find("Test B", 1, true), "request row names the customer")
    T.ok(requestRow.label.text:find("Stormwind", 1, true), "request row names the destination")
    requestRow.accept:RunScript("OnClick")
    T.settle(world)
    T.eq(customer.env.MuberDB.outgoing[1].status, "Accepted")
    T.clean(world)
end)

T.test("mage list scales past the old seven-row cap through the scroll area", function()
    -- Item 4 (spec 04, Option A): any listing count must be reachable. With
    -- the old fixed pool of MaxVisibleMages rows the 8th listing had no row
    -- at all, so this test fails before the scroll-area fix.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    local NS = client.env.Muber
    local Util = NS.Util

    -- Inject listings directly (the beacon path is covered by the network
    -- tests); each needs a fresh `seen` so TTL pruning keeps them.
    local function injectListings(count)
        NS.State.listings = {}
        for index = 1, count do
            local name = "Mage" .. index
            NS.State.listings[Util.NameKey(name)] = {
                name = name,
                zone = "Stormwind City",
                prices = { SW = 5 },
                seen = Util.Now(),
            }
        end
        ui:Refresh()
    end

    -- The fails-before case: the 8th listing.
    injectListings(8)
    local eighth = ui.mageRows[8]
    T.ok(eighth, "the 8th listing gets a row (the old seven-row cap hid it)")
    T.ok(eighth.shown, "the 8th row is visible")
    T.ok(eighth.text:find("Mage8", 1, true), "the 8th row names its mage")
    T.ok(ui.mageScroll, "the mage list lives in a scroll frame")
    T.ok(ui.mageScroll.mouseWheelEnabled, "wheel dispatch is enabled once at creation")
    T.eq(ui.mageScrollChild.height, 8 * 30, "scroll child spans every row")
    T.eq(ui.mageScroll:GetVerticalScrollRange(), 8 * 30 - 210, "range is child minus viewport")

    -- One wheel notch scrolls by half the bar height, clamped to the range.
    ui.mageScroll:RunScript("OnMouseWheel", -1)
    T.eq(ui.mageScroll:GetVerticalScroll(), 30, "one notch reaches the bottom of an 8-row list")

    -- 50 listings: every row exists and is shown; the offset spans the range.
    injectListings(50)
    T.ok(ui.mageRows[50] and ui.mageRows[50].shown, "row 50 exists and is shown")
    T.eq(ui.mageScrollChild.height, 50 * 30, "child spans 50 rows")
    T.eq(ui.mageScroll:GetVerticalScrollRange(), 50 * 30 - 210, "range covers 50 rows")
    local guard = 0
    while ui.mageScroll:GetVerticalScroll() < ui.mageScroll:GetVerticalScrollRange() and guard < 200 do
        ui.mageScroll:RunScript("OnMouseWheel", -1)
        guard = guard + 1
    end
    T.eq(ui.mageScroll:GetVerticalScroll(), ui.mageScroll:GetVerticalScrollRange(), "wheel reaches the last row")
    ui.mageScroll:RunScript("OnMouseWheel", 1)
    T.ok(ui.mageScroll:GetVerticalScroll() < ui.mageScroll:GetVerticalScrollRange(), "wheel up scrolls back")

    -- Shrink: the offset clamps to the new range and spare rows hide.
    injectListings(3)
    T.eq(ui.mageScroll:GetVerticalScroll(), 0, "offset clamps to zero when the list shrinks")
    T.eq(ui.mageScroll:GetVerticalScrollRange(), 0, "three rows fit without scrolling")
    T.ok(ui.mageRows[4] and not ui.mageRows[4].shown, "spare row 4 stays pooled but hidden")

    -- 1 and 120 listings (the spec's 1 and 100+ cases).
    injectListings(1)
    T.ok(ui.mageRows[1].shown and ui.mageRows[1].text:find("Mage1", 1, true), "single listing renders")
    injectListings(120)
    T.ok(ui.mageRows[120] and ui.mageRows[120].shown, "row 120 exists and is shown")
    T.eq(ui.mageScroll:GetVerticalScrollRange(), 120 * 30 - 210, "range covers 120 rows")
    T.clean(world)
end)

T.test("incoming requests live in their own titled section", function()
    -- Item 5 (spec 05, Option C): the Accept/Decline pair answers inbound
    -- requests and now sits under a dedicated "Requests" title, separated
    -- from the outbound services column.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    T.ok(ui.requestsTitle, "the requests section has a stored title")
    T.eq(ui.requestsTitle.text, "Requests")
    T.ok(ui.requestSeparator and ui.requestSeparator.colorTexture, "a drawn separator marks the section")

    -- With no pending requests every pooled row is hidden.
    for index, row in ipairs(ui.requestRows) do
        T.ok(not row.shown, "request row " .. index .. " hidden with no pending request")
    end
    T.clean(world)
end)

T.test("destination button cycles through the selected mage's portals", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)
    mage.env.Muber.Services.SetOnline(true)
    T.settle(world)

    local ui = openWindow(customer)
    ui.mageRows[1]:RunScript("OnClick")
    T.eq(ui.selectedPortal, "SW")
    ui.destinationButton:RunScript("OnClick")
    T.eq(ui.selectedPortal, "IF")
    T.ok(ui.destinationButton.text:find("Ironforge", 1, true), "label follows the cycle")
    ui.destinationButton:RunScript("OnClick")
    T.eq(ui.selectedPortal, "DN")
    ui.destinationButton:RunScript("OnClick")
    T.eq(ui.selectedPortal, "SW", "cycle wraps around")
    T.clean(world)
end)

T.test("non-mages get no offering or requests column", function()
    -- Item 21 (beta.7 playtest): the requests section must only be shown and
    -- active for Mages; offering the service is mage-only; other classes can
    -- only ask available mages to use their portals. Fails before the fix
    -- (the right column is built for every class and the Go Online tooltip
    -- is the generic text).
    local world = T.newWorld()
    local grunt = world:addClient("Grunt", { class = "Warrior" })
    T.settle(world)
    local ui = openWindow(grunt)

    -- The right column is never built for a non-mage.
    T.eq(#ui.portalButtons, 0, "no portal buttons for a non-mage")
    T.eq(#ui.requestRows, 0, "no request rows for a non-mage")
    T.eq(ui.requestsTitle, nil, "no Requests title for a non-mage")
    T.eq(ui.requestSeparator, nil, "no request separator for a non-mage")
    T.ok(ui.serviceNote, "a note explains the Mage-only offering")
    T.ok(ui.serviceNote.text:find("Mage-only", 1, true), "the note mentions the Mage-only rule")

    -- The request side stays for everyone.
    T.ok(ui.mageScroll, "the Available Mages list survives")
    T.ok(ui.requestButton, "the Request Portal button survives")
    T.ok(ui.destinationButton, "the destination button survives")

    -- Go Online is still there but its tooltip is class-aware.
    ui.onlineButton:RunScript("OnEnter")
    local tip = grunt.env.GameTooltip.text or ""
    T.ok(tip:find("Mage-only", 1, true), "Go Online tooltip explains the Mage-only offering")

    -- Clicking Go Online keeps advertising off for a non-mage and prints
    -- the existing SetOnline guard message.
    ui.onlineButton:RunScript("OnClick")
    T.eq(grunt.env.MuberDB.online, false, "a non-mage cannot turn advertising on")
    local guardMessage = false
    for _, text in ipairs(world:visibleTexts("Grunt")) do
        if text:find("Portal advertising is Mage-only", 1, true) then guardMessage = true end
    end
    T.ok(guardMessage, "the SetOnline non-mage message prints")
    T.clean(world)
end)