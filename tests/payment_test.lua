-- W-12: payment crediting only plausibly matches the agreed price.

local T = ...

local function seedBooking(client, price)
    client.env.MuberDB.incoming = {
        { customer = "Rider One", portalCode = "SW", price = price, status = "Accepted" },
        { customer = "Rider Two", portalCode = "IF", price = 5, status = "Accepted" },
    }
    client.env.Muber.Services.WatchMoneyReset()
end

T.test("W-12: an implausible delta credits no booking", function()
    local world = T.newWorld()
    local client = world:addClient("Mage", { money = 100000 })
    T.settle(world)
    seedBooking(client, 1)
    client:addMoney(40000) -- 4g against 1g and 5g bookings: outside 0.5-1.5x both? 4/5=0.8 -> matches second
    T.ok(client.env.MuberDB.incoming[2].paidAt ~= nil, "4g plausibly pays the 5g booking")
    T.ok(client.env.MuberDB.incoming[1].paidAt == nil, "the 1g booking is not credited by a 4g delta")
    client:addMoney(100) -- 0.01g: implausible for both
    T.ok(client.env.MuberDB.incoming[1].paidAt == nil, "a dust delta credits nothing")
    T.clean(world)
end)

T.test("W-12: the closest price match wins", function()
    local world = T.newWorld()
    local client = world:addClient("Mage", { money = 0 })
    T.settle(world)
    seedBooking(client, 2)
    client:addMoney(19000) -- 1.9g: ratio 0.95 to 2g, 0.38 to 5g
    T.ok(client.env.MuberDB.incoming[1].paidAt ~= nil, "1.9g pays the 2g booking")
    T.ok(client.env.MuberDB.incoming[2].paidAt == nil, "the 5g booking stays unpaid")
    T.clean(world)
end)
