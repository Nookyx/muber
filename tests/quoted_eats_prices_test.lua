-- Muber Eats prices are quoted at request time: the R packet carries
-- the listing's advertised food/water prices, so a pending row and the
-- accept total use the prices the rider was quoted, not the driver's
-- current settings.

local T, H = ...

T.test("a request quotes the listing's eats prices, frozen against later price changes", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    local driverServices = driver.env.MuberX.Services
    T.ok(driverServices.SetOnline(true))
    driverServices.SetMuberXEats("food", true)
    driverServices.SetMuberXEats("water", true)
    driverServices.SetMuberXEatsPrice("food", "2")
    driverServices.SetMuberXEatsPrice("water", "1")
    T.settle(world)

    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW", "FW"))
    T.settle(world)
    local incoming = driver.env.MuberXDB.incoming[1]
    T.eq(incoming.muberxXEats, "FW", "the incoming record carries the eats flag")
    T.eq(incoming.quotedEatsPrices and incoming.quotedEatsPrices.food, 2, "the incoming record quotes the food price")
    T.eq(incoming.quotedEatsPrices and incoming.quotedEatsPrices.water, 1, "the incoming record quotes the water price")
    T.eq(rider.env.MuberXDB.outgoing[1].quotedEatsPrices and rider.env.MuberXDB.outgoing[1].quotedEatsPrices.food, 2, "the outgoing record quotes the food price")

    -- The driver retunes eats prices after the request lands.
    driverServices.SetMuberXEatsPrice("food", "9")
    driverServices.SetMuberXEatsPrice("water", "8")
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].quotedEatsPrices.food, 2, "the quoted food price survives the retune")
    T.eq(driver.env.MuberXDB.incoming[1].quotedEatsPrices.water, 1, "the quoted water price survives the retune")

    local ui = H.openWindow(driver)
    ui:SelectTab("offerRides")
    ui:Refresh()
    local label = ui.requestRows[1].label.text
    T.ok(label:find("+ food", 1, true) and label:find("2g", 1, true), "the pending row shows the quoted food price")
    T.ok(label:find("+ water", 1, true) and label:find("1g", 1, true), "the pending row shows the quoted water price")
    T.ok(label:find("Total:", 1, true) and label:find("4g", 1, true), "the pending row totals portal plus quoted eats")

    T.ok(driverServices.ReplyToRequest(1, true))
    T.settle(world)
    T.ok(driver.plainChats[1].text:find("4g", 1, true), "the accept whisper states the quoted total, not the retuned one")
    T.eq(driver.env.MuberXDB.incoming[1].acceptedTotal, 4, "the acceptance snapshot freezes the quoted total")
    T.clean(world)
end)

T.test("the eats default price quotes too: setting it free after the request does not move the pending row", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    local driverServices = driver.env.MuberX.Services
    T.ok(driverServices.SetOnline(true))
    -- Empty own price boxes: both eats ride the 1g default.
    driverServices.SetMuberXEats("food", true)
    driverServices.SetMuberXEats("water", true)
    T.settle(world)

    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW", "FW"))
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].quotedEatsPrices.food, 1, "the default food price quotes onto the record")
    T.eq(driver.env.MuberXDB.incoming[1].quotedEatsPrices.water, 1, "the default water price quotes onto the record")

    -- The driver makes the default free after the request lands.
    driverServices.SetEatsFree(true)
    T.settle(world)
    T.eq(driver.env.MuberXDB.eatsDefaultPrice, 0, "the default is now free")
    T.eq(driver.env.MuberXDB.incoming[1].quotedEatsPrices.food, 1, "the quote survives the free switch")

    local ui = H.openWindow(driver)
    ui:SelectTab("offerRides")
    ui:Refresh()
    local label = ui.requestRows[1].label.text
    T.ok(label:find("+ food", 1, true) and label:find("1g", 1, true), "the pending row still charges the quoted food price")
    T.ok(not label:find("FREE", 1, true), "the pending row does not flip to FREE")
    T.ok(label:find("Total:", 1, true) and label:find("3g", 1, true), "the pending row totals portal plus quoted eats")

    T.ok(driverServices.ReplyToRequest(1, true))
    T.settle(world)
    T.ok(driver.plainChats[1].text:find("3g", 1, true), "the accept whisper states the quoted total")
    T.clean(world)
end)

T.test("a portal price change after the request does not move the pending row", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    local driverServices = driver.env.MuberX.Services
    T.ok(driverServices.SetOnline(true))
    T.ok(driverServices.SetPrice("SW", 5))
    T.settle(world)

    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].price, 5, "the incoming record stores the price at request time")

    T.ok(driverServices.SetPrice("SW", 9))
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].price, 5, "the stored portal price survives the retune")

    local ui = H.openWindow(driver)
    ui:SelectTab("offerRides")
    ui:Refresh()
    local label = ui.requestRows[1].label.text
    T.ok(label:find("5g", 1, true), "the pending row still shows the price at request time")
    T.ok(not label:find("9g", 1, true), "the pending row does not follow the retuned price")
    T.clean(world)
end)

T.test("a plain request carries no quoted eats prices", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    T.ok(driver.env.MuberX.Services.SetOnline(true))
    T.settle(world)
    T.ok(rider.env.MuberX.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(driver.env.MuberXDB.incoming[1].quotedEatsPrices, nil, "no eats flag means no quote")
    T.clean(world)
end)
