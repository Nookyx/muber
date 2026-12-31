-- Shared test helpers, loaded by tests/run.lua before the test
-- files and passed as their second vararg (local T, H = ...).
-- Only the byte-identical copies that several files carried are
-- lifted here; a helper must not change any assertion, so each
-- migration is verified by the full suite after it lands.

local T = ...

local H = {}

-- Re-export the harness settle so helpers that settle a world do
-- not need the harness table threaded through every call.
H.settle = T.settle

-- Alliance driver with the three portals the seed listings offer.
H.ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 } -- Portal: SW, IF, DN

-- Open the main window for an already-created client.
function H.openWindow(client)
    client.env.SlashCmdList.MUBERX("")
    return client.env.MuberX.UI
end

-- Create a client, settle, and open its window.
function H.openWindowClient(world, name, opts)
    local client = world:addClient(name or "Solo", opts or {})
    H.settle(world)
    client.env.SlashCmdList.MUBERX("")
    return client, client.env.MuberX.UI
end

-- Create a client with a saved appearance, settle, and open its
-- window. Returns the client and the UI table.
function H.openAppearance(world, appearance, opts)
    opts = opts or {}
    opts.db = opts.db or {}
    opts.db.settings = opts.db.settings or {}
    opts.db.settings.appearance = appearance
    local client = world:addClient("Solo", opts)
    H.settle(world)
    client.env.SlashCmdList.MUBERX("")
    return client, client.env.MuberX.UI
end

-- Inject listings directly (the beacon path is covered by the
-- network tests), replacing any previous injections so each
-- scenario starts clean; each needs a fresh `seen` so TTL
-- pruning keeps them.
function H.injectListings(client, listings)
    local NS = client.env.MuberX
    local Util = NS.Util
    NS.State.listings = {}
    for _, listing in ipairs(listings) do
        local entry = {}
        for key, value in pairs(listing) do entry[key] = value end
        entry.name = listing.name
        entry.zone = listing.zone or "Stormwind City"
        entry.seen = Util.Now()
        NS.State.listings[Util.NameKey(listing.name)] = entry
    end
end

-- Seed two accepted incoming bookings at the given price, ready
-- for the money-watch payment matching tests.
function H.seedBooking(client, price)
    client.env.MuberXDB.incoming = {
        { rider = "Rider One", portalCode = "SW", price = price, status = "Accepted" },
        { rider = "Rider Two", portalCode = "IF", price = 5, status = "Accepted" },
    }
    client.env.MuberX.Services.WatchMoneyReset()
end

return H
