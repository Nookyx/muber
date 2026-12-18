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
    -- The beta.4 playtest leaked "No player named ..." lines for stale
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

T.test("a secret not-found line after a Muber whisper is counted as suspected", function()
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

T.test("a secret system line without a recent Muber whisper is not suspected", function()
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

T.test("beta.9: a readable not-found line with no recent whisper is counted and recorded", function()
    -- The beta.8 playtest read 0 on both secret counters while the visible
    -- not-found lines kept arriving, so the parked "secret value" premise is
    -- unconfirmed in the field. These diagnostics capture what CHAT_MSG_SYSTEM
    -- actually delivers: every line counted, and the last few recorded with
    -- their issecretvalue verdict and, when plain, a short excerpt. A
    -- not-found-shaped line that matches no recent whisper is counted
    -- separately, which pins the failure between wording and whisper window.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    client:systemText("No player named 'Random Person' is currently playing.")
    T.settle(world)

    local state = client.env.Muber.State
    T.eq(state.systemMessagesSeen, 1, "delivered system line counted")
    T.eq(state.notFoundPatternUnmatched, 1, "not-found-shaped line without a whisper counted")
    local log = state.systemLineLog
    T.eq(type(log), "table", "ring buffer created")
    T.eq(#log, 1, "one line recorded")
    T.eq(log[1].verdict, "plain", "readable line verdict recorded")
    T.ok(log[1].text:find("No player named 'Random Person'", 1, true),
        "readable excerpt recorded: " .. tostring(log[1].text))
    T.clean(world)
end)

T.test("beta.9: a secret line is recorded as secret without storing its value", function()
    -- Secret-values rule: never store a secret. The ring buffer keeps the
    -- issecretvalue verdict and a literal marker, never the value itself.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    client:systemSecretText("No player named 'Ghost Peer' is currently playing.")
    T.settle(world)

    local state = client.env.Muber.State
    T.eq(state.systemMessagesSeen, 1, "delivered system line counted")
    T.eq(state.secretSystemMessages, 1, "secret line counted")
    local log = state.systemLineLog
    T.eq(#log, 1, "one line recorded")
    T.eq(log[1].verdict, "secret", "secret verdict recorded")
    T.eq(log[1].text, "<secret>", "secret value never stored, only the verdict")
    T.clean(world)
end)

T.test("beta.9: the system-line ring buffer keeps only the last 12 lines", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    for index = 1, 15 do
        client:systemText("System line number " .. index .. ".")
    end
    T.settle(world)

    local state = client.env.Muber.State
    local log = state.systemLineLog
    T.eq(#log, 12, "ring buffer capped at 12")
    T.eq(log[1].text, "System line number 4.", "oldest lines dropped first")
    T.eq(log[12].text, "System line number 15.", "newest line kept")
    T.eq(state.systemMessagesSeen, 15, "every line still counted")
    T.clean(world)
end)

T.test("beta.9: the secret-lines report prints the totals and the ring buffer", function()
    -- /muber debug and /muber nettest both call ReportSecretLines; the report
    -- must show the new totals and the recorded lines, or the playtest cannot
    -- use it to identify what the client delivers.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    client:systemSecretText("No player named 'Ghost Peer' is currently playing.")
    T.settle(world)

    client.env.Muber.Net.Diagnostics.ReportSecretLines()

    local foundTotal, foundVerdict = false, false
    for _, text in ipairs(world:visibleTexts("Solo")) do
        if text:find("System chat lines delivered to Muber: 1", 1, true) then foundTotal = true end
        if text:find("[secret] <secret>", 1, true) then foundVerdict = true end
    end
    T.ok(foundTotal, "total delivered count printed")
    T.ok(foundVerdict, "ring buffer line printed")
    T.clean(world)
end)

T.test("beta.10: a not-found line with Unicode curly quotes is correlated and hidden", function()
    -- Beta.9 field data: the lines arrive plain, carry the exact
    -- "No player named ..." prefix, yet every single line failed correlation.
    -- The remaining systematic suspect is the quote characters: the extractor
    -- only accepted ASCII ' or ", while a modern client can wrap the name in
    -- UTF-8 curly quotes. The tolerant extractor must correlate the line,
    -- record the back-off and hide it from chat.
    local world = T.newWorld()
    local client = world:addClient("Solo", { notFoundQuotes = "unicode" })
    T.settle(world)

    local ok = client.env.Muber.Transport.SendWhisper("Ghost Peer", { "Q", "1", "A", "" }, "test:unicode")
    T.ok(ok, "whisper queued")
    T.settle(world)

    T.ok(client.env.MuberDB.network.offline.ghostpeer, "not-found back-off recorded")
    for _, text in ipairs(world:visibleTexts("Solo")) do
        T.ok(not text:find("No player named", 1, true), "curly-quote line suppressed: " .. text)
    end
    T.clean(world)
end)

T.test("beta.10: a not-found response arriving after the old 20s window still correlates", function()
    -- The whisper correlation window was 20s; a slow response (or a busy chat
    -- pipeline) could expire the entry before the line arrives, leaving the
    -- line visible and the peer re-probed. The window is now wider: a response
    -- 30s old must still correlate, mark the peer offline and be hidden.
    local world = T.newWorld()
    local client = world:addClient("Solo", { notFoundDelay = 30 })
    T.settle(world)

    local ok = client.env.Muber.Transport.SendWhisper("Ghost Peer", { "Q", "1", "A", "" }, "test:late")
    T.ok(ok, "whisper queued")
    world:advance(35)
    T.settle(world)

    T.ok(client.env.MuberDB.network.offline.ghostpeer, "late not-found still marks the peer offline")
    for _, text in ipairs(world:visibleTexts("Solo")) do
        T.ok(not text:find("Ghost Peer", 1, true), "late not-found line suppressed: " .. text)
    end
    T.clean(world)
end)

T.test("beta.10: mismatch diagnostics separate a bad name read from a missing whisper", function()
    -- When a not-found-shaped line still matches nothing, /muber debug must
    -- say why: the extractor could not read a name (wording or quote
    -- characters we do not know), or the whisper table held no entry for the
    -- name at all (evicted, never sent, or the line had no probe behind it).
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    client:systemText("No player named 'Random Person' is currently playing.")
    client:systemText("No player named 'Random Person' is not online right now.")
    T.settle(world)

    local state = client.env.Muber.State
    T.eq(state.notFoundPatternUnmatched, 2, "both lines counted as unmatched")
    T.eq(state.notFoundWhisperMissing, 1, "readable name with no whisper entry counted")
    T.eq(state.notFoundExtractFailed, 1, "unreadable wording counted")
    T.clean(world)
end)

T.test("beta.10: a response older than the window stays visible and counts as stale", function()
    -- The window bounds correlation on purpose: a response that arrives after
    -- it must not be hidden (it may belong to someone else's whisper), and the
    -- diagnostics must call the whisper entry stale rather than missing.
    local world = T.newWorld()
    local client = world:addClient("Solo", { notFoundDelay = 70 })
    T.settle(world)

    local ok = client.env.Muber.Transport.SendWhisper("Ghost Peer", { "Q", "1", "A", "" }, "test:stale")
    T.ok(ok, "whisper queued")
    world:advance(75)
    T.settle(world)

    local state = client.env.Muber.State
    T.eq(state.notFoundWhisperStale, 1, "stale whisper entry counted")
    local found = false
    for _, text in ipairs(world:visibleTexts("Solo")) do
        if text:find("Ghost Peer", 1, true) then found = true end
    end
    T.ok(found, "response older than the window stays visible")
    T.ok(not client.env.MuberDB.network.offline.ghostpeer, "peer NOT marked offline from a stale entry")
    T.clean(world)
end)

T.test("a silent trusted peer is taken offline instead of re-probed every round", function()
    -- MUB-1 option B (beta.7): on Forever the not-found line can arrive as an
    -- unreadable secret value, so the reactive MarkOffline path never runs and
    -- a trusted peer that never answers is re-probed every round. The round
    -- must bound this addon-side: at most one probe per silent episode, then
    -- the peer goes offline with reason SILENT.
    local world = T.newWorld()
    local client = world:addClient("Alara", { secretNotFound = true })
    T.settle(world)

    local Discovery = client.env.Muber.Net.Discovery
    -- A directly heard peer that never answers; its not-found lines arrive
    -- secret (secretNotFound), so only the round-level bound can stop it.
    T.ok(Discovery.RememberDirect("Silent Peer", "Silent Peer", "WHISPER", "H"), "peer seeded")

    local function probesTo(name)
        local count = 0
        for _, sent in ipairs(client.sent) do
            if sent[3] == "WHISPER" and sent[4] == name then count = count + 1 end
        end
        return count
    end

    -- Round 1: the peer gets its single probe.
    world:advance(10)
    Discovery.WhisperRound("full", true)
    T.settle(world)
    T.eq(probesTo("Silent Peer"), 1, "one probe sent")
    T.ok(client.env.MuberDB.network.direct.silentpeer, "peer still active after one probe")
    T.ok(not client.env.MuberDB.network.offline.silentpeer, "no offline record yet")

    -- Round 2 after the gap: the bound fires instead of a second probe.
    world:advance(20)
    Discovery.WhisperRound("full", true)
    T.settle(world)
    T.eq(probesTo("Silent Peer"), 1, "no second probe for a silent peer")
    local offline = client.env.MuberDB.network.offline.silentpeer
    T.ok(offline, "silent peer marked offline")
    T.eq(offline.reason, "SILENT")
    T.ok(not offline.rejectedUntil, "one probe keeps the short cooldown only")
    T.ok(not client.env.MuberDB.network.direct.silentpeer, "peer removed from the direct table")

    -- Round 3: the peer is gone from every table; nothing to probe.
    world:advance(20)
    Discovery.WhisperRound("full", true)
    T.settle(world)
    T.eq(probesTo("Silent Peer"), 1, "no further probes in later rounds")

    -- The visible storm is bounded: at most one not-found line per silent
    -- episode (the first line may still be visible; that residue is parked).
    local lines = 0
    for _, text in ipairs(world:visibleTexts("Alara")) do
        if text:find("No player named 'Silent Peer'", 1, true) then lines = lines + 1 end
    end
    T.eq(lines, 1, "one visible not-found line for the whole episode")
    T.clean(world)
end)

T.test("inbound traffic re-establishes a silent peer with a fresh probe budget", function()
    -- The SILENT bound must not be permanent: inbound traffic (RememberPeer /
    -- RememberDirect) lifts the offline record, and a rediscovered peer earns
    -- one more probe before the bound fires again.
    local world = T.newWorld()
    local client = world:addClient("Alara", { secretNotFound = true })
    T.settle(world)

    local Discovery = client.env.Muber.Net.Discovery
    T.ok(Discovery.RememberDirect("Silent Peer", "Silent Peer", "WHISPER", "H"), "peer seeded")

    local function probesTo(name)
        local count = 0
        for _, sent in ipairs(client.sent) do
            if sent[3] == "WHISPER" and sent[4] == name then count = count + 1 end
        end
        return count
    end

    -- First episode: one probe, then the bound takes the peer offline.
    world:advance(10)
    Discovery.WhisperRound("full", true)
    T.settle(world)
    T.eq(probesTo("Silent Peer"), 1, "first episode probe")
    world:advance(20)
    Discovery.WhisperRound("full", true)
    T.settle(world)
    T.ok(client.env.MuberDB.network.offline.silentpeer, "peer offline after the silent episode")

    -- The peer comes back through the verified-contact path.
    T.ok(Discovery.RememberPeer("Silent Peer", "Silent Peer", "WHISPER"), "peer re-established")
    T.ok(not client.env.MuberDB.network.offline.silentpeer, "offline record lifted by inbound traffic")
    T.ok(client.env.MuberDB.network.peers.silentpeer, "peer restored as a verified contact")

    -- Fresh budget: the next round probes it once more.
    world:advance(20)
    Discovery.WhisperRound("full", true)
    T.settle(world)
    T.eq(probesTo("Silent Peer"), 2, "re-established peer gets one fresh probe")

    -- And the bound fires again after that single probe.
    world:advance(20)
    Discovery.WhisperRound("full", true)
    T.settle(world)
    T.eq(probesTo("Silent Peer"), 2, "the bound applies again to the re-established peer")
    T.eq(client.env.MuberDB.network.offline.silentpeer.reason, "SILENT")
    T.clean(world)
end)

T.test("/muber debug prints the secret not-found counters", function()
    -- The beta.6 CHANGELOG claimed /muber debug counts secret lines, but the
    -- two counters only printed inside the Network self-test report. The
    -- /muber debug branch must print both labels too.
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