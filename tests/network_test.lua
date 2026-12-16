-- Two-client network scenario: discovery, listing and a full booking exchange,
-- plus the whisper not-found path. Everything runs through the module boundary.
local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 } -- Portal: SW, IF, DN

T.test("clients join MuberNet automatically", function()
    local world = T.newWorld()
    local mage = world:addClient("A")
    local peer = world:addClient("B")
    T.settle(world)

    for _, client in ipairs({ mage, peer }) do
        T.eq(#client.channelList, 3, "three channels joined")
        T.eq(client.channelList[3][2], "MuberNet")
        -- The hidden channel is distinct from Wuber's.
        T.eq(client.env.Muber.NetworkChannel, "MuberNet")
        T.eq(client.env.Muber.AddonMessagePrefix, "MUBER")
    end
    T.clean(world)
end)

T.test("online mage is listed for a peer, and a booking round-trips", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)

    -- The mage goes online and advertises.
    local mageServices = mage.env.Muber.Services
    T.ok(mageServices.SetOnline(true))
    T.eq(mage.env.MuberDB.online, true)
    T.settle(world)

    -- The customer hears the D beacon and records a listing.
    local listings = customer.env.Muber.State.listings
    T.ok(listings and listings.testa, "customer saw the mage's listing")
    local listing = listings.testa
    T.eq(listing.name, "Test A")
    T.ok(listing.prices.SW ~= nil, "listing advertises Stormwind")

    -- The customer books Stormwind with a 5g offer.
    local customerServices = customer.env.Muber.Services
    T.ok(customerServices.RequestPortal("Test A", "SW", 5))
    T.settle(world)

    -- The mage has a new incoming request.
    local incoming = mage.env.MuberDB.incoming
    T.eq(#incoming, 1)
    T.eq(incoming[1].customer, "Test B")
    T.eq(incoming[1].portalCode, "SW")
    T.eq(incoming[1].tip, 5)
    T.eq(incoming[1].status, "New")

    -- The mage accepts; the customer's outgoing request updates.
    T.ok(mageServices.ReplyToRequest(1, true))
    T.settle(world)

    local outgoing = customer.env.MuberDB.outgoing
    T.eq(#outgoing, 1)
    T.eq(outgoing[1].mage, "Test A")
    T.eq(outgoing[1].status, "Accepted")
    T.clean(world)
end)

T.test("booking a portal the mage does not list is refused", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)

    mage.env.Muber.Services.SetOnline(true)
    T.settle(world)

    -- Undercity (11418) is Horde-only; the Alliance mage never lists it.
    local ok = customer.env.Muber.Services.RequestPortal("Test A", "UC", 5)
    T.ok(not ok, "request for an unlisted destination fails")
    T.eq(#customer.env.MuberDB.outgoing, 0)
    T.clean(world)
end)

T.test("whisper to an unknown player records a not-found back-off", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    local Transport = client.env.Muber.Transport
    local ok = Transport.SendWhisper("Ghost Peer", { "Q", "1", "A", "" }, "test:notfound")
    T.ok(ok, "whisper was queued")
    T.settle(world)

    local db = client.env.MuberDB
    local entry = db.network.offline.ghostpeer
    T.ok(entry, "not-found peer recorded in the offline table")
    T.eq(entry.reason, "NOT_FOUND")
    T.ok(client.env.Muber.State.offlineEvents >= 1, "offline event counted")
    T.clean(world)
end)

T.test("offline beacon removes the listing", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)

    mage.env.Muber.Services.SetOnline(true)
    T.settle(world)
    T.ok(customer.env.Muber.State.listings.testa, "listing present before offline")

    -- Going offline broadcasts X and clears the local online flag.
    mage.env.Muber.Services.SetOnline(false)
    T.settle(world)

    T.eq(mage.env.MuberDB.online, false)
    T.eq(customer.env.Muber.State.listings.testa, nil)
    T.clean(world)
end)