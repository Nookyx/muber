-- Beta.18: a rating whose driver is offline (SendAddonMessage
-- result 12, TargetOffline) prints a chat line and permanently
-- drops the pending rating, so the queue advances instead of
-- head-of-line blocking on an unreachable driver.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 }

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

local function ride(mage, status)
    return { mage = mage, whisperAddress = mage, portalCode = "SW", price = 1,
        status = status, created = 0 }
end

local function textsContaining(world, needle)
    local found = {}
    for _, text in ipairs(world:visibleTexts()) do
        if text:find(needle, 1, true) then found[#found + 1] = text end
    end
    return found
end

T.test("beta.18: an offline driver's rating is dropped permanently with a chat line", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { sendResult = 12 })
    T.settle(world)
    local ui = openWindow(client)
    client.env.MuberDB.outgoing = { ride("Test Offline", "Accepted") }
    ui:Refresh()
    T.eq(ui.rateLabel.text, "Rate Test Offline:", "the offline driver leads the queue")
    ui.rateStars[4]:RunScript("OnClick")
    T.settle(world)
    T.eq(client.env.MuberDB.outgoing[1].reviewSkipped, true, "the pending rating is dropped permanently")
    T.eq(client.env.MuberDB.outgoing[1].reviewed, nil, "the ride is not marked as rated")
    T.ok(not ui.rateStars[1].shown, "no stars remain once the only ride is dropped")
    T.ok(#textsContaining(world, "offline") > 0, "a chat line explains the rating could not be sent")
    T.clean(world)
end)

T.test("beta.18: dropping the offline newest ride advances to the next unrated one", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { sendResult = 12 })
    T.settle(world)
    local ui = openWindow(client)
    client.env.MuberDB.outgoing = {
        ride("Test Offline", "Accepted"),
        ride("Test Online", "Accepted"),
    }
    ui:Refresh()
    ui.rateStars[4]:RunScript("OnClick")
    T.settle(world)
    T.eq(ui.rateLabel.text, "Rate Test Online:", "the queue advances past the dropped ride")
    T.ok(ui.rateStars[1].shown, "the stars stay up for the next ride")
    T.clean(world)
end)

T.test("beta.18: a dropped ride stays dropped after a refresh", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    client.env.MuberDB.outgoing = { ride("Test Offline", "Accepted") }
    client.env.MuberDB.outgoing[1].reviewSkipped = true
    ui:Refresh()
    T.ok(not ui.rateLabel.shown, "a dropped ride shows no rate row")
    T.ok(not ui.rateStars[1].shown, "no stars for a dropped ride")
    T.clean(world)
end)
