-- Minimap button tests: the atlas composition, drag and saved angle,
-- lockdown gating, refresh resilience and the no-LibDBIcon guarantees,
-- plus minimap-table initialization.

local T, H = ...


-- Angle-based placement asserts: offsets are cos/sin of the saved
-- angle times (minimap half-size + radius), y up, LibDBIcon convention.
local function near(a, b)
    return type(a) == "number" and math.abs(a - (b or 0)) < 0.001
end

local function expectedOffset(client, angle)
    local layout = client.env.MuberX.MinimapLayout
    local w = client.env.Minimap:GetWidth() / 2 + layout.Radius
    local h = client.env.Minimap:GetHeight() / 2 + layout.Radius
    local rad = math.rad(angle)
    return math.cos(rad) * w, math.sin(rad) * h
end

-- ---------------------------------------------------------------------------
-- Minimap button
-- ---------------------------------------------------------------------------

T.test("minimap button uses the bundled portal texture anchored to the Minimap at the default angle", function()
    local world = T.newWorld()
    local alliance = world:addClient("A")
    local horde = world:addClient("H", { faction = "Horde" })
    T.settle(world)

    local aButton = alliance.env.MuberX.MinimapButton.button
    T.ok(aButton, "alliance client has a minimap button")
    local aIcon = alliance.env.MuberX.MinimapButton.icon
    T.ok(aIcon, "the icon child exists")
    T.eq(aIcon.texture, alliance.env.MuberX.Constants.HeaderIcon,
        "the icon draws the bundled portal texture, not a faction atlas")
    T.eq(aIcon.atlas, nil, "the icon draws no atlas")
    T.eq(aButton.normalAtlas, nil, "the button itself draws no atlas art")
    T.eq(alliance.env.MuberX.MinimapLayout.DefaultAngle, 225,
        ": the default angle is bottom-left, not the old top-right 45")
    T.eq(aButton.points[1][1], "CENTER")
    T.eq(aButton.points[1][2], alliance.env.Minimap, "anchored to the Minimap frame")
    T.eq(aButton.points[1][3], "CENTER")
    local defaultAngle = alliance.env.MuberX.MinimapLayout.DefaultAngle
    local ex, ey = expectedOffset(alliance, defaultAngle)
    T.ok(near(aButton.points[1][4], ex) and near(aButton.points[1][5], ey),
        "first-run button sits at the default angle (" .. defaultAngle .. ")")

    local hIcon = horde.env.MuberX.MinimapButton.icon
    T.eq(hIcon.texture, horde.env.MuberX.Constants.HeaderIcon,
        "the Horde client draws the same bundled portal texture")
    T.eq(hIcon.atlas, nil, "the Horde icon draws no faction atlas")
    T.clean(world)
end)

-- rework: the ForeverDungeonJournal composition (a background
-- disc and an icon centered inside the 54x54 ring), with the ring re-anchored
-- at TOPLEFT(-2,1) to center its off-center art and the icon enlarged to 22px.
-- The playtest confirmed the ring and the enlarged glyph, but the icon
-- mass read 1px low, so the icon anchors CENTER(0, 1). The measured geometry
-- and the FDJ recipe live in UI/MinimapButton.lua.

T.test("the minimap button uses the FDJ background/icon/ring composition", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    local NS = client.env.MuberX
    local button = NS.MinimapButton.button
    T.eq(button.width, 31, "the button stays 31px, the FDJ recipe size")
    T.eq(button.height, 31, "the button stays 31px, the FDJ recipe size")

    local bg = NS.MinimapButton.background
    T.ok(bg, "a background disc exists")
    T.eq(bg.texture, 136467, "the background is the UI-Minimap-Background art (FileDataID 136467)")
    T.eq(bg.width, 20, "the background is 20px wide, the FDJ recipe size")
    T.eq(bg.height, 20, "the background is 20px tall, the FDJ recipe size")
    T.eq(bg.points[1][1], "CENTER", "the background centers on the button")
    T.eq(bg.points[1][2], button, "the background anchors to the button")
    T.eq(bg.points[1][3], "CENTER", "the background aligns center-to-center")

    local icon = NS.MinimapButton.icon
    T.ok(icon, "an icon texture exists")
    T.eq(icon.width, 20, "the icon is 20px wide, the FDJ recipe size")
    T.eq(icon.height, 20, "the icon is 20px tall, the FDJ recipe size")
    T.eq(NS.MinimapLayout.PressedIconSize, 18, "the pressed icon shrinks to 18px")
    T.eq(icon.points[1][1], "CENTER", "the icon centers on the button")
    T.eq(icon.points[1][2], button, "the icon anchors to the button")
    T.eq(icon.points[1][3], "CENTER", "the icon aligns center-to-center")
    T.eq(icon.points[1][4], 0, "the icon x offset stays 0")
    T.eq(icon.points[1][5], 1, "the icon sits 1px up ( playtest: the glyph mass read 1px low)")
    T.eq(icon.texture, NS.Constants.HeaderIcon, "the icon draws the bundled portal texture")
    T.eq(icon.atlas, nil, "the icon draws no faction atlas")
    T.clean(world)
end)

-- the press shrink, LibDBIcon-1.0's held-button behavior. MuberX's
-- icon is drawn with SetAtlas (whole atlas cell), which leaves no room for
-- LibDBIcon's zoom-out coord recipe, so the shrink comes from the texture
-- size: IconSize idle, PressedIconSize held. Texture:SetSize is a region
-- operation, not a protected frame operation, so it runs ungated like
-- LibDBIcon's own handlers.

T.test("the minimap icon shrinks while the mouse button is held", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    local NS = client.env.MuberX
    local button = NS.MinimapButton.button
    local icon = NS.MinimapButton.icon
    local idle = NS.MinimapLayout.IconSize
    local pressed = NS.MinimapLayout.PressedIconSize
    T.ok(pressed < idle, "the pressed size is smaller than the idle size")
    T.eq(icon.width, idle, "the icon starts at the idle size")

    button:RunScript("OnMouseDown")
    T.eq(icon.width, pressed, "the icon shrinks while held")
    T.eq(icon.height, pressed, "the icon shrinks while held")

    button:RunScript("OnMouseUp")
    T.eq(icon.width, idle, "the icon restores on release")
    T.eq(icon.height, idle, "the icon restores on release")

    -- A drag that ends off-button must not leave the icon stuck small:
    -- OnDragStop resets the pressed state (LibDBIcon does the same via
    -- onDragStop).
    button:RunScript("OnMouseDown")
    button:RunScript("OnDragStart")
    button:RunScript("OnDragStop")
    T.eq(icon.width, idle, "a drag end restores the icon even without OnMouseUp")
    T.clean(world)
end)

-- The bundled texture needs no SetAtlas, so a client without that
-- API still draws the icon (the old faction-atlas fallback is gone).

T.test("the icon still draws when Texture:SetAtlas is missing", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    local NS = client.env.MuberX
    local button = NS.MinimapButton.button
    T.ok(button, "the button is still created")
    local icon = NS.MinimapButton.icon
    T.ok(icon, "the icon child still exists")
    T.eq(icon.texture, NS.Constants.HeaderIcon, "the icon draws the bundled portal texture")
    T.eq(icon.atlas, nil, "no atlas draw happened")
    T.eq(button.normalAtlas, nil, "no fallback atlas art is needed")
    T.eq(icon.width, 20, "the icon keeps its layout size")
    T.ok(NS.MinimapButton.background, "the background disc still exists")
    T.ok(client.controls["MuberXMinimapBorder"], "the ring still exists")
    T.clean(world)
end)

-- regression: the own minimap button (no LibDBIcon) carries the classic
-- tracking border ring: a 31x31 button and a 54x54 ring anchored TOPLEFT(-2, 1),
-- the FDJ geometry with the x offset shifted to center the ring's off-center
-- art (measured in UI/MinimapButton.lua). Named texture, so the harness
-- control registry can see it; placement and look still need the in-game check.

T.test("the own minimap button carries the classic tracking border ring", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    local button = client.env.MuberX.MinimapButton.button
    T.ok(button, "the own-button path created a button")
    T.eq(button.width, 31, "the button is 31px wide, the FDJ recipe size")
    T.eq(button.height, 31, "the button is 31px tall, the FDJ recipe size")
    local border = client.controls["MuberXMinimapBorder"]
    T.ok(border, "a named border texture exists")
    T.eq(border.texture, 136430, "the border is the MiniMap-TrackingBorder art (FileDataID 136430)")
    T.eq(border.width, 54, "the border is 54px wide, the FDJ recipe size")
    T.eq(border.height, 54, "the border is 54px tall, the FDJ recipe size")
    T.eq(border.points[1][1], "TOPLEFT", "the border anchors TOPLEFT")
    T.eq(border.points[1][2], button, "the border anchors to the button itself")
    T.eq(border.points[1][3], "TOPLEFT", "the border aligns with the button corner")
    T.eq(border.points[1][4], -2, "the border sits 2px left: FDJ's -1 lands the hole 1.2px right of center; -2 centers it")
    T.eq(border.points[1][5], 1, "the border sits 1px up, the FDJ offset")

    -- the hover glow, the exact LibDBIcon r57 SetHighlightTexture
    -- call with the 32x32 zoom-button highlight art (FileDataID 136477).
    T.eq(button.highlightTexture, 136477, "the button carries the zoom-button highlight glow")
    T.clean(world)
end)

T.test("a saved minimap angle survives Database.Initialize and re-anchors the button", function()
    -- Per-character round-trip: the saved angle is what a previous session
    -- wrote, and Initialize must preserve it (CopyDefaults deep-merge).
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { minimap = { minimapPos = 270 } } })
    T.settle(world)

    T.eq(client.env.MuberXDB.minimap.minimapPos, 270, "saved angle preserved through Initialize")
    local button = client.env.MuberX.MinimapButton.button
    local ex, ey = expectedOffset(client, 270)
    T.ok(near(button.points[1][4], ex) and near(button.points[1][5], ey),
        "button anchored at the saved angle")
    T.clean(world)
end)

T.test("a database without a minimap table initializes cleanly", function()
    -- A save without a minimap field must not error and must fill in the default.
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { online = true } })
    T.settle(world)

    T.eq(client.env.MuberXDB.minimap.minimapPos,
        client.env.MuberX.MinimapLayout.DefaultAngle, "default angle filled in")
    T.ok(client.env.MuberX.MinimapButton.button, "button still created after initialization")
    -- A save without the Muber Eats keys gets the defaults instead of nils.
    T.eq(client.env.MuberXDB.offerFood, false, "food offer defaults to off")
    T.eq(client.env.MuberXDB.foodPrice, "", "food price defaults to empty (free)")
    T.eq(client.env.MuberXDB.waterPrice, "", "water price defaults to empty (free)")
    T.clean(world)
end)

T.test("a corrupt or out-of-range saved angle falls back to the default", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { minimap = { minimapPos = "banana" } } })
    T.settle(world)
    T.eq(client.env.MuberXDB.minimap.minimapPos,
        client.env.MuberX.MinimapLayout.DefaultAngle, "non-numeric angle replaced")

    local world2 = T.newWorld()
    local client2 = world2:addClient("Solo", { db = { minimap = { minimapPos = 400 } } })
    T.settle(world2)
    T.eq(client2.env.MuberXDB.minimap.minimapPos,
        client2.env.MuberX.MinimapLayout.DefaultAngle, "out-of-range angle replaced")
    T.clean(world)
    T.clean(world2)
end)

T.test("/muberx minimap reset restores the default angle and re-anchors the button", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { minimap = { minimapPos = 270 } } })
    T.settle(world)
    local NS = client.env.MuberX
    local button = NS.MinimapButton.button

    client.env.SlashCmdList.MUBERX("minimap reset")
    T.eq(NS.MinimapButton:SavedAngle(), NS.MinimapLayout.DefaultAngle, "angle reset in the DB")
    local ex, ey = expectedOffset(client, NS.MinimapLayout.DefaultAngle)
    T.ok(near(button.points[1][4], ex) and near(button.points[1][5], ey),
        "button re-anchored at the default angle")

    -- Bare "minimap" is usage help, not a reset: if it reset, the erroring
    -- stub below would surface as a "Command failed" chat line.
    NS.MinimapButton.ResetPosition = function() error("must not reset on bare usage") end
    client.env.SlashCmdList.MUBERX("minimap")
    local failed = false
    for _, text in ipairs(client.chatTexts) do
        if text:find("Command failed", 1, true) then failed = true end
    end
    T.ok(not failed, "bare /muberx minimap does not reset")
    T.clean(world)
end)

T.test("dragging the minimap button saves the cursor angle and re-anchors", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.MuberX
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
    local NS = client.env.MuberX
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

-- regression: MuberX must not rely on LibStub/LibDBIcon-1.0 being loaded
-- by another addon. The old code probed LibStub inside Ensure() and, when it
-- found LibDBIcon-1.0, handed the button to that library instead of drawing its
-- own. That cross-addon dependency is gone: MuberX always draws its own button
-- and never calls LibStub at all. A recording fake LibStub that would hand back
-- a usable library pins the removal.

T.test("MuberX never probes for LibStub/LibDBIcon", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    -- Installed between addClient (file load) and settle (PLAYER_LOGIN runs
    -- Ensure), mirroring a user who has LibDBIcon-1.0 loaded from elsewhere.
    local calls = 0
    local fakeLib = {
        Register = function() calls = calls + 1000 end,
        SetButtonToPosition = function() calls = calls + 1000 end,
    }
    client.env.LibStub = function()
        calls = calls + 1
        return fakeLib
    end
    T.settle(world)
    local NS = client.env.MuberX

    T.ok(NS.MinimapButton.button, "the own button is always drawn")
    T.eq(calls, 0, "LibStub is never called")
    T.eq(NS.MinimapButton.library, nil, "no library state is kept")
    T.clean(world)
end)

T.test("own minimap button is named so button managers can list it", function()
    -- Beta.7 playtest: MinimapButtonButton only lists minimap
    -- buttons whose frame has a non-nil name; MuberX's own button was created
    -- unnamed and never appeared in the manager. Naming the frame makes it
    -- listable. Fails before the fix (the frame is unnamed).
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local button = client.env.MuberX.MinimapButton.button
    T.eq(button:GetName(), "MuberXMinimapButton", "own button carries a manager-visible name")
    T.clean(world)
end)

T.test("minimap button toggles the window: close in combat, deferred open", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = client.env.MuberX.UI
    local button = client.env.MuberX.MinimapButton.button

    button:RunScript("OnClick")
    T.ok(ui.frame:IsShown(), "click opens the window")
    client.env.SetInCombatLockdownForTests(true)
    button:RunScript("OnClick")
    T.ok(not ui.frame:IsShown(), "closing hides the plain window frame even in combat")
    button:RunScript("OnClick")
    T.ok(not ui.frame:IsShown(), "opening in combat defers until combat ends")
    client.env.SetInCombatLockdownForTests(false)
    client:fire("PLAYER_REGEN_ENABLED")
    T.ok(ui.frame:IsShown(), "the deferred open fires once combat ends")
    button:RunScript("OnClick")
    T.ok(not ui.frame:IsShown(), "click closes the window out of combat")
    T.clean(world)
end)

T.test("minimap icon stays fully visible in both online states", function()
    -- Beta.5 playtest: the "not offering" alpha dimming is removed;
    -- the icon must be 100% visible at all times. Before the fix the offline
    -- state set alpha 0.4, so this test fails until the dimming is gone.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local button = client.env.MuberX.MinimapButton.button

    T.eq(client.env.MuberXDB.online, false)
    client.env.MuberX.Services.SetOnline(true)
    T.eq(client.env.MuberXDB.online, true)
    T.ok(button.alpha == nil or button.alpha == 1, "fully visible while offering")
    client.env.MuberX.Services.SetOnline(false)
    T.eq(client.env.MuberXDB.online, false)
    T.ok(button.alpha == nil or button.alpha == 1, "fully visible while not offering")
    T.clean(world)
end)

T.test("minimap Refresh runs without error and no longer dims the icon", function()
    -- Regression test for the minimap playtest error: the button used
    -- SetVertexColor, which does not exist on Button in Forever (SimpleRegionAPI
    -- only). The harness no longer provides it on Button, so a direct, unwrapped
    -- Refresh() call errors before the fix and passes after. The
    -- refresh no longer dims the icon either; Refresh stays a no-op hook so
    -- the SetMinimapButton/UI:Refresh contract and the pcall hardening
    -- remain intact.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.MuberX
    local button = NS.MinimapButton.button
    T.ok(button, "minimap button exists")

    -- Direct call, not through any pcall-wrapped path: an error propagates.
    NS.MinimapButton:Refresh()
    T.ok(button.alpha == nil or button.alpha == 1, "no dimming after direct refresh")
    client.env.MuberXDB.online = true
    NS.MinimapButton:Refresh()
    T.ok(button.alpha == nil or button.alpha == 1, "no dimming while offering")
    T.clean(world)
end)

T.test("own minimap button escapes the LOW minimap cluster (LibDBIcon recipe)", function()
    -- Beta.5 playtest: the minimap cluster is LOW strata and its
    -- backdrop art draws above the Minimap frame, so a default button parented
    -- to Minimap renders half-covered by the compass ring. The LibDBIcon
    -- recipe lifts the own button out of the cluster; raised it from
    -- MEDIUM to HIGH so addon frames that climbed with the main frame cannot
    -- cover it. Level 8 stays as LibDBIcon sets it. When LibDBIcon is
    -- installed it governs its own buttons instead.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local button = client.env.MuberX.MinimapButton.button
    T.ok(button, "own button exists without LibStub")
    T.eq(button.strata, "HIGH", "own button escapes the LOW cluster strata")
    T.eq(button.level, 8, "own button uses the LibDBIcon level")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- Response badge: pending and accepted state on the minimap button.

local function badgeState(client)
    client.env.MuberX.MinimapButton:Refresh()
    return client.env.MuberX.MinimapButton.badge
end

T.test("the minimap badge shows pending, then accepted, then hides on completion", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local db = client.env.MuberXDB
    local badge = client.env.MuberX.MinimapButton.badge
    T.ok(badge, "the badge texture exists")
    T.eq(badge.points[1][1], "CENTER", "the badge centers on the button like the checkmark")
    T.eq(badge.points[1][2], client.env.MuberX.MinimapButton.button,
        "the badge anchors to the button")
    T.eq(badge.shown, false, "no badge with no outgoing records")

    db.outgoing = { { driver = "Seed Mage 1", portalCode = "ORG", price = 2, status = "Pending", created = 0 } }
    badgeState(client)
    T.eq(badge.shown, true, "pending shows the badge")
    T.eq(badge.atlas, client.env.MuberX.MinimapLayout.PendingAtlas, "pending wears the clock atlas")
    T.eq(badge.vertexColor[1], 1, "pending is amber")
    T.eq(badge.vertexColor[2], 0.82, "pending keeps the amber green")
    T.eq(badge.width, client.env.MuberX.MinimapLayout.BadgeSize, "pending stays at badge size")
    T.eq(badge.height, client.env.MuberX.MinimapLayout.BadgeSize, "pending stays at badge height")

    db.outgoing[1].status = "Accepted"
    badgeState(client)
    T.eq(badge.shown, true, "accepted keeps the badge")
    T.eq(badge.atlas, client.env.MuberX.MinimapLayout.AcceptedAtlas, "accepted wears the checkmark atlas")
    T.eq(badge.vertexColor[2], 1, "accepted is green")
    T.eq(badge.width, client.env.MuberX.MinimapLayout.AcceptedBadgeSize, "accepted draws at its larger badge size")
    T.eq(badge.height, client.env.MuberX.MinimapLayout.AcceptedBadgeSize, "accepted draws at its larger badge height")

    -- Completion moves the record to Completed: the badge clears
    -- with no extra state.
    db.outgoing[1].status = "Completed"
    badgeState(client)
    T.eq(badge.shown, false, "completion hides the badge")
    T.clean(world)
end)

T.test("the accepted checkmark sits 2px left of center, the pending clock centered", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local db = client.env.MuberXDB
    local badge = client.env.MuberX.MinimapButton.badge

    db.outgoing = { { driver = "Seed Mage 1", portalCode = "ORG", price = 2, status = "Pending", created = 0 } }
    badgeState(client)
    T.eq(badge.points[1][4], 0, "the pending clock stays centered")

    db.outgoing[1].status = "Accepted"
    badgeState(client)
    T.eq(badge.points[1][4], -2, "the checkmark shifts 2px left of center")
    T.eq(badge.points[1][5], 0, "the checkmark keeps the vertical center")

    db.outgoing[1].status = "Pending"
    badgeState(client)
    T.eq(badge.points[1][4], 0, "falling back to pending re-centers the badge")
    T.clean(world)
end)

T.test("accepted wins over pending and decline or cancel hides the badge", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local db = client.env.MuberXDB
    local badge = client.env.MuberX.MinimapButton.badge

    db.outgoing = {
        { driver = "Seed Mage 1", portalCode = "ORG", price = 2, status = "Pending", created = 0 },
        { driver = "Al Bo", portalCode = "UC", price = 3, status = "Accepted", created = 0 },
    }
    badgeState(client)
    T.eq(badge.atlas, client.env.MuberX.MinimapLayout.AcceptedAtlas,
        "accepted takes precedence over pending")

    db.outgoing[2].status = "Declined"
    badgeState(client)
    T.eq(badge.atlas, client.env.MuberX.MinimapLayout.PendingAtlas,
        "declining the accepted ride falls back to the pending clock")
    T.eq(badge.width, client.env.MuberX.MinimapLayout.BadgeSize,
        "falling back from the accepted atlas resets the badge size")

    db.outgoing[1].status = "Cancelled"
    badgeState(client)
    T.eq(badge.shown, false, "cancelling the last pending ride hides the badge")
    T.clean(world)
end)

T.test("the minimap tooltip counts pending and accepted rides", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    client.env.MuberXDB.outgoing = {
        { driver = "Seed Mage 1", portalCode = "ORG", price = 2, status = "Pending", created = 0 },
        { driver = "Al Bo", portalCode = "UC", price = 3, status = "Accepted", created = 0 },
    }
    client.env.MuberX.MinimapButton:Refresh()
    local button = client.env.MuberX.MinimapButton.button
    button:GetScript("OnEnter")(button)
    local parts = {}
    for _, line in ipairs((client.env.GameTooltip and client.env.GameTooltip.lines) or {}) do
        parts[#parts + 1] = tostring(line[1])
    end
    local joined = table.concat(parts, "\n")
    T.ok(joined:find("1 pending", 1, true), "tooltip counts the pending ride: " .. joined)
    T.ok(joined:find("1 accepted", 1, true), "tooltip counts the accepted ride: " .. joined)
    T.clean(world)
end)

T.test("emptying the outgoing list hides the badge and clears the tooltip counts", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local db = client.env.MuberXDB
    db.outgoing = {
        { driver = "Seed Mage 1", portalCode = "ORG", price = 2, status = "Pending", created = 0 },
        { driver = "Al Bo", portalCode = "UC", price = 3, status = "Accepted", created = 0 },
    }
    local badge = badgeState(client)
    T.eq(badge.shown, true, "badge shows with waiting and accepted rides")

    db.outgoing = {}
    badge = badgeState(client)
    T.eq(badge.shown, false, "badge hides once every outgoing record is gone")
    local button = client.env.MuberX.MinimapButton.button
    button:GetScript("OnEnter")(button)
    local parts = {}
    for _, line in ipairs((client.env.GameTooltip and client.env.GameTooltip.lines) or {}) do
        parts[#parts + 1] = tostring(line[1])
    end
    local joined = table.concat(parts, "\n")
    T.ok(not joined:find("pending", 1, true), "tooltip drops the pending count: " .. joined)
    T.ok(not joined:find("accepted", 1, true), "tooltip drops the accepted count: " .. joined)
    T.clean(world)
end)
