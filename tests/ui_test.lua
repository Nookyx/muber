-- Main window tests: control behavior, combat gating, icons, and the
-- two-client request flow through the UI.
local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 } -- Portal: SW, IF, DN

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

T.test("online toggle button flips the service state and its label", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)

    T.eq(ui.onlineButton.text, "Go Online")
    ui.onlineButton:RunScript("OnClick")
    T.eq(client.env.MuberDB.online, true)
    T.eq(ui.onlineButton.text, "Go Offline")
    ui.onlineButton:RunScript("OnClick")
    T.eq(client.env.MuberDB.online, false)
    T.eq(ui.onlineButton.text, "Go Online")
    T.clean(world)
end)

T.test("close button hides the window but not during combat lockdown", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    T.ok(ui.frame:IsShown(), "window open")

    client.env.SetInCombatLockdownForTests(true)
    ui.closeButton:RunScript("OnClick")
    T.ok(ui.frame:IsShown(), "close is blocked during lockdown")
    client.env.SetInCombatLockdownForTests(false)
    ui.closeButton:RunScript("OnClick")
    T.ok(not ui.frame:IsShown(), "close works out of combat")
    T.clean(world)
end)

T.test("portal buttons carry city icons and disable unlearned portals", function()
    local world = T.newWorld()
    local learner = world:addClient("Learner", { spells = { 10059 } }) -- only Stormwind
    T.settle(world)
    local ui = openWindow(learner)

    local portals = learner.env.Muber.Portals
    T.eq(#ui.portalButtons, #portals, "one button per destination")
    for index, portal in ipairs(portals) do
        local button = ui.portalButtons[index]
        if portal.faction == learner.env.Muber.Util.Faction() then
            T.ok(portal.icon, portal.code .. " has an icon path")
            T.ok(portal.icon:find("spell_arcane_portal", 1, true), portal.code .. " icon is a city portal")
            T.ok(button.icon, portal.code .. " button has an icon control")
            T.eq(button.icon.texture, portal.icon, portal.code .. " button shows its icon")
            T.ok(button.shown, portal.code .. " button visible for own faction")
        else
            T.ok(not button.shown, portal.code .. " button hidden for other faction")
        end
    end

    -- Stormwind is learned and enabled; Ironforge is learned=false.
    local sw, ironforge
    for index, portal in ipairs(portals) do
        if portal.code == "SW" then sw = ui.portalButtons[index] end
        if portal.code == "IF" then ironforge = ui.portalButtons[index] end
    end
    T.ok(sw:IsEnabled(), "learned portal button enabled")
    T.ok(ironforge:GetText():find("NOT LEARNED", 1, true), "unlearned portal labeled")
    T.ok(not ironforge:IsEnabled(), "unlearned portal button disabled")
    T.clean(world)
end)

T.test("mage rows list peers and a request round-trips through the window", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)
    mage.env.Muber.Services.SetOnline(true)
    T.settle(world)

    -- The customer opens the window and sees the mage listed.
    local ui = openWindow(customer)
    local row = ui.mageRows[1]
    T.ok(row.shown, "mage row visible")
    T.ok(row.text:find("Test A", 1, true), "row names the mage")

    -- Select the mage, set a 5g offer, and request Stormwind.
    row:RunScript("OnClick")
    T.eq(ui.selectedMage, "Test A")
    T.eq(ui.selectedPortal, "SW")
    ui.tipEdit:SetText("5")
    ui.requestButton:RunScript("OnClick")
    T.settle(world)
    T.eq(#mage.env.MuberDB.incoming, 1, "mage received the request")

    -- The mage opens the window: the request row appears; Accept replies.
    local mageUI = openWindow(mage)
    local requestRow = mageUI.requestRows[1]
    T.ok(requestRow.shown, "request row visible")
    T.ok(requestRow.label.text:find("Test B", 1, true), "request row names the customer")
    T.ok(requestRow.label.text:find("Stormwind", 1, true), "request row names the destination")
    requestRow.accept:RunScript("OnClick")
    T.settle(world)
    T.eq(customer.env.MuberDB.outgoing[1].status, "Accepted")
    T.clean(world)
end)

T.test("destination button cycles through the selected mage's portals", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)
    mage.env.Muber.Services.SetOnline(true)
    T.settle(world)

    local ui = openWindow(customer)
    ui.mageRows[1]:RunScript("OnClick")
    T.eq(ui.selectedPortal, "SW")
    ui.destinationButton:RunScript("OnClick")
    T.eq(ui.selectedPortal, "IF")
    T.ok(ui.destinationButton.text:find("Ironforge", 1, true), "label follows the cycle")
    ui.destinationButton:RunScript("OnClick")
    T.eq(ui.selectedPortal, "DN")
    ui.destinationButton:RunScript("OnClick")
    T.eq(ui.selectedPortal, "SW", "cycle wraps around")
    T.clean(world)
end)