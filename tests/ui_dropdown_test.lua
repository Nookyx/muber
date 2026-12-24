-- Shared-dropdown close semantics and the beta.3 feedback pins:
-- re-click, click-away and ESC close retaining the value; the Find
-- search submits on Enter; checkbox labels carry one anchor; the
-- Muber Eats column has Offer/Price headers; the away preset is gone.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 } -- Portal: SW, IF, DN

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

T.test("dropdowns close on re-click, click-away and ESC, retaining the value", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("settings")
    local button = ui.themeMenuButton
    button:GetScript("OnClick")(button)
    T.eq(ui.themePopup.shown, true, "the first click opens the popup")
    button:GetScript("OnClick")(button)
    T.eq(ui.themePopup.shown, false, "a second click on the button closes it")
    T.eq(client.env.MuberDB.settings.theme, "Classic", "re-click retains the value")

    button:GetScript("OnClick")(button)
    T.eq(ui.themePopup.shown, true, "the popup reopens")
    ui.themeDropdown.dismiss:GetScript("OnClick")(ui.themeDropdown.dismiss)
    T.eq(ui.themePopup.shown, false, "a click away closes the popup")
    T.eq(client.env.MuberDB.settings.theme, "Classic", "click-away retains the value")

    button:GetScript("OnClick")(button)
    ui.themePopup:RunScript("OnKeyDown", "ESCAPE")
    T.eq(ui.themePopup.shown, false, "ESC closes the popup")
    T.eq(client.env.MuberDB.settings.theme, "Classic", "ESC retains the value")
    T.clean(world)
end)

T.test("dropdowns close on select and mark the pick with a checkmark", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("settings")
    ui.themeMenuButton:GetScript("OnClick")(ui.themeMenuButton)
    local midnight
    for _, item in ipairs(ui.themeItems) do
        if item.themeName == "Midnight" then midnight = item end
    end
    T.ok(midnight, "Midnight is offered")
    T.ok(not midnight.check.shown, "the pick starts unchecked")
    midnight:GetScript("OnClick")(midnight)
    T.eq(ui.themePopup.shown, false, "picking a row closes the popup")
    T.eq(client.env.MuberDB.settings.theme, "Midnight", "the pick persists")
    T.clean(world)
end)

T.test("the Find price dropdown closes on click-away and re-syncs", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    local button = ui.priceDropdown.button
    button:GetScript("OnClick")(button)
    T.eq(ui.priceDropdown.popup.shown, true, "the price popup opens")
    ui.priceDropdown.dismiss:GetScript("OnClick")(ui.priceDropdown.dismiss)
    T.eq(ui.priceDropdown.popup.shown, false, "a click away closes the price popup")
    T.eq(client.env.MuberDB.settings.findPriceFilter, "Any", "the price filter is retained")
    T.clean(world)
end)

T.test("dropdown art is the shipped Forever textures, not invented paths", function()
    -- Ground truth from the Forever UI source: the toggle button uses
    -- Interface\ChatFrame\UI-ChatIcon-ScrollDown-Up and the list Check uses
    -- Interface\Common\UI-DropDownRadioChecks, texcoords (0, 0.5, 0.5, 1.0).
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("settings")
    T.eq(ui.themeDropdown.arrow.texture, [[Interface\ChatFrame\UI-ChatIcon-ScrollDown-Up]],
        "the button arrow is the shipped scroll-down texture")
    local check = ui.themeItems[1].check
    T.eq(check.texture, [[Interface\Common\UI-DropDownRadioChecks]],
        "the row check is the shipped radio-check sheet")
    T.eq(check.texCoords[1], 0, "the check takes the left quadrant")
    T.eq(check.texCoords[2], 0.5, "the check takes the left quadrant")
    T.eq(check.texCoords[3], 0.5, "the check takes the bottom half")
    T.eq(check.texCoords[4], 1, "the check takes the bottom half")
    T.clean(world)
end)

T.test("the Find search box submits on Enter", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    ui.findSearchEdit:SetText("freyja")
    ui.findSearchEdit:RunScript("OnEnterPressed")
    T.eq(client.env.MuberDB.settings.findSearch, "freyja", "Enter saves the search text")
    T.clean(world)
end)

T.test("filter checkbox labels carry exactly one anchor, to the checkbox", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    local pairs_ = {
        { label = ui.findHereOnlyLabel, check = ui.findHereOnlyCheck },
        { label = ui.findFavFirstLabel, check = ui.findFavFirstCheck },
    }
    for _, pair in ipairs(pairs_) do
        T.eq(pair.label:GetNumPoints(), 1, "the checkbox label carries exactly one anchor")
        T.eq(pair.label.points[1][1], "LEFT", "the label anchors by its left edge")
        T.eq(pair.label.points[1][2], pair.check, "the label anchors to its checkbox")
        T.eq(pair.label.points[1][5], 0, "the label shares the checkbox's vertical center")
    end
    T.clean(world)
end)

T.test("Muber Eats carries Offer and Price headers; the away preset is gone", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")
    T.eq(#ui.eatsHeaders, 2, "the Muber Eats column carries two headers")
    T.eq(ui.eatsHeaders[1].text, "Offer", "the first Muber Eats header is Offer")
    T.eq(ui.eatsHeaders[2].text, "Price", "the second Muber Eats header is Price")
    T.eq(ui.awayButton, nil, "no Away button remains")
    T.eq(client.env.Muber.Services.ToggleAwayNote, nil, "the away preset is removed")
    T.clean(world)
end)

T.test("a theme pick repaints the dividers through the Hairline token", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")
    T.eq(ui.portalHeaderDivider.colorTexture[1], 1, "Classic dividers are white")
    ui:SelectTab("settings")
    local midnight
    for _, item in ipairs(ui.themeItems) do
        if item.themeName == "Midnight" then midnight = item end
    end
    midnight:RunScript("OnClick")
    ui:SelectTab("portals")
    T.eq(ui.portalHeaderDivider.colorTexture[1], 0.6, "Midnight dividers take the Hairline blue")
    T.eq(ui.portalHeaderDivider.colorTexture[2], 0.7, "the Midnight Hairline green follows")
    T.clean(world)
end)
