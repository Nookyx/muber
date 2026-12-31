-- W-20: request-again (the away-note preset was removed).

local T = ...

T.test("W-20: request again re-sends a declined request", function()
    local world = T.newWorld()
    local client = world:addClient("Rider", { faction = "Alliance" })
    T.settle(world)
    local NS = client.env.MuberX
    NS.State.listings = {}
    NS.State.listings[NS.Util.NameKey("Test Mage")] = {
        name = "Test Mage", zone = "Stormwind City", seen = NS.Util.Now(),
        prices = { SW = 1 }, whisperAddress = "Test Mage",
    }
    client.env.SlashCmdList.MUBERX("")
    local ui = client.env.MuberX.UI
    T.ok(client.env.MuberX.Services.RequestPortal("Test Mage", "SW"))
    T.settle(world)
    T.eq(#client.env.MuberXDB.outgoing, 1, "one outgoing request exists")
    -- A fresh beacon would refresh the listing after the settle.
    NS.State.listings[NS.Util.NameKey("Test Mage")] = {
        name = "Test Mage", zone = "Stormwind City", seen = NS.Util.Now(),
        prices = { SW = 1 }, whisperAddress = "Test Mage",
    }
    ui.selectedDriver = "Test Mage"
    ui:Refresh()
    T.ok(not ui.requestAgainButton.shown, "request again hides while the request is still pending")
    client.env.MuberXDB.outgoing[1].status = "Declined"
    ui:Refresh()
    T.ok(ui.requestAgainButton.shown, "request again shows for a declined request")
    ui.requestAgainButton:RunScript("OnClick")
    T.settle(world)
    T.eq(#client.env.MuberXDB.outgoing, 2, "request again sends a second request")
    T.clean(world)
end)

T.test("request again follows the latest outgoing request, not the selection, and hides when accepted", function()
    local world = T.newWorld()
    local client = world:addClient("Rider", { faction = "Alliance" })
    T.settle(world)
    local NS = client.env.MuberX
    NS.State.listings = {}
    for _, name in ipairs({ "Test Mage", "Other Mage" }) do
        NS.State.listings[NS.Util.NameKey(name)] = {
            name = name, zone = "Stormwind City", seen = NS.Util.Now(),
            prices = { SW = 1 }, whisperAddress = name,
        }
    end
    client.env.SlashCmdList.MUBERX("")
    local ui = client.env.MuberX.UI
    T.ok(client.env.MuberX.Services.RequestPortal("Test Mage", "SW"))
    T.settle(world)
    -- A fresh beacon would refresh the listings after the settle.
    for _, name in ipairs({ "Test Mage", "Other Mage" }) do
        NS.State.listings[NS.Util.NameKey(name)] = {
            name = name, zone = "Stormwind City", seen = NS.Util.Now(),
            prices = { SW = 1 }, whisperAddress = name,
        }
    end
    ui:Refresh()
    T.ok(not ui.requestAgainButton.shown, "no selection: request again hides while the request is pending")
    ui.selectedDriver = "Other Mage"
    ui:Refresh()
    T.ok(not ui.requestAgainButton.shown, "a different driver selected: request again still hides for a pending request")
    client.env.MuberXDB.outgoing[1].status = "Declined"
    ui.selectedDriver = "Test Mage"
    ui:Refresh()
    T.ok(ui.requestAgainButton.shown, "the requested driver selected: request again shows for a declined request")
    client.env.MuberXDB.outgoing[1].status = "Accepted"
    ui:Refresh()
    T.ok(not ui.requestAgainButton.shown, "an accepted request never needs re-sending")
    T.clean(world)
end)

T.test("a listing that vanishes clears the selection but keeps Cancel for the latest request", function()
    -- A not-found whisper drops the listing (Discovery.MarkOffline), so the
    -- driver leaves the offering list after a request to a gone peer. The
    -- Refresh pass must clear the stale selection with it, but Cancel
    -- follows the outgoing record, not the selection, so a live Pending
    -- request stays withdrawable.
    local world = T.newWorld()
    local client = world:addClient("Rider", { faction = "Alliance" })
    T.settle(world)
    local NS = client.env.MuberX
    NS.State.listings = {}
    NS.State.listings[NS.Util.NameKey("Test Mage")] = {
        name = "Test Mage", zone = "Stormwind City", seen = NS.Util.Now(),
        prices = { SW = 1 }, whisperAddress = "Test Mage",
    }
    client.env.SlashCmdList.MUBERX("")
    local ui = client.env.MuberX.UI
    T.ok(client.env.MuberX.Services.RequestPortal("Test Mage", "SW"))
    ui.selectedDriver = "Test Mage"
    ui:Refresh()
    T.ok(not ui.requestAgainButton.shown, "request again hides while the request is pending")
    T.ok(ui.cancelRequestButton.shown, "cancel shows while the request is pending")
    NS.State.listings[NS.Util.NameKey("Test Mage")] = nil
    ui:Refresh()
    T.eq(ui.selectedDriver, nil, "a vanished listing clears the selection")
    T.ok(ui.cancelRequestButton.shown, "cancel stays visible once the driver leaves the list")
    T.clean(world)
end)
