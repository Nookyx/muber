-- Beta.24: rate-label pitch fits 12px capitals, the seed short name
-- is a valid first+last name, filter changes clear a selection that
-- leaves the filtered list, and ride history renders many rows.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 }

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

T.test("beta.24: the seeded short name is a first+last name and the label is wide enough", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    client.env.Muber.Seed.Apply()
    T.eq(ui.rateLabel.text, "Rate Al Bo:", "the latest accepted ride is a valid first+last short name")
    T.eq(ui.rateLabel:GetWidth(), math.ceil(ui.rateLabel:GetStringWidth()) + 4, "the label width is the measured string width plus padding")
    T.eq(ui.rateStars[1].points[1][4], 24 + ui.rateLabel:GetWidth() + 8, "the first star starts 8px after the label")
    T.clean(world)
end)

T.test("beta.24: the 25-char label keeps clearance from the stars at 10px/char", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS, sendResult = 12 })
    T.settle(world)
    local ui = openWindow(client)
    client.env.Muber.Seed.Apply()
    ui.rateStars[4]:RunScript("OnClick")
    T.settle(world)
    T.eq(ui.rateLabel.text, "Rate AAAAAAAAAAAA BBBBBBBBBBBB:", "the 25-char name leads after the short one drops")
    T.eq(ui.rateLabel:GetWidth(), math.ceil(ui.rateLabel:GetStringWidth()) + 4, "the label width tracks the measured max-length text")
    T.ok(ui.rateStars[5].points[1][4] + 20 < 500, "the star block still sits well inside the request box")
    T.clean(world)
end)

T.test("beta.24: a filter change clears a selection that leaves the list, keeps one that stays", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local NS = client.env.Muber
    local ui = openWindow(client)
    NS.State.listings = {}
    local function add(name, price, rating)
        NS.State.listings[NS.Util.NameKey(name)] =
            { name = name, zone = "Stormwind City", prices = { SW = price }, rating = rating, seen = NS.Util.Now() }
    end
    add("Cheap Mage", 1, 3)
    add("Dear Mage", 5, 5)
    ui.selectedMage = "Cheap Mage"
    ui.selectedPortal = "SW"
    client.env.MuberDB.settings.findPriceFilter = "Free"
    ui:Refresh()
    T.eq(ui.selectedMage, nil, "the price filter clearing the selected driver clears the selection")
    client.env.MuberDB.settings.findPriceFilter = "Any"
    ui.selectedMage = "Cheap Mage"
    ui.selectedPortal = "SW"
    ui.findSearchQuery = "dear"
    ui:Refresh()
    T.eq(ui.selectedMage, nil, "a search that hides the selected driver clears the selection")
    ui.findSearchQuery = "cheap"
    ui.selectedMage = "Cheap Mage"
    ui.selectedPortal = "SW"
    ui:Refresh()
    T.eq(ui.selectedMage, "Cheap Mage", "a search that keeps the selected driver keeps the selection")
    ui.findSearchQuery = nil
    ui.findRatingFilter = "4"
    ui:Refresh()
    T.eq(ui.selectedMage, nil, "a rating filter that drops the selected driver clears the selection")
    ui.findRatingFilter = "3"
    ui.selectedMage = "Cheap Mage"
    ui.selectedPortal = "SW"
    ui:Refresh()
    T.eq(ui.selectedMage, "Cheap Mage", "a rating filter that keeps the selected driver keeps the selection")
    T.clean(world)
end)

T.test("beta.24: ride history renders all eight slots when many rides exist", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    client.env.MuberDB.outgoing = {}
    for index = 1, 12 do
        client.env.MuberDB.outgoing[#client.env.MuberDB.outgoing + 1] = {
            mage = "History Mage " .. index, portalCode = "SW", price = 1,
            status = "Accepted", reviewed = true, rating = 4, created = index,
        }
    end
    ui:SelectTab("stats")
    local shown = 0
    for _, label in ipairs(ui.statsExtraLines) do if label.shown then shown = shown + 1 end end
    T.eq(shown, 10, "all ten ride-history slots render when twelve rides exist")
    T.ok(ui.statsExtraLines[1].text:find("History Mage 1", 1, true), "the newest ride leads the history")
    T.clean(world)
end)

T.test("beta.24: the seed plants twenty outgoing rides for the history view", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    client.env.Muber.Seed.Apply()
    T.eq(#client.env.MuberDB.outgoing, 20, "the seed plants twenty outgoing rides")
    ui:SelectTab("stats")
    local shown = 0
    for _, label in ipairs(ui.statsExtraLines) do if label.shown then shown = shown + 1 end end
    T.eq(shown, 10, "the seeded history fills every ride-history slot")
    T.ok(ui.statsExtraLines[1].text:find("Al Bo", 1, true), "the seeded history leads with the latest ride")
    T.clean(world)
end)
