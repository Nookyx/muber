-- Native WowStyle1 dropdowns: the button carries the shipped template
-- and a MenuUtil radio menu; selection, re-sync and close go through
-- the Menu manager in game. The harness fake records the registration
-- so tests can drive select() and assert the saved value and label.
-- Also pins the Find search Enter submit, checkbox-label anchors,
-- Muber Eats headers and theme-token dividers.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 }

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

local function pick(dropdown, key)
    for _, entry in ipairs(dropdown.entries) do
        if entry.key == key then
            dropdown:select(entry.key)
            return entry
        end
    end
    error("no dropdown entry for key " .. tostring(key))
end

T.test("dropdowns are native WowStyle1 buttons with a registered radio menu", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("settings")
    T.eq(ui.themeMenuButton.template, "WowStyle1DropdownTemplate",
        "the theme button uses the shipped native template")
    T.ok(ui.themeDropdown.button.menuRegistered, "the radio menu registered with MenuUtil")
    T.eq(#ui.themeDropdown.button.menuEntries, #client.env.Muber.Theme.Names(),
        "one radio entry per theme")
    T.eq(ui.themeDropdown.button.menuEntries[1][1], "Classic", "the first entry is Classic")
    T.eq(ui.themeMenuButton.text, "Classic", "the button reads the saved theme")
    T.eq(ui.themeDropdown.button.menuIsSelected("Classic"), true, "the saved theme is selected")
    T.eq(ui.themeDropdown.button.menuIsSelected("Midnight"), false, "other themes are unselected")
    T.clean(world)
end)

T.test("picking a dropdown entry saves the value and re-syncs the button", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("settings")
    pick(ui.themeDropdown, "Midnight")
    T.eq(client.env.MuberDB.settings.theme, "Midnight", "the pick persists")
    T.eq(ui.themeMenuButton.text, "Midnight", "the button label follows the pick")
    T.clean(world)
end)

T.test("the Find price dropdown is native and its pick saves the filter", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    T.eq(ui.priceDropdown.button.template, "WowStyle1DropdownTemplate",
        "the price button uses the native template")
    T.ok(ui.priceDropdown.button.menuRegistered, "the price radio menu registered")
    pick(ui.priceDropdown, "Free")
    T.eq(client.env.MuberDB.settings.findPriceFilter, "Free", "the pick saves the filter")
    T.eq(ui.priceDropdown.button.text, "Free", "the button label follows the pick")
    T.clean(world)
end)

T.test("dropdown open/close goes through the Menu manager state", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("settings")
    ui.themeDropdown:open()
    T.eq(ui.themeMenuButton.menuOpen, true, "open marks the menu open")
    ui.themeDropdown:close()
    T.eq(ui.themeMenuButton.menuOpen, false, "close marks the menu closed")
    ui.themeDropdown:toggle()
    T.eq(ui.themeMenuButton.menuOpen, true, "toggle opens from closed")
    ui.themeDropdown:toggle()
    T.eq(ui.themeMenuButton.menuOpen, false, "toggle closes from open")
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
    ui.themeDropdown:select("Midnight")
    ui:SelectTab("portals")
    T.eq(ui.portalHeaderDivider.colorTexture[1], 0.6, "Midnight dividers take the Hairline blue")
    T.eq(ui.portalHeaderDivider.colorTexture[2], 0.7, "the Midnight Hairline green follows")
    T.clean(world)
end)
