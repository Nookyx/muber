-- MUB-133: the default price 0 shows FREE, the free-portals check sets
-- the default price field to 0 (and restores it), and Muber Eats gets
-- a default price and a free checkbox mirroring the portal line.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 } -- Portal: SW, IF, DN

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

T.test("MUB-133: checking free portals sets the default price to 0 and restores it", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local Services = client.env.Muber.Services
    local db = client.env.MuberDB

    T.eq(db.eatsDefaultPrice, 1, "the eats default price starts at 1")
    T.eq(db.eatsFree, false, "eats free mode starts off")

    db.defaultPrice = 2.5
    Services.SetFree(true)
    T.eq(db.defaultPrice, 0, "checking free portals sets the default price to 0")
    Services.SetFree(false)
    T.eq(db.defaultPrice, 2.5, "unchecking free portals restores the previous default")

    Services.SetEatsFree(true)
    T.eq(db.eatsDefaultPrice, 0, "checking free Muber Eats sets the eats default to 0")
    Services.SetEatsFree(false)
    T.eq(db.eatsDefaultPrice, 1, "unchecking free Muber Eats restores the previous default")
    T.clean(world)
end)

T.test("MUB-133: EatsPrice falls back to the eats default, the wire follows", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local Services = client.env.Muber.Services
    local Beacons = client.env.Muber.Net.Beacons
    local db = client.env.MuberDB

    db.foodPrice = "2"
    T.eq(Services.EatsPrice("food"), "2", "an own food price wins over the default")
    db.foodPrice = ""
    T.eq(Services.EatsPrice("food"), 1, "an empty food price falls back to the eats default")
    T.ok(Services.SetEatsDefaultPrice("3"), "SetEatsDefaultPrice applies")
    T.eq(db.eatsDefaultPrice, 3, "the eats default price commits")
    T.eq(Services.EatsPrice("food"), 3, "the new default feeds the fallback")
    db.waterPrice = "0"
    T.eq(Services.EatsPrice("water"), "0", "an own free water price reads through")

    Services.SetMuberEats("food", true)
    Services.SetMuberEats("water", true)
    local beacon = Beacons.BuildBeacon()
    T.ok(beacon, "an online mage with offers builds a beacon")
    T.eq(beacon[8], "3", "the food field rides the eats default, not 0")
    T.eq(beacon[9], "0", "the water field rides its own free price")
    T.clean(world)
end)

T.test("MUB-133: the default-price row shows FREE at 0 and the free check drives the field", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local db = client.env.MuberDB
    local ui = openWindow(client)
    ui:SelectTab("portals")

    T.ok(ui.defaultPriceGLabel.shown, "the g suffix shows for a paid default")
    T.ok(not ui.defaultFreeLabel.shown, "no FREE marker for a paid default")

    ui.defaultPriceEdit:SetText("0")
    ui.defaultPriceEdit:RunScript("OnEditFocusLost")
    T.eq(db.defaultPrice, 0, "the default price commits to 0")
    T.ok(ui.defaultFreeLabel.shown, "a 0 default replaces the g with FREE")
    T.ok(not ui.defaultPriceGLabel.shown, "the g hides at a 0 default")
    T.ok(ui.defaultFreeLabel.points[1][1] == "LEFT" and ui.defaultFreeLabel.points[1][2] == ui.defaultPriceEdit,
        "the default FREE marker anchors LEFT to its box")

    ui.defaultPriceEdit:SetText("2")
    ui.defaultPriceEdit:RunScript("OnEditFocusLost")
    T.eq(db.defaultPrice, 2, "the default price returns to 2")
    ui.freeCheck:RunScript("OnClick")
    T.eq(db.defaultPrice, 0, "checking free portals sets the default field to 0")
    T.eq(ui.defaultPriceEdit:GetText(), "0", "the default box shows 0 while free")
    ui.freeCheck:RunScript("OnClick")
    T.eq(db.defaultPrice, 2, "unchecking free portals restores the previous default")
    T.eq(ui.defaultPriceEdit:GetText(), "2", "the default box shows the restored default")
    T.clean(world)
end)

T.test("MUB-133: the Muber Eats default/free line mirrors the portal line", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local Services = client.env.Muber.Services
    local db = client.env.MuberDB
    local ui = openWindow(client)
    ui:SelectTab("portals")

    T.eq(ui.eatsDefaultCoin.points[1][4], 634, "the eats coin fronts the right column")
    T.eq(ui.eatsDefaultCoin.points[1][5], -507, "the eats default line sits one gap below the water row")
    T.eq(ui.eatsDefaultEdit.points[1][4], 746, "the eats default box aligns with the food/water boxes")
    T.eq(ui.eatsDefaultEdit.points[1][5], -507, "the eats default box sits on the line")
    T.eq(ui.eatsDefaultFreeLabel.points[1][2], ui.eatsDefaultEdit, "the eats default FREE marker anchors to its box")
    T.eq(ui.eatsFreeCheck.points[1][4], 848, "the eats free check clears the FREE label")
    T.eq(ui.eatsFreeCheck.points[1][5], -507, "the eats free check sits on the line")
    T.eq(ui.freeCheck.points[1][4], 244, "the portal free check clears the default FREE label")
    T.eq(ui.eatsFreeLabel.points[1][2], ui.eatsFreeCheck, "the eats free label anchors LEFT to its check")

    -- An empty food price falls back to the eats default: at default 0
    -- the offer reads free even with the box empty.
    Services.SetEatsFree(true)
    Services.SetMuberEats("food", true)
    ui:Refresh()
    T.ok(ui.foodFreeLabel.shown, "an empty food price reads free at a 0 eats default")
    T.ok(not ui.foodGLabel.shown, "the food g yields to FREE at a 0 eats default")
    T.ok(ui.eatsDefaultFreeLabel.shown, "the eats default row reads FREE at 0")
    T.ok(not ui.eatsDefaultGLabel.shown, "the eats default g hides at 0")
    Services.SetEatsFree(false)
    ui:Refresh()
    T.ok(not ui.foodFreeLabel.shown, "restoring the eats default drops the food FREE marker")
    T.ok(ui.foodGLabel.shown, "the food g returns with a paid default")
    T.clean(world)
end)
