-- Muber Eats prices are quoted at request time: the R packet carries
-- the listing's advertised food/water prices, so a pending row and the
-- accept total use the prices the rider was quoted, not the driver's
-- current settings.

local T, H = ...

T.test("a request quotes the listing's eats prices, frozen against later price changes", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)
    local mageServices = mage.env.Muber.Services
    T.ok(mageServices.SetOnline(true))
    mageServices.SetMuberEats("food", true)
    mageServices.SetMuberEats("water", true)
    mageServices.SetMuberEatsPrice("food", "2")
    mageServices.SetMuberEatsPrice("water", "1")
    T.settle(world)

    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "SW", "FW"))
    T.settle(world)
    local incoming = mage.env.MuberDB.incoming[1]
    T.eq(incoming.muberEats, "FW", "the incoming record carries the eats flag")
    T.eq(incoming.quotedEatsPrices and incoming.quotedEatsPrices.food, 2, "the incoming record quotes the food price")
    T.eq(incoming.quotedEatsPrices and incoming.quotedEatsPrices.water, 1, "the incoming record quotes the water price")
    T.eq(customer.env.MuberDB.outgoing[1].quotedEatsPrices and customer.env.MuberDB.outgoing[1].quotedEatsPrices.food, 2, "the outgoing record quotes the food price")

    -- The driver retunes eats prices after the request lands.
    mageServices.SetMuberEatsPrice("food", "9")
    mageServices.SetMuberEatsPrice("water", "8")
    T.settle(world)
    T.eq(mage.env.MuberDB.incoming[1].quotedEatsPrices.food, 2, "the quoted food price survives the retune")
    T.eq(mage.env.MuberDB.incoming[1].quotedEatsPrices.water, 1, "the quoted water price survives the retune")

    local ui = H.openWindow(mage)
    ui:SelectTab("portals")
    ui:Refresh()
    local label = ui.requestRows[1].label.text
    T.ok(label:find("+ food", 1, true) and label:find("2g", 1, true), "the pending row shows the quoted food price")
    T.ok(label:find("+ water", 1, true) and label:find("1g", 1, true), "the pending row shows the quoted water price")
    T.ok(label:find("Total:", 1, true) and label:find("4g", 1, true), "the pending row totals portal plus quoted eats")

    T.ok(mageServices.ReplyToRequest(1, true))
    T.settle(world)
    T.ok(mage.plainChats[1].text:find("4g", 1, true), "the accept whisper states the quoted total, not the retuned one")
    T.eq(mage.env.MuberDB.incoming[1].acceptedTotal, 4, "the acceptance snapshot freezes the quoted total")
    T.clean(world)
end)

T.test("the eats default price quotes too: setting it free after the request does not move the pending row", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)
    local mageServices = mage.env.Muber.Services
    T.ok(mageServices.SetOnline(true))
    -- Empty own price boxes: both eats ride the 1g default.
    mageServices.SetMuberEats("food", true)
    mageServices.SetMuberEats("water", true)
    T.settle(world)

    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "SW", "FW"))
    T.settle(world)
    T.eq(mage.env.MuberDB.incoming[1].quotedEatsPrices.food, 1, "the default food price quotes onto the record")
    T.eq(mage.env.MuberDB.incoming[1].quotedEatsPrices.water, 1, "the default water price quotes onto the record")

    -- The driver makes the default free after the request lands.
    mageServices.SetEatsFree(true)
    T.settle(world)
    T.eq(mage.env.MuberDB.eatsDefaultPrice, 0, "the default is now free")
    T.eq(mage.env.MuberDB.incoming[1].quotedEatsPrices.food, 1, "the quote survives the free switch")

    local ui = H.openWindow(mage)
    ui:SelectTab("portals")
    ui:Refresh()
    local label = ui.requestRows[1].label.text
    T.ok(label:find("+ food", 1, true) and label:find("1g", 1, true), "the pending row still charges the quoted food price")
    T.ok(not label:find("FREE", 1, true), "the pending row does not flip to FREE")
    T.ok(label:find("Total:", 1, true) and label:find("3g", 1, true), "the pending row totals portal plus quoted eats")

    T.ok(mageServices.ReplyToRequest(1, true))
    T.settle(world)
    T.ok(mage.plainChats[1].text:find("3g", 1, true), "the accept whisper states the quoted total")
    T.clean(world)
end)

T.test("a portal price change after the request does not move the pending row", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)
    local mageServices = mage.env.Muber.Services
    T.ok(mageServices.SetOnline(true))
    T.ok(mageServices.SetPrice("SW", 5))
    T.settle(world)

    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(mage.env.MuberDB.incoming[1].price, 5, "the incoming record stores the price at request time")

    T.ok(mageServices.SetPrice("SW", 9))
    T.settle(world)
    T.eq(mage.env.MuberDB.incoming[1].price, 5, "the stored portal price survives the retune")

    local ui = H.openWindow(mage)
    ui:SelectTab("portals")
    ui:Refresh()
    local label = ui.requestRows[1].label.text
    T.ok(label:find("5g", 1, true), "the pending row still shows the price at request time")
    T.ok(not label:find("9g", 1, true), "the pending row does not follow the retuned price")
    T.clean(world)
end)

T.test("a plain request carries no quoted eats prices", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)
    T.ok(mage.env.Muber.Services.SetOnline(true))
    T.settle(world)
    T.ok(customer.env.Muber.Services.RequestPortal("Test A", "SW"))
    T.settle(world)
    T.eq(mage.env.MuberDB.incoming[1].quotedEatsPrices, nil, "no eats flag means no quote")
    T.clean(world)
end)
