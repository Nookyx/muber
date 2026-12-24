-- W-20: away-note preset and request-again.

local T = ...

T.test("W-20: away toggle swaps the note and restores it", function()
    local world = T.newWorld()
    local client = world:addClient("Mage", { class = "MAGE", faction = "Horde" })
    T.settle(world)
    client.env.MuberDB.note = "fast teleports"
    T.ok(client.env.Muber.Services.ToggleAwayNote())
    T.eq(client.env.MuberDB.note, "Away", "the preset note rides")
    T.ok(client.env.Muber.Services.ToggleAwayNote())
    T.eq(client.env.MuberDB.note, "fast teleports", "the previous note comes back")
    T.clean(world)
end)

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
    ui:Refresh()
    T.ok(ui.requestAgainButton.shown, "request again shows with a latest request")
    ui.requestAgainButton:RunScript("OnClick")
    T.settle(world)
    T.eq(#client.env.MuberDB.outgoing, 2, "request again sends a second request")
    T.clean(world)
end)
