-- Native WowStyle1 dropdowns: the button carries the shipped template
-- and a MenuUtil radio menu; selection, re-sync and close go through
-- the Menu manager in game. The harness fake records the registration
-- so tests can drive select() and assert the saved value and label.
-- Also pins the Find search Enter submit, checkbox-label anchors,
-- Muber Eats headers and theme-token dividers.

local T, H = ...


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
    local ui = H.openWindow(client)
    ui:SelectTab("settings")
    T.eq(ui.themeMenuButton.template, "WowStyle1DropdownTemplate",
        "the theme button uses the shipped native template")
    T.ok(ui.themeDropdown.button.menuRegistered, "the radio menu registered with MenuUtil")
    T.eq(#ui.themeDropdown.button.menuEntries, #client.env.MuberX.Theme.Names(),
        "one radio entry per theme")
    T.eq(ui.themeDropdown.button.menuEntries[1][1], "Dark", "the first entry is Dark alphabetically")
    T.eq(ui.themeMenuButton.text, "Default", "the button reads the saved theme")
    T.eq(ui.themeDropdown.button.menuIsSelected("Default"), true, "the saved theme is selected")
    T.eq(ui.themeDropdown.button.menuIsSelected("Midnight"), false, "other themes are unselected")
    T.clean(world)
end)

T.test("picking a dropdown entry saves the value and re-syncs the button", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("settings")
    pick(ui.themeDropdown, "Midnight")
    T.eq(client.env.MuberXDB.settings.theme, "Midnight", "the pick persists")
    T.eq(ui.themeMenuButton.text, "Midnight", "the button label follows the pick")
    T.clean(world)
end)

T.test("the Find price dropdown is native and its pick saves the filter", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)
    T.eq(ui.priceDropdown.button.template, "WowStyle1DropdownTemplate",
        "the price button uses the native template")
    T.ok(ui.priceDropdown.button.menuRegistered, "the price radio menu registered")
    pick(ui.priceDropdown, "Free")
    T.eq(client.env.MuberXDB.settings.findPriceFilter, "Free", "the pick saves the filter")
    T.eq(ui.priceDropdown.button.text, "Free", "the button label follows the pick")
    T.clean(world)
end)

T.test("dropdown open/close goes through the Menu manager state", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)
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

T.test("the Find search box fires while typing and on Enter without saving it", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)
    ui.findSearchEdit:SetText("freyja")
    ui.findSearchEdit:RunScript("OnTextChanged", true)
    T.eq(ui.findSearchQuery, "freyja", "typing applies the search text for this session")
    ui.findSearchEdit:SetText("thunder")
    ui.findSearchEdit:RunScript("OnEnterPressed")
    T.eq(ui.findSearchQuery, "thunder", "Enter applies the search text for this session")
    T.eq(client.env.MuberXDB.settings.findSearch, nil, "the search text is not saved")
    T.clean(world)
end)

T.test("the MenuUtil callback saves the pick when called as a plain function", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("settings")
    T.eq(ui.soundMenuButton.text, "Party Invite", "the sound picker starts on the default kit")
    -- MenuUtil invokes setSelected(data) as a plain function, not a method.
    ui.soundDropdown.button.menuSetSelected("READY_CHECK")
    T.eq(client.env.MuberXDB.settings.requestSoundKit, "READY_CHECK", "the callback saves the picked kit")
    T.eq(ui.soundMenuButton.text, "Ready Check", "the button label follows the callback pick")
    ui.themeDropdown.button.menuSetSelected("Midnight")
    T.eq(client.env.MuberXDB.settings.theme, "Midnight", "the theme callback saves the pick")
    T.eq(ui.themeMenuButton.text, "Midnight", "the theme button label follows the callback pick")
    T.clean(world)
end)

T.test("Find filter row labels read Filters: and Rating, with no Search label", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)
    T.eq(ui.filterLabel.text, "Filters:", "the city filter row is labelled Filters:")
    T.eq(ui.searchLabel, nil, "the search field carries no label")
    T.eq(ui.ratingLabel.text, "Rating", "the rating dropdown carries a label")
    T.eq(ui.ratingLabel.points[1][2], ui.findHereOnlyLabel, "the Rating label chains right of the here-only label")
    T.eq(ui.ratingDropdown.button.points[1][2], ui.ratingLabel, "the rating dropdown chains right of its label")
    T.clean(world)
end)

T.test("Settings Theme label centers on the dropdown and section spacing is one row pitch", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("settings")
    T.eq(ui.themeLabel.points[1][1], "LEFT", "the Theme label anchors LEFT, the midpoint-centering rule")
    T.eq(ui.themeLabel.points[1][2], ui.themeMenuButton, "the Theme label anchors to the dropdown button")
    T.eq(ui.themeLabel.points[1][5], 0, "the Theme label rides the button's vertical center, no hand-computed font offset")
    local headers = ui.settingsSectionHeaders
    T.eq(headers.Network.points[1][5], -12, "the Network header stays at the top")
    T.eq(headers.Network.points[1][5] - ui.networkLines[1].points[1][5], 52,
        "the first network line sits below the header, the Connect button row and its 8px gap")
    T.eq(ui.networkLines[3].points[1][5] - headers.Behavior.points[1][5], 36,
        "the Behavior header sits 36px below the last network line, separated from the previous section")
    T.eq(ui.autoInviteCheck.points[1][5] - headers.Appearance.points[1][5], 36,
        "the Appearance header sits 36px below the last switch row")
    T.eq(ui.showMinimapCheck.points[1][5] - ui.runeGuardCheck.points[1][5], 28,
        "the rune-guard row follows the minimap switch at one row pitch")
    T.eq(ui.runeGuardCheck.points[1][5] - ui.autoInviteCheck.points[1][5], 28,
        "the auto-invite row follows the rune-guard row at one row pitch")
    T.eq(headers.Appearance.points[1][5] - ui.appearanceMenuButton.points[1][5], 20,
        "the appearance row sits 20px below the Appearance header")
    T.eq(ui.appearanceMenuButton.points[1][5] - ui.themeMenuButton.points[1][5], 56,
        "the Classic background row sits between the appearance and theme rows")
    T.eq(ui.themeMenuButton.points[1][5] - headers.Diagnostics.points[1][5], 36,
        "the Diagnostics header sits one section gap below the theme row, like the other sections")
    T.eq(headers.Diagnostics.points[1][5] - ui.networkTestButton.points[1][5], 20,
        "the Diagnostics buttons sit 20px below their header")
    T.clean(world)
end)

T.test("/122: Portal Service is capitalized and there is no Accept all", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("offerRides")
    T.ok(ui.portalStateLabel.text:find("Portal Service:", 1, true), "the status line reads Portal Service:")
    T.eq(ui.acceptAllButton, nil, "the Accept all button is gone")
    T.eq(client.env.MuberX.Services.BatchAcceptRequests, nil, "batch accept is gone")
    T.clean(world)
end)

T.test("Offer Rides portal block sits lower and the Offer/Price headers do not collide", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    T.eq(ui.portalHeaders[1].points[1][5], -424, "the portal headers sit 48px lower than before")
    T.eq(ui.portalHeaders[2].points[1][5], -424, "the Offer header moves with the portal headers")
    T.eq(ui.portalHeaders[2].points[1][4], 244, "the Offer header stays over its column")
    T.eq(ui.portalHeaders[3].points[1][4], 288, "the Price header clears the Offer word")
    T.eq(ui.portalHeaders[3].width, 52, "the Price header carries roomier width")
    T.eq(ui.eatsHeaders[2].points[1][4], 762, "the Muber Eats Price header clears its Offer word")
    T.eq(ui.requestScroll.points[1][5], -46, "the header band frees room for the requests scroll viewport")
    T.eq(ui.requestScroll.height, 13 * 28, "the viewport holds thirteen rows at the 28px pitch")
    T.eq(ui.noteEdit.points[1][5], -563, "the driver note sits in the lowered block")
    T.clean(world)
end)

T.test("filter checkbox labels carry exactly one anchor, to the checkbox", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)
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
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("offerRides")
    T.eq(#ui.eatsHeaders, 2, "the Muber Eats column carries two headers")
    T.eq(ui.eatsHeaders[1].text, "Offer", "the first Muber Eats header is Offer")
    T.eq(ui.eatsHeaders[2].text, "Price", "the second Muber Eats header is Price")
    T.eq(ui.awayButton, nil, "no Away button remains")
    T.eq(client.env.MuberX.Services.ToggleAwayNote, nil, "the away preset is removed")
    T.clean(world)
end)

T.test("a theme pick repaints the dividers through the Hairline token", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("offerRides")
    T.eq(ui.portalHeaderDivider.colorTexture[1], 1, "Classic dividers are white")
    ui:SelectTab("settings")
    ui.themeDropdown:select("Midnight")
    ui:SelectTab("offerRides")
    T.eq(ui.portalHeaderDivider.colorTexture[1], 0.6, "Midnight dividers take the Hairline blue")
    T.eq(ui.portalHeaderDivider.colorTexture[2], 0.7, "the Midnight Hairline green follows")
    T.clean(world)
end)
