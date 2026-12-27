-- Beta.20: the rate label never wraps and the stars hug the actual
-- name length (computed width, no max-name buffer).

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 }

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

T.test("beta.20: the seeded short name keeps the label on one line with the stars right after it", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    client.env.Muber.Seed.Apply()
    T.eq(ui.rateLabel.text, "Rate Al Bo:", "the latest accepted ride is the short name")
    T.eq(ui.rateLabel.wordWrap, false, "the rate label never wraps")
    T.eq(ui.rateLabel:GetWidth(), math.ceil(ui.rateLabel:GetStringWidth()) + 4, "the label width is the measured string width plus padding")
    T.eq(ui.rateStars[1].points[1][4], 24 + ui.rateLabel:GetWidth() + 8, "the first star starts 8px after the label")
    T.eq(ui.rateStars[5].points[1][4], ui.rateStars[1].points[1][4] + 4 * 24, "the stars keep their 24px pitch")
    T.clean(world)
end)

T.test("beta.20: a maximum-length name shifts the stars right, still one line", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS, sendResult = 12 })
    T.settle(world)
    local ui = openWindow(client)
    client.env.Muber.Seed.Apply()
    ui.rateStars[4]:RunScript("OnClick")
    T.settle(world)
    T.eq(ui.rateLabel.text, "Rate AAAAAAAAAAAA BBBBBBBBBBBB:", "the 25-char name leads after the short one drops")
    T.eq(#"AAAAAAAAAAAA BBBBBBBBBBBB", 25, "the seed name is the Forever maximum (12 + space + 12)")
    T.eq(ui.rateLabel:GetWidth(), math.ceil(ui.rateLabel:GetStringWidth()) + 4, "the label width tracks the measured max-length text")
    T.eq(ui.rateStars[1].points[1][4], 24 + ui.rateLabel:GetWidth() + 8, "the first star follows the longer label")
    T.ok(ui.rateStars[5].points[1][4] + 20 < 500, "the star block still sits well inside the request box")
    T.clean(world)
end)

T.test("beta.20: the Rated label chains off the reset label width", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    client.env.MuberDB.outgoing = { { mage = "Test A", whisperAddress = "Test A", portalCode = "SW",
        price = 1, status = "Accepted", reviewed = true, rating = 3, created = 0 } }
    ui:Refresh()
    T.eq(ui.rateLabel.text, "Rate the ride:", "the label resets for the rated state")
    T.eq(ui.rateRatedLabel.points[1][4], 24 + ui.rateLabel:GetWidth() + 8, "the Rated label follows the reset width")
    T.clean(world)
end)
