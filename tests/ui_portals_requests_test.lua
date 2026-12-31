-- Incoming request rows: a 0g portal price renders green FREE
-- and each requested Muber Eats shows the driver's own price.

local T, H = ...


local function inject(db, rider, portalCode, price, muberxXEats)
    db.incoming[#db.incoming + 1] = {
        rider = rider, portalCode = portalCode, price = price,
        status = "New", transport = "ADDON", muberxXEats = muberxXEats,
        created = 0,
    }
end

T.test("a 0g request renders green FREE, a paid one keeps golden gold", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local NS = client.env.MuberX
    local db = client.env.MuberXDB
    inject(db, "Free Rider", "SW", 0)
    inject(db, "Paid Rider", "IF", 5)
    local ui = H.openWindow(client)
    ui:SelectTab("offerRides")
    ui:Refresh()

    local freeText = ui.requestRows[1].label.text
    T.ok(freeText:find(NS.Theme.PositiveCode() .. "FREE", 1, true), "a 0g portal price renders green FREE")
    T.ok(not freeText:find("0g", 1, true), "a 0g portal price never renders a golden 0g")
    local paidText = ui.requestRows[2].label.text
    T.ok(paidText:find(NS.Constants.GoldCode .. "5g", 1, true), "a paid portal price stays golden")
    T.ok(not paidText:find("FREE", 1, true), "a paid request carries no FREE marker")
    T.clean(world)
end)

T.test("the row shows the total gold price before the buttons", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local NS = client.env.MuberX
    local db = client.env.MuberXDB
    db.foodPrice = "2"
    db.waterPrice = "1"
    inject(db, "Eats Rider", "SW", 3, "FW")
    local ui = H.openWindow(client)
    ui:SelectTab("offerRides")
    ui:Refresh()

    local text = ui.requestRows[1].label.text
    T.ok(text:find("Total:", 1, true), "the row carries a total")
    T.ok(text:find(NS.Constants.GoldCode .. "6g", 1, true), "the total is portal plus food plus water")
    local row = ui.requestRows[1]
    T.eq(row.ratingIcon.points[1][2], row.label, "the rating star follows the label, not a fixed x")
    T.eq(row.ratingText.points[1][2], row.ratingIcon, "the rating text follows the star")
    T.eq(row.accept.points[1][1], "LEFT", "Accept anchors to the rating text edge")
    T.eq(row.accept.points[1][2], row.ratingText, "Accept follows the star pair on pending rows, not a fixed x")
    T.eq(row.accept.points[1][3], "RIGHT", "Accept sits right of the rating text")
    T.eq(row.accept.points[1][4], 12, "Accept sits 12px after the rating text")
    T.eq(row.accept.points[1][5], 0, "Accept rides the rating text's vertical centre")
    T.eq(row.decline.points[1][2], row.accept, "Decline chains to Accept")
    T.eq(row.decline.points[1][4], 8, "Decline follows Accept at a fixed gap")
    T.clean(world)
end)

T.test("a request whose total is zero shows a green FREE total", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local NS = client.env.MuberX
    local db = client.env.MuberXDB
    db.eatsDefaultPrice = 0
    inject(db, "Free Rider", "SW", 0, "FW")
    local ui = H.openWindow(client)
    ui:SelectTab("offerRides")
    ui:Refresh()
    local text = ui.requestRows[1].label.text
    T.ok(text:find("Total:", 1, true), "a free request still carries a total")
    T.ok(text:find(NS.Theme.PositiveCode() .. "FREE", 1, true), "a zero total renders green FREE")
    T.clean(world)
end)

T.test("requested food and water show the driver's own prices", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local NS = client.env.MuberX
    local db = client.env.MuberXDB
    db.foodPrice = "2"
    db.waterPrice = "0"
    inject(db, "Eats Rider", "SW", 3, "FW")
    inject(db, "Water Rider", "IF", 3, "W")
    local ui = H.openWindow(client)
    ui:SelectTab("offerRides")
    ui:Refresh()

    local text = ui.requestRows[1].label.text
    T.ok(text:find(NS.Constants.GoldCode .. "2g", 1, true), "food shows its gold price")
    T.ok(text:find(NS.Theme.PositiveCode() .. "FREE", 1, true), "free water shows green FREE")
    local waterText = ui.requestRows[2].label.text
    T.ok(waterText:find("FREE", 1, true), "a water-only request shows the free marker")
    T.ok(not waterText:find("food", 1, true), "a water-only request names no food")
    T.clean(world)
end)
