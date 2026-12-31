-- The rune-aware offering guard: a driver advertising with no Runes
-- of Portals pauses portal advertising (presence untouched) and
-- resumes automatically on restock. Driven by BAG_UPDATE, warned
-- once on entering the low band and again at zero. Everything runs
-- through the module boundary.
local T, H = ...

local RUNE_ID = 17032

local function countPrints(client, needle)
    local found = 0
    for _, text in ipairs(client.chatTexts or {}) do
        if text:find(needle, 1, true) then found = found + 1 end
    end
    return found
end

local function setRunes(world, client, count)
    client.itemCounts[RUNE_ID] = count
    world:queueEvent(client, "BAG_UPDATE")
    T.settle(world)
end

local function startOffering(world, client, runes)
    client.itemCounts[RUNE_ID] = runes
    T.ok(client.env.MuberX.Services.SetOnline(true), "starting offering succeeds")
    T.settle(world)
end

T.test("starting offering at zero runes pauses advertising but keeps intent", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)

    startOffering(world, client, 0)

    T.eq(client.env.MuberXDB.online, true, "online intent stays on")
    T.eq(client.env.MuberX.Services.RunePaused(), true, "the guard pauses at zero")
    T.ok(countPrints(client, "Out of Runes of Portals") >= 1,
        "the zero warning prints: " .. table.concat(client.chatTexts or {}, " | "))
    T.ok(countPrints(client, "auto") >= 1 or countPrints(client, "automatically") >= 1,
        "the zero warning says advertising resumes automatically")
    T.eq(client.env.MuberX.Services.BroadcastListing(true), false,
        "no beacon goes out while paused")

    ui:SelectTab("offerRides")
    T.ok(ui.portalStateLabel.text:find("PAUSED - no Rune of Portals", 1, true),
        "the state label reads the pause: " .. ui.portalStateLabel.text)
    T.eq(ui.onlineButton.text, "Stop offering", "the button still stops the intent")
    T.clean(world)
end)

T.test("low band warns once, zero pauses, restock resumes", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local peer = world:addClient("B")
    T.settle(world)

    startOffering(world, driver, 5)
    T.ok(peer.env.MuberX.State.listings.testa, "the peer sees the listing at 5 runes")
    T.eq(countPrints(driver, "Low on Runes"), 0, "no low warning at 5")

    setRunes(world, driver, 2)
    T.eq(countPrints(driver, "Low on Runes"), 1, "entering the low band warns once")
    T.eq(driver.env.MuberX.Services.RunePaused(), false, "still offering at 2")
    T.ok(peer.env.MuberX.State.listings.testa, "the listing stands at 2")

    setRunes(world, driver, 1)
    T.eq(countPrints(driver, "Low on Runes"), 1, "moving inside the low band does not re-warn")

    setRunes(world, driver, 0)
    T.eq(driver.env.MuberX.Services.RunePaused(), true, "zero pauses")
    T.ok(countPrints(driver, "Out of Runes of Portals") >= 1, "the zero warning prints")
    T.eq(peer.env.MuberX.State.listings.testa, nil, "the offline beacon drops the peer listing")

    setRunes(world, driver, 1)
    T.eq(driver.env.MuberX.Services.RunePaused(), false, "restocking resumes")
    T.ok(countPrints(driver, "resumed") >= 1, "the resume prints")
    T.ok(peer.env.MuberX.State.listings.testa, "the listing is back after restock")
    T.clean(world)
end)

T.test("the guard holds new requests while paused and accepts existing ones", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)

    startOffering(world, driver, 5)
    local NS = driver.env.MuberX
    local fields = { "R", NS.Constants.ProtocolVersion, "SW", "1", NS.Util.FactionCode() }
    NS.Services.HandleBookingMessage("Test B", fields)
    T.eq(#driver.env.MuberXDB.incoming, 1, "a request lands while stocked")

    setRunes(world, driver, 0)
    NS.Services.HandleBookingMessage("Test B", { "R", NS.Constants.ProtocolVersion, "IF", "1", NS.Util.FactionCode() })
    T.eq(#driver.env.MuberXDB.incoming, 2, "a new request is held while paused, not refused")

    T.ok(NS.Services.ReplyToRequest(1, true), "the existing request can still be accepted")
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].status, "Accepted", "the existing booking survives the pause")
    T.clean(world)
end)

T.test("the opt-out disables the pause and turning it on re-evaluates", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)

    client.env.MuberXDB.settings.runeGuard = false
    startOffering(world, client, 0)
    T.eq(client.env.MuberX.Services.RunePaused(), false, "no pause while the guard is off")
    T.eq(countPrints(client, "Out of Runes"), 0, "no zero warning while the guard is off")

    client.env.MuberXDB.settings.runeGuard = true
    client.env.MuberX.Services.EvaluateRuneGuard()
    T.eq(client.env.MuberX.Services.RunePaused(), true, "re-enabling the guard pauses at zero")
    T.ok(countPrints(client, "Out of Runes") >= 1, "the zero warning prints on re-enable")

    client.env.MuberXDB.settings.runeGuard = false
    client.env.MuberX.Services.EvaluateRuneGuard()
    T.eq(client.env.MuberX.Services.RunePaused(), false, "turning the guard off resumes")
    T.clean(world)
end)

T.test("the Settings opt-out defaults on, sanitizes, and toggles", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("settings")

    T.ok(ui.runeGuardCheck, "the rune-guard checkbox exists for a driver")
    T.eq(ui.runeGuardCheck.checked, true, "the check mirrors the on-by-default saved state")
    T.eq(client.env.MuberXDB.settings.runeGuard, true, "the saved switch defaults on")

    ui.runeGuardCheck:GetScript("OnClick")(ui.runeGuardCheck)
    T.eq(client.env.MuberXDB.settings.runeGuard, false, "the click writes the opt-out")
    T.eq(ui.runeGuardCheck.checked, false, "the refresh syncs the check off")
    T.clean(world)

    local world2 = T.newWorld()
    local client2 = world2:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS,
        db = { settings = { runeGuard = "not-a-bool" } } })
    T.settle(world2)
    T.eq(client2.env.MuberXDB.settings.runeGuard, true, "a corrupt value falls back to on")
    T.clean(world2)

    local world3 = T.newWorld()
    local client3 = world3:addClient("Solo", { class = "Warrior" }) -- non-driver
    T.settle(world3)
    local ui3 = H.openWindow(client3)
    ui3:SelectTab("settings")
    T.eq(ui3.runeGuardCheck, nil, "no rune-guard row for a non-driver")
    T.clean(world3)
end)

T.test("the paused state line fits its box on one line", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("offerRides")

    T.eq(ui.portalStateLabel.wordWrap, false, "the state line never wraps")
    -- Text fit is arithmetic, not a resolved width: the longest
    -- visible state line ("Portal Service: NOT OFFERING (check a
    -- learned portal below)") is 59 characters, the paused line 43;
    -- both must fit the box at the 10px/char rating-label pitch.
    T.ok(ui.portalStateLabel.width >= 59 * 10,
        "the box fits the longest state line at 10px/char: " .. tostring(ui.portalStateLabel.width))

    startOffering(world, client, 0)
    ui:SelectTab("offerRides")
    local visible = ui.portalStateLabel.text:gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", "")
    T.eq(visible, "Portal Service: PAUSED - no Rune of Portals", "the paused line reads in full")
    T.ok(#visible * 10 <= ui.portalStateLabel.width, "the paused line fits at 10px/char")
    T.clean(world)
end)
