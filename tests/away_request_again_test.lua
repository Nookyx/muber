-- W-20: request-again (the away-note preset was removed).

local T = ...

T.test("W-20: request again re-sends the latest outgoing request", function()
    local world = T.newWorld()
    local client = world:addClient("Rider", { faction = "Alliance" })
    T.settle(world)
    local NS = client.env.Muber
    NS.State.listings = {}
    NS.State.listings[NS.Util.NameKey("Test Mage")] = {
        name = "Test Mage", zone = "Stormwind City", seen = NS.Util.Now(),
        prices = { SW = 1 }, whisperAddress = "Test Mage",
    }
    client.env.SlashCmdList.MUBER("")
    local ui = client.env.Muber.UI
    T.ok(client.env.Muber.Services.RequestPortal("Test Mage", "SW"))
    T.settle(world)
    T.eq(#client.env.MuberDB.outgoing, 1, "one outgoing request exists")
    -- A fresh beacon would refresh the listing after the settle.
    NS.State.listings[NS.Util.NameKey("Test Mage")] = {
        name = "Test Mage", zone = "Stormwind City", seen = NS.Util.Now(),
        prices = { SW = 1 }, whisperAddress = "Test Mage",
    }
    ui.selectedMage = "Test Mage"
    ui:Refresh()
    T.ok(ui.requestAgainButton.shown, "request again shows while the requested driver is selected")
    ui.requestAgainButton:RunScript("OnClick")
    T.settle(world)
    T.eq(#client.env.MuberDB.outgoing, 2, "request again sends a second request")
    T.clean(world)
end)

T.test("MUB-124: request again hides with no selection, a different selection, or an accepted request", function()
    local world = T.newWorld()
    local client = world:addClient("Rider", { faction = "Alliance" })
    T.settle(world)
    local NS = client.env.Muber
    NS.State.listings = {}
    for _, name in ipairs({ "Test Mage", "Other Mage" }) do
        NS.State.listings[NS.Util.NameKey(name)] = {
            name = name, zone = "Stormwind City", seen = NS.Util.Now(),
            prices = { SW = 1 }, whisperAddress = name,
        }
    end
    client.env.SlashCmdList.MUBER("")
    local ui = client.env.Muber.UI
    T.ok(client.env.Muber.Services.RequestPortal("Test Mage", "SW"))
    T.settle(world)
    ui:Refresh()
    T.ok(not ui.requestAgainButton.shown, "no selection: request again hides despite the outgoing request")
    ui.selectedMage = "Other Mage"
    ui:Refresh()
    T.ok(not ui.requestAgainButton.shown, "a different driver selected: request again hides")
    ui.selectedMage = "Test Mage"
    ui:Refresh()
    T.ok(ui.requestAgainButton.shown, "the requested driver selected: request again shows")
    client.env.MuberDB.outgoing[1].status = "Accepted"
    ui:Refresh()
    T.ok(not ui.requestAgainButton.shown, "an accepted request never needs re-sending")
    T.clean(world)
end)
