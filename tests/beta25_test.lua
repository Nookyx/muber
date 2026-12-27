-- Beta.25: the rate label hugs the measured text width (no pitch
-- over-reservation), ride history shows the latest 10 in a taller
-- box, and the window closes in combat while opening defers.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 }

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

local function hasChatLine(world, needle)
    for _, text in ipairs(world:visibleTexts()) do
        if tostring(text):find(needle, 1, true) then return true end
    end
    return false
end

T.test("beta.25: the rate label width is the measured string width plus padding", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    client.env.Muber.Seed.Apply()
    T.eq(ui.rateLabel:GetWidth(), math.ceil(ui.rateLabel:GetStringWidth()) + 4,
        "the short label hugs its measured width")
    T.ok(ui.rateLabel:GetWidth() < 9 * #ui.rateLabel.text,
        "the short label no longer over-reserves at a per-character pitch")
    T.eq(ui.rateStars[1].points[1][4], 24 + ui.rateLabel:GetWidth() + 8,
        "the first star starts 8px after the measured label")
    T.clean(world)
end)

T.test("beta.25: the 25-char label also hugs its measured width", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS, sendResult = 12 })
    T.settle(world)
    local ui = openWindow(client)
    client.env.Muber.Seed.Apply()
    ui.rateStars[4]:RunScript("OnClick")
    T.settle(world)
    T.eq(ui.rateLabel:GetWidth(), math.ceil(ui.rateLabel:GetStringWidth()) + 4,
        "the max-length label hugs its measured width")
    T.ok(ui.rateLabel:GetWidth() < 10 * #ui.rateLabel.text,
        "the max-length label is not over-reserved either")
    T.eq(ui.rateStars[1].points[1][4], 24 + ui.rateLabel:GetWidth() + 8,
        "the first star follows the measured label")
    T.clean(world)
end)

T.test("beta.25: ride history shows the latest ten with a heading that says so", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    client.env.Muber.Seed.Apply()
    ui:SelectTab("stats")
    T.eq(ui.statsExtraHeader.text, "Ride History (latest 10)", "the heading states the ten-entry cap")
    local shown = 0
    for _, label in ipairs(ui.statsExtraLines) do if label.shown then shown = shown + 1 end end
    T.eq(shown, 10, "ten ride-history rows render from the twenty seeded rides")
    T.eq(ui.statsExtraLines[10].points[1][5], -521, "the tenth Classic row sits inside the tab")
    T.clean(world)
end)

T.test("beta.25: the Modern ride-history card is tall enough for ten rows", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS, db = { settings = { appearance = "Modern" } } })
    T.settle(world)
    local ui = openWindow(client)
    client.env.Muber.Seed.Apply()
    T.eq(ui.statsExtraCard.fill.height, 264, "the Modern ride-history card grew to fit ten rows")
    T.eq(ui.statsExtraCard.fill.points[1][5] - ui.statsExtraCard.fill.height, -608, "the card bottom clears the tenth row")
    T.eq(ui.statsExtraLines[10].points[1][5], -578, "the tenth Modern row sits inside the card")
    T.clean(world)
end)

T.test("beta.25: the window closes in combat and opening defers with a chat line", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    T.ok(ui.frame:IsShown(), "the window opens out of combat")
    client.env.SetInCombatLockdownForTests(true)
    ui.closeButton:RunScript("OnClick")
    T.ok(not ui.frame:IsShown(), "the close button hides the window in combat")
    client.env.SlashCmdList.MUBER("")
    T.ok(not ui.frame:IsShown(), "opening in combat stays deferred")
    T.ok(hasChatLine(world, "combat ends"), "a chat line explains the deferred open")
    client.env.SetInCombatLockdownForTests(false)
    client:fire("PLAYER_REGEN_ENABLED")
    T.ok(ui.frame:IsShown(), "the window opens once combat ends")
    T.clean(world)
end)
