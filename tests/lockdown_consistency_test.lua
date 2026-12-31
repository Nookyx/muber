-- W-13: SetEnabled and minimap Show gate on combat like their neighbours.

local T = ...

T.test("W-13: minimap Show defers in combat and applies after", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    client.env.SlashCmdList.MUBERX("")
    local mb = client.env.MuberX.MinimapButton
    mb:UpdateVisibility()
    T.ok(mb.button and mb.button.shown, "button shown outside combat")
    mb.button.shown = false
    client.env.SetInCombatLockdownForTests(true)
    mb:UpdateVisibility()
    T.eq(mb.button.shown, false, "Show is deferred during combat")
    client.env.SetInCombatLockdownForTests(false)
    mb:UpdateVisibility()
    T.eq(mb.button.shown, true, "Show applies after combat")
    T.clean(world)
end)

T.test("W-13: portal row SetEnabled defers in combat", function()
    local world = T.newWorld()
    local client = world:addClient("Mage", { class = "MAGE", faction = "Horde" })
    T.settle(world)
    client.env.SlashCmdList.MUBERX("")
    local ui = client.env.MuberX.UI
    ui:RefreshOfferRides()
    local entry = ui.portalRows[1]
    T.ok(entry and entry.check, "portal row check exists")
    entry.check.enabled = true -- sentinel: unlearned row would disable it
    client.env.SetInCombatLockdownForTests(true)
    ui:RefreshOfferRides()
    T.eq(entry.check.enabled, true, "SetEnabled is deferred during combat")
    client.env.SetInCombatLockdownForTests(false)
    ui:RefreshOfferRides()
    T.eq(entry.check.enabled, false, "SetEnabled applies after combat for an unlearned portal")
    T.clean(world)
end)
