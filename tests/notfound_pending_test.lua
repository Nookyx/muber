-- A request to a driver who is not currently playing: the client
-- accepts the whisper, so the record goes Pending, then the
-- not-found line proves the request was not delivered. The record
-- settles to Expired with a chat line instead of hanging as a
-- phantom Pending until the 300s RequestTTL, and the listing drops.

local T, H = ...

local function textsContaining(world, needle)
    local found = {}
    for _, text in ipairs(world:visibleTexts()) do
        if text:find(needle, 1, true) then found[#found + 1] = text end
    end
    return found
end

T.test("a not-found reply settles the Pending request to Expired with an explanation", function()
    local world = T.newWorld()
    local client = world:addClient("Rider", { faction = "Horde" })
    T.settle(world)
    local NS = client.env.MuberX
    local db = client.env.MuberXDB
    H.injectListings(client, { { name = "Threlvastrin Dunquorathen", zone = "Stranglethorn Vale", prices = { TB = 0 } } })
    local ui = H.openWindow(client)
    T.ok(client.env.MuberX.Services.RequestPortal("Threlvastrin Dunquorathen", "TB"), "the request is accepted")
    T.eq(db.outgoing[1].status, "Pending", "the accepted whisper marks the request Pending")
    ui.selectedDriver = "Threlvastrin Dunquorathen"
    ui:Refresh()
    T.ok(ui.cancelRequestButton.shown, "Cancel shows while the Pending driver is selected")
    T.ok(not ui.requestAgainButton.shown, "Request again hides while the request is pending")
    -- The not-found line for the fictional driver arrives here.
    T.settle(world)
    T.eq(db.outgoing[1].status, "Expired", "the not-found line settles the Pending request")
    T.eq(NS.State.listings[NS.Util.NameKey("Threlvastrin Dunquorathen")], nil, "the not-found line drops the listing")
    T.ok(#textsContaining(world, "not currently playing") > 0, "a chat line explains the request was not delivered")
    ui:Refresh()
    T.ok(not ui.cancelRequestButton.shown, "Cancel hides once the request is settled")
    T.ok(not ui.requestAgainButton.shown, "Request again hides for a settled request")
    T.ok(ui.outgoingInfo.text:find("Expired", 1, true) ~= nil, "the outgoing line still names the settled request")
    T.clean(world)
end)

T.test("settlement hides Cancel at once, without waiting for the coalesced refresh", function()
    local world = T.newWorld()
    local client = world:addClient("Rider", { faction = "Horde" })
    T.settle(world)
    local NS = client.env.MuberX
    local db = client.env.MuberXDB
    H.injectListings(client, { { name = "Threlvastrin Dunquorathen", zone = "Stranglethorn Vale", prices = { TB = 0 } } })
    local ui = H.openWindow(client)
    T.ok(client.env.MuberX.Services.RequestPortal("Threlvastrin Dunquorathen", "TB"), "the request is accepted")
    T.eq(db.outgoing[1].status, "Pending", "the accepted whisper marks the request Pending")
    T.ok(ui.cancelRequestButton.shown, "Cancel shows while the request is Pending")
    -- One 0.1s step flushes the not-found delivery but not the 0.2s
    -- coalesced refresh: a deferred refresh would leave Cancel on
    -- screen for a split second after the record settles.
    world:advance(0.1)
    T.eq(db.outgoing[1].status, "Expired", "the not-found line settles the Pending request")
    T.ok(not ui.cancelRequestButton.shown, "Cancel hides in the same step the request settles")
    T.clean(world)
end)
