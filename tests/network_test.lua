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

T.test("the not-found line for a Muber whisper is hidden from chat", function()
    -- Item 2: the beta.4 playtest leaked "No player named ..." lines for stale
    -- persisted peers. The suppression filter must be registered on the client
    -- and the client-generated line must never reach chat text, while the
    -- back-off bookkeeping still runs through the addon's own handler.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    local systemFilters = 0
    for _, entry in ipairs(client.messageFilters) do
        if entry.event == "CHAT_MSG_SYSTEM" then systemFilters = systemFilters + 1 end
    end
    T.eq(systemFilters, 1, "one CHAT_MSG_SYSTEM filter registered")

    local ok = client.env.Muber.Transport.SendWhisper("Ghost Peer", { "Q", "1", "A", "" }, "test:hidden")
    T.ok(ok, "whisper queued")
    T.settle(world)

    T.ok(client.env.MuberDB.network.offline.ghostpeer, "not-found back-off recorded")
    for _, text in ipairs(world:visibleTexts("Solo")) do
        T.ok(not text:find("No player named", 1, true), "not-found line suppressed: " .. text)
    end
    T.clean(world)
end)

T.test("a not-found line without a Muber whisper stays visible", function()
    -- Suppression is exact-match only: ordinary not-found messages (from the
    -- player's own whispers) must not be hidden.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    client:systemText("No player named 'Random Person' is currently playing.")
    T.settle(world)

    local found = false
    for _, text in ipairs(world:visibleTexts("Solo")) do
        if text:find("No player named 'Random Person'", 1, true) then found = true end
    end
    T.ok(found, "unrelated not-found line visible")
    T.clean(world)
end)

T.test("a secret not-found line after a Muber whisper is counted as suspected (item 13)", function()
    -- Beta.5 playtest: the player keeps seeing "No player named ..." lines.
    -- The engine-level investigation (canaccessvalue gate in Blizzard's
    -- ChatFrameFilters ApplyFilter wrapper) says a secret-argument line can
    -- never be suppressed addon-side, so MarkOffline never runs and the peer
    -- keeps being re-probed. This test pins the diagnostics that confirm the
    -- hypothesis in the field: the suspected counter increments, the line
    -- stays visible (no filter can see it), and the peer is NOT marked
    -- offline.
    local world = T.newWorld()
    local client = world:addClient("Solo", { secretNotFound = true })
    T.settle(world)

    local ok = client.env.Muber.Transport.SendWhisper("Ghost Peer", { "Q", "1", "A", "" }, "test:secret")
    T.ok(ok, "whisper queued")
    T.settle(world)

    T.eq(client.env.Muber.State.secretNotFoundSuspected, 1, "suspected not-found counted")
    T.ok((client.env.Muber.State.secretSystemMessages or 0) >= 1, "secret line counted")
    T.ok(not client.env.MuberDB.network.offline.ghostpeer, "peer NOT marked offline (line unreadable)")
    local found = false
    for _, text in ipairs(world:visibleTexts("Solo")) do
        if text:find("No player named 'Ghost Peer'", 1, true) then found = true end
    end
    T.ok(found, "secret line visible: filters cannot suppress it")
    T.clean(world)
end)

T.test("a secret system line without a recent Muber whisper is not suspected (item 13)", function()
    -- The counter must stay zero for secret lines that are not correlated
    -- with a Muber whisper window, so /muber debug can tell suspected
    -- not-found responses apart from unrelated secret lines.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    client:systemSecretText("Some other system message.")
    T.settle(world)

    T.eq(client.env.Muber.State.secretSystemMessages, 1, "secret line counted")
    T.ok(not client.env.Muber.State.secretNotFoundSuspected, "no suspicion without a whisper")
    T.clean(world)
end)

T.test("InstallFilters retries from the maintenance ticker after a failure", function()
    -- Hardening: a failed install (API missing or throwing) is counted and
    -- retried by the 5s maintenance ticker instead of being marked done.
    local world = T.newWorld()
    local client = world:addClient("Flaky", { chatFiltersThrow = true })
    T.settle(world)

    local Transport = client.env.Muber.Transport
    T.eq(Transport.filtersInstalled, false, "not installed while the API throws")
    T.ok(Transport.filterInstallAttempts >= 1, "install attempted")
    T.ok(Transport.filterInstallFailures >= 1, "failure counted")

    -- Repair the API the way a late UI load would, then let the ticker retry.
    client.env.ChatFrame_AddMessageEventFilter = function(event, fn)
        for _, entry in ipairs(client.messageFilters) do
            if entry.event == event and entry.fn == fn then return end
        end
        client.messageFilters[#client.messageFilters + 1] = { event = event, fn = fn }
    end
    world:advance(6)
    T.eq(Transport.filtersInstalled, true, "installed on the retry tick")
    T.clean(world)
end)

T.test("InstallFilters survives a client without the filter API", function()
    local world = T.newWorld()
    local client = world:addClient("Ancient", { noChatFilters = true })
    T.settle(world)

    local Transport = client.env.Muber.Transport
    T.eq(Transport.filtersInstalled, false, "not installed without the API")
    T.ok(Transport.filterInstallFailures >= 1, "missing API counted as a failure")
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