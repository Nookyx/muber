-- Incoming request rows (MUB-132): a 0g portal price renders green FREE
-- and each requested Muber Eats shows the driver's own price.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 } -- Portal: SW, IF, DN

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

local function inject(db, customer, portalCode, price, muberEats)
    db.incoming[#db.incoming + 1] = {
        customer = customer, portalCode = portalCode, price = price,
        status = "New", transport = "ADDON", muberEats = muberEats,
        created = 0,
    }
end

T.test("MUB-132: a 0g request renders green FREE, a paid one keeps golden gold", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local NS = client.env.Muber
    local db = client.env.MuberDB
    inject(db, "Free Rider", "SW", 0)
    inject(db, "Paid Rider", "IF", 5)
    local ui = openWindow(client)
    ui:SelectTab("portals")
    ui:Refresh()

    local freeText = ui.requestRows[1].label.text
    T.ok(freeText:find(NS.Theme.PositiveCode() .. "FREE", 1, true), "a 0g portal price renders green FREE")
    T.ok(not freeText:find("0g", 1, true), "a 0g portal price never renders a golden 0g")
    local paidText = ui.requestRows[2].label.text
    T.ok(paidText:find(NS.Constants.GoldCode .. "5g", 1, true), "a paid portal price stays golden")
    T.ok(not paidText:find("FREE", 1, true), "a paid request carries no FREE marker")
    T.clean(world)
end)

T.test("MUB-132: requested food and water show the driver's own prices", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local NS = client.env.Muber
    local db = client.env.MuberDB
    db.foodPrice = "2"
    db.waterPrice = "0"
    inject(db, "Eats Rider", "SW", 3, "FW")
    inject(db, "Water Rider", "IF", 3, "W")
    local ui = openWindow(client)
    ui:SelectTab("portals")
    ui:Refresh()

    local text = ui.requestRows[1].label.text
    T.ok(text:find(NS.Constants.GoldCode .. "2g", 1, true), "food shows its gold price")
    T.ok(text:find(NS.Theme.PositiveCode() .. "FREE", 1, true), "free water shows green FREE")
    local waterText = ui.requestRows[2].label.text
    T.ok(waterText:find("FREE", 1, true), "a water-only request shows the free marker")
    T.ok(not waterText:find("food", 1, true), "a water-only request names no food")
    T.clean(world)
end)
