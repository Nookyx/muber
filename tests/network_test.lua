-- Network shell: channel join, chat filters, /muber debug, the offline
-- beacon, goodbye and disconnect behavior. Everything runs through the
-- module boundary.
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

T.test("/muber debug prints the secret not-found counters", function()
    -- The two secret counters must print inside the /muber debug branch, not
    -- only in the Network self-test report.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    client:systemSecretText("Some unreadable system line.")
    T.settle(world)
    T.ok((client.env.Muber.State.secretSystemMessages or 0) >= 1, "secret line counted")

    client.env.SlashCmdList.MUBER("debug")
    local secretSeen, suspected = false, false
    for _, text in ipairs(world:visibleTexts("Solo")) do
        if text:find("Unreadable (secret) system chat lines seen:", 1, true) then
            secretSeen = true
            T.ok(not text:find(": 0", 1, true), "counter prints its value, not zero")
        end
        if text:find("suspected not-found", 1, true) then suspected = true end
    end
    T.ok(secretSeen, "secret line counter printed by /muber debug")
    T.ok(suspected, "suspected not-found counter printed by /muber debug")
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

T.test("beacon whispers to a gone rider stop after one not-found", function()
    -- A rider that logged out must not keep receiving beacon whispers for the
    -- whole RiderKeep window: its first not-found line takes the name offline,
    -- and SendToRiders must then skip and drop the rider. Before the fix the
    -- module-local riders table was invisible to MarkOffline, so the heartbeat
    -- re-whispered the gone name every ~65 s (about 5 whispers in 300 s), each
    -- one provoking another not-found line.
    local world = T.newWorld()
    local provider = world:addClient("Beacon", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    T.ok(provider.env.Muber.Services.SetOnline(true))
    T.settle(world)

    -- "Gone Rider" is not a client in the world, so the harness answers every
    -- whisper to it with a not-found line: the response the fix keys on.
    local Beacons = provider.env.Muber.Net.Beacons
    Beacons.HeardQuery("Gone Rider", { "Q", "1", "A", "" }, "WHISPER")
    T.settle(world)

    -- Pack format is "K~V~..."; count D beacon whispers only. The H presence
    -- reply to the query is not a beacon and stays out of this count.
    local function beaconsTo(name)
        local count = 0
        for _, sent in ipairs(provider.sent) do
            if sent[3] == "WHISPER" and sent[4] == name and sent[2]:sub(1, 2) == "D~" then
                count = count + 1
            end
        end
        return count
    end
    T.eq(beaconsTo("Gone Rider"), 1, "the query reply beacon went out once")
    T.ok(provider.env.MuberDB.network.offline.gonerider, "the not-found line took the rider offline")

    -- The heartbeats fit several rounds in 300 s. Before the fix each one
    -- re-whispered the gone rider; after the fix the offline record suppresses
    -- all of them and the rider is dropped from the table.
    world:advance(300)
    T.eq(beaconsTo("Gone Rider"), 1, "no beacon whisper while the rider is offline")
    T.ok(not provider.env.Muber.State.riders.gonerider, "the gone rider was dropped from the rider table")
    T.clean(world)
end)

T.test("a rider's goodbye removes it from the rider table", function()
    -- A rider that sends its goodbye is telling every provider it is leaving.
    -- The provider must forget it as a rider, not only as a contact: before
    -- the fix only Presence.ReceiveGoodbye ran and the module-local riders
    -- table kept the name until RiderKeep expired, beaconing a client that
    -- had already left.
    local world = T.newWorld()
    local provider = world:addClient("Beacon", { spells = ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("Rider")
    T.settle(world)
    T.ok(provider.env.Muber.Services.SetOnline(true))
    T.settle(world)

    -- The rider queries the provider by whisper; the provider records it.
    -- Set up the inbound query at the Beacons boundary: Probe refuses a
    -- peer heard on the channel recently, which the provider's hello
    -- already did, so the whisper leg is exercised directly here.
    provider.env.Muber.Net.Beacons.HeardQuery("Test Rider", { "Q", "1", "A" }, "WHISPER")
    T.settle(world)
    T.ok(provider.env.Muber.State.riders.testrider, "the querying client is recorded as a rider")

    -- The rider turns presence off; its goodbye must also forget the rider.
    T.ok(rider.env.Muber.Net.Presence.SetEnabled(false))
    T.settle(world)
    T.ok(not provider.env.Muber.State.riders.testrider, "the goodbye forgot the rider")
    T.clean(world)
end)

T.test("goodbye whispers skip contacts not heard from recently", function()
    -- /muber disconnect once whispered a goodbye to every saved contact
    -- filtered only by the 14-day PeerTTL, so a contact saved in an earlier
    -- session and not heard from since login earned a not-found line. A
    -- contact gets a goodbye whisper only when it whispered us within
    -- GoodbyeFresh (1800 s).
    local world = T.newWorld()
    local client = world:addClient("Leaver")
    T.settle(world)

    local Discovery = client.env.Muber.Net.Discovery
    local Presence = client.env.Muber.Net.Presence
    local Util = client.env.Muber.Util
    local peers = client.env.MuberDB.network.peers

    T.ok(Discovery.RememberPeer("Fresh Pal", "Fresh Pal", "WHISPER"), "fresh contact seeded")
    T.ok(Discovery.RememberPeer("Stale Pal", "Stale Pal", "WHISPER"), "stale contact seeded")

    -- Age the stale contact 4000 s, past GoodbyeFresh (1800 s), on the epoch
    -- clock the freshness reader uses (UtilMod.Now() = time()), not the boot
    -- clock, so the age is exact and the assertion pins the real boundary.
    peers[Util.NameKey("Stale Pal")].seenAt = client.env.time() - 4000

    T.ok(Presence.SetEnabled(false))
    T.settle(world)

    -- Pack format is "K~V~..."; count G goodbye whispers only. The channel G
    -- (when the client is on MuberNet) is CHANNEL distribution and stays out.
    local function goodbyesTo(name)
        local count = 0
        for _, sent in ipairs(client.sent) do
            if sent[3] == "WHISPER" and sent[4] == name and sent[2]:sub(1, 2) == "G~" then
                count = count + 1
            end
        end
        return count
    end
    T.eq(goodbyesTo("Fresh Pal"), 1, "the fresh contact gets the goodbye")
    T.eq(goodbyesTo("Stale Pal"), 0, "the stale contact is not whispered")
    T.clean(world)
end)
T.test("disconnect leaves MuberNet and /muber on rejoins", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    T.ok(client.env.Muber.Transport.OnNetwork(), "the client starts on MuberNet")

    client.env.Muber.Services.Disconnect()
    T.ok(not client.env.Muber.Transport.OnNetwork(), "disconnect leaves MuberNet")
    T.eq(#client.channelList, 2, "the MuberNet channel entry is removed")

    -- The 5s maintenance ticker must not silently re-join while disconnected.
    T.settle(world)
    T.ok(not client.env.Muber.Transport.OnNetwork(), "the ticker does not re-join while disconnected")

    -- /muber on re-joins through the normal join path.
    client.env.SlashCmdList.MUBER("on")
    T.settle(world)
    T.ok(client.env.Muber.Transport.OnNetwork(), "/muber on re-joins MuberNet")
    T.clean(world)
end)
