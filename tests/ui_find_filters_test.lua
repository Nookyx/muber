-- Find tab filter tests: the Filter row, the city filter buttons, the
-- destination filter, the empty state, and the header status bubble.
-- Extracted from ui_find_test.lua; the helpers are duplicated here on
-- purpose so the files stay independent.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 } -- Portal: SW, IF, DN

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

local function injectListings(client, listings)
    local NS = client.env.Muber
    local Util = NS.Util
    NS.State.listings = {}
    for _, listing in ipairs(listings) do
        local entry = {}
        for key, value in pairs(listing) do entry[key] = value end
        entry.name = listing.name
        entry.zone = listing.zone or "Stormwind City"
        entry.seen = Util.Now()
        NS.State.listings[Util.NameKey(listing.name)] = entry
    end
end

T.test("the Filter row left-aligns with the table headers", function()
    -- The gold Filter label starts at the Mage header x=12 (no indent),
    -- its text vertically centred on the 24px button row; All chains 6px
    -- right of the label and every city chains 6px right of the previous
    -- button, so the whole row reads from the header margin.
    local world = T.newWorld()
    local mage = world:addClient("M", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(mage)
    local NS = mage.env.Muber
    local factionCount = 0
    for _, portal in ipairs(NS.Portals) do
        if portal.faction == NS.Util.Faction() then factionCount = factionCount + 1 end
    end

    T.ok(ui.filterLabel, "the Filter label exists")
    T.eq(ui.filterLabel.points[1][1], "TOPLEFT", "the label anchors to the content top-left")
    T.eq(ui.filterLabel.points[1][2], ui.tabs.find.content, "anchored to the Find content")
    T.eq(ui.filterLabel.points[1][4], 12, "the label left edge sits at the header x=12")
    T.eq(ui.filterLabel.points[1][5], -42, "the label text centres on the 24px button row")

    local all = ui.filterButtons[1]
    T.eq(all.button.width, 40, "All is 40px wide")
    T.eq(all.button.points[1][1], "LEFT", "All anchors LEFT to the Filter label")
    T.eq(all.button.points[1][2], ui.filterLabel, "chaining off the label")
    T.eq(all.button.points[1][3], "RIGHT", "from the label's right edge")
    T.eq(all.button.points[1][4], 6, "with a 6px gap")
    T.eq(all.button.points[2][1], "TOP", "All's row height is pinned separately")
    T.eq(all.button.points[2][2], ui.tabs.find.content, "to the Find content")
    T.eq(all.button.points[2][5], -36, "on the button row")
    T.eq(#ui.filterButtons, 1 + factionCount, "All plus the faction portals")
    for index = 2, #ui.filterButtons do
        local f = ui.filterButtons[index]
        local prev = ui.filterButtons[index - 1].button
        T.eq(f.button.points[1][1], "LEFT", "city " .. (index - 1) .. " chains LEFT")
        T.eq(f.button.points[1][2], prev, "off the previous filter button")
        T.eq(f.button.points[1][3], "RIGHT", "from its right edge")
        T.eq(f.button.points[1][4], 6, "with the same 6px gap")
        T.eq(f.button.points[2][5], -36, "on the same button row")
    end
end)

T.test("the city filter buttons carry their portal code beside the icon", function()
    -- The playtest asked the filters to read their destinations: a
    -- compact portal-code label (ORG/UC/TB for Horde) beside each city icon,
    -- instead of bare icons only a tooltip names. The button widens to fit
    -- the icon, a gap and the code; the icon and the label share the
    -- button's vertical centre with the label right of the icon; the chain
    -- keeps its 6px gap and the row stays well clear of the Scan button.
    local HORDE_MAGE_SPELLS = { 11417, 11418, 11420 } -- Portal: ORG, UC, TB
    local world = T.newWorld()
    local mage = world:addClient("H", { spells = HORDE_MAGE_SPELLS, faction = "Horde" })
    T.settle(world)
    local ui = openWindow(mage)

    -- filterButtons[1] is "All"; [2..4] are the Horde cities in Portals order.
    T.eq(#ui.filterButtons, 4, "All plus the three Horde portals")
    local expected = { "ORG", "UC", "TB" }
    for index = 2, 4 do
        local f = ui.filterButtons[index]
        local code = expected[index - 1]
        T.ok(f.label, "city button " .. (index - 1) .. " carries a code label")
        T.eq(f.label.text, code, "the label reads the portal code " .. code)
        T.eq(f.button.width, 50, "the city button widens to fit the icon and code")
        T.eq(f.button.height, 24, "the city button keeps the 24px row height")
        -- The icon sits left, vertically centred; the label sits right of the
        -- icon on the same centre line.
        T.eq(f.icon.points[1][1], "LEFT", "the icon anchors to the button's left edge")
        T.eq(f.icon.points[1][2], f.button, "the icon anchors to its own button")
        T.eq(f.icon.points[1][5], 0, "the icon centres vertically on the button")
        T.eq(f.label.points[1][2], f.icon, "the label chains right of the icon")
        T.eq(f.label.points[1][3], "RIGHT", "from the icon's right edge")
        T.eq(f.label.points[1][5], 0, "the label centres vertically on the icon")
    end
    T.clean(world)
end)

-- the addon speaks one role vocabulary: drivers offer portals,
-- riders request and use them. "Mage" stays for class facts and branding.

T.test("the Find tab shows an empty state until a driver is offering", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    T.ok(ui.emptyState.shown, "empty state visible with no listings")
    T.ok(ui.emptyState.text:find("No Drivers are offering portals right now", 1, true),
        "empty state explains the Scan fallback")
    T.eq(ui.emptyState.fontObject, "GameFontHighlight",
        "the empty message uses the larger font ( tweak 5)")
    T.ok(ui.selectedInfo.text:find("Select a Driver above to request a portal.", 1, true),
        "the no-selection hint uses the driver wording (): " .. ui.selectedInfo.text)

    injectListings(client, { { name = "Test A", prices = { SW = 5 } } })
    ui:Refresh()
    T.ok(not ui.emptyState.shown, "empty state hides once a driver is listed")
    T.ok(ui.mageRows[1].shown, "the listing gets a row")
    T.clean(world)
end)

T.test("the destination filter narrows the list and preselects the city", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    injectListings(client, {
        { name = "SW Mage", prices = { SW = 5 } },
        { name = "IF Mage", prices = { IF = 3 } },
    })
    ui:Refresh()
    T.ok(ui.mageRows[1].shown and ui.mageRows[2].shown, "both mages listed with no filter")
    T.ok(ui.filterButtons[1].border.parts[1].shown, "\"All\" starts selected")

    -- The SW city filter keeps only the SW mage and marks its button.
    ui.filterButtons[2].button:RunScript("OnClick") -- SW
    T.eq(ui.findFilter, "SW", "the SW filter is active")
    T.ok(ui.mageRows[1].shown, "the SW mage is listed")
    T.ok(not ui.mageRows[2].shown, "the IF mage is filtered out")
    T.ok(ui.filterButtons[2].border.parts[1].shown, "the SW filter button shows its border")
    T.ok(not ui.filterButtons[1].border.parts[1].shown, "\"All\" border hides")

    -- Back to All: both rows return and the selection border moves back.
    ui.filterButtons[1].button:RunScript("OnClick")
    T.eq(ui.findFilter, nil, "the filter clears")
    T.ok(ui.mageRows[2].shown, "both mages listed again")
    T.ok(ui.filterButtons[1].border.parts[1].shown, "\"All\" is selected again")
    T.clean(world)
end)

T.test("the header bubble reports the network state and listing count", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    local connected = client.env.Muber.Transport.OnNetwork()
    if connected then
        T.ok(ui.statusPillText.text:find("Connected", 1, true),
            "connected status shown: " .. tostring(ui.statusPillText.text))
        T.ok(ui.statusPillText.text:find("Connected (0 drivers)", 1, true), "listing count starts at zero")
        injectListings(client, { { name = "Test A", prices = { SW = 5 } } })
        ui:Refresh()
        T.ok(ui.statusPillText.text:find("Connected (1 drivers)", 1, true), "listing count follows the list")
    else
        T.eq(ui.statusPillText.text, "Disconnected", "disconnected status shown")
    end
    local expectedAtlas = connected
        and client.env.Muber.Constants.PresenceDots.Online
        or client.env.Muber.Constants.PresenceDots.Offline
    T.eq(ui.statusDot.atlas, expectedAtlas, "the indicator is the Blizzard presence circle")
    T.ok(not ui.statusDot.colorTexture, "the indicator is not tinted with a raw color")

    for index, entry in ipairs(client.channelList) do
        if entry[2] == client.env.Muber.NetworkChannel then client.channelList[index] = nil end
    end
    ui:Refresh()
    T.eq(ui.statusPillText.text, "Disconnected", "the offline bubble reads Disconnected")
    T.eq(ui.statusDot.atlas, client.env.Muber.Constants.PresenceDots.Offline,
        "the offline indicator is the shared red circle")
    T.clean(world)
end)

T.test("the status dot rides inside the header bubble", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    local point = ui.statusDot.points[1]
    T.eq(point[1], "LEFT", "the dot anchors by its left edge")
    T.eq(point[2], ui.statusPill, "the dot anchors to the bubble")
    T.eq(point[4], 6, "the dot keeps its 6px gap to the bubble edge")
    T.eq(point[5], 0, "the dot shares the bubble's vertical centre")
    T.eq(ui.statusPillText.points[1][2], ui.statusDot, "the bubble text chains right of the dot")
    T.eq(ui.connectButton.points[1][1], "TOPLEFT", "the toggle anchors to the Settings content")
    T.eq(ui.connectButton.points[1][4], 12, "the toggle sits on the left margin")
    T.eq(ui.connectButton.points[1][5], -32, "the toggle leads the Network section")
    T.clean(world)
end)

