-- Find a Portal tab tests: the driver listing and its filters, row
-- selection, the request row with the Muber Eats gate, the driver note,
-- the favorites row toggle, the tab-bottom note, and the ListingsForFinder
-- ordering rules. The rate row and stars live in ui_find_reviews_test.lua.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 } -- Portal: SW, IF, DN

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

-- Inject listings directly (the beacon path is covered by the network
-- tests), replacing any previous injections so each scenario starts clean;
-- each needs a fresh `seen` so TTL pruning keeps them.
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

T.test("the Filter row left-aligns with the table headers (MUB-8)", function()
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
    T.eq(ui.filterLabel.points[1][4], 12, "the label left edge sits at the header x=12 (MUB-8)")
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

T.test("MUB-84: the city filter buttons carry their portal code beside the icon", function()
    -- The beta.5 playtest asked the filters to read their destinations: a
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

-- ---------------------------------------------------------------------------
-- Find a Portal tab (MUB-8)
-- ---------------------------------------------------------------------------

-- MUB-31: the addon speaks one role vocabulary: drivers offer portals,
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
        "the empty message uses the larger font (MUB-54 tweak 5)")
    T.ok(ui.selectedInfo.text:find("Select a Driver above to request a portal.", 1, true),
        "the no-selection hint uses the driver wording (MUB-31): " .. ui.selectedInfo.text)

    injectListings(client, { { name = "Test A", prices = { SW = 5 } } })
    ui:Refresh()
    T.ok(not ui.emptyState.shown, "empty state hides once a driver is listed")
    T.ok(ui.mageRows[1].shown, "the listing gets a row")
    T.clean(world)
end)

T.test("listing rows show name, zone, portal icons and prices", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    injectListings(client, {
        { name = "Test A", zone = "Thunder Bluff", prices = { SW = 5, IF = 0 } },
    })
    ui:Refresh()
    local row = ui.mageRows[1]
    T.ok(row.nameText.text:find("Test A", 1, true), "row names the mage")
    T.ok(row.nameText.text:find("|cff3FC7EB", 1, true), "the driver name rides in mage blue (MUB-60)")
    T.eq(row.zoneText.text, "Thunder Bluff", "row shows the mage's zone")

    -- SW = 5g, IF = FREE, DN not offered.
    T.ok(row.cells[1].icon.shown, "first portal cell visible")
    T.eq(row.cells[1].icon.texture, client.env.Muber.PortalByCode.SW.icon, "SW icon shown")
    T.ok(row.cells[1].price.text:find("5g", 1, true), "SW price shown")
    T.ok(row.cells[2].price.text:find("FREE", 1, true), "a 0 price renders as FREE")
    T.ok(row.cells[2].price.text:find("78c778", 1, true), "the FREE price uses the soft green")
    T.ok(not row.cells[3].icon.shown, "unoffered portals leave no cell")
    T.clean(world)
end)

T.test("MUB-78: the portal cells sit at the tightened pitch and three FREE prices still fit", function()
    -- The beta.5 playtest found the 68px cell pitch still leaves too much
    -- space between portal cells. The pitch tightens to 62px, the tightest
    -- that keeps three cells disjoint when every price reads "FREE" (the
    -- widest price, ~38px at GameFontHighlight): icon 20 + 4px gap + FREE 38
    -- = 62. The column then ends ~552px, clear of the Note column at 566.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    injectListings(client, { { name = "Test A", prices = { SW = 5, IF = 0, DN = 0 } } })
    ui:Refresh()
    local row = ui.mageRows[1]

    T.eq(row.cells[1].icon.points[1][4], 366, "the first portal cell starts under the Portals header")
    T.eq(row.cells[2].icon.points[1][4], 366 + 62, "the second cell sits one 62px pitch right")
    T.eq(row.cells[3].icon.points[1][4], 366 + 124, "the third cell sits two pitches right")

    -- The tightened pitch still fits the widest price: the third cell's
    -- icon (20px) + 4px gap + the ~38px "FREE" price ends before the Note
    -- column, so three FREE cells never overlap.
    local pitch = row.cells[2].icon.points[1][4] - row.cells[1].icon.points[1][4]
    T.ok(pitch < 68, "the cell pitch tightened below the old 68px")
    T.ok(row.cells[3].icon.points[1][4] + 20 + 4 + 38 < row.noteText.points[1][4],
        "three FREE cells still fit before the Note column")
    T.clean(world)
end)

T.test("MUB-79: the portal icons carry a city-name hover tooltip", function()
    -- The beta.5 playtest asked for a city-name tooltip on each portal icon.
    -- The icon texture stays visual-only: a Texture is not a script region, so
    -- EnableMouse/OnEnter on it would error in the live client. A transparent
    -- hover frame over the icon takes the mouse and carries the tooltip, and
    -- the text is the city name only.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    injectListings(client, { { name = "Test A", prices = { SW = 5, IF = 0 } } })
    ui:Refresh()
    local row = ui.mageRows[1]

    T.ok(not row.cells[1].icon.mouseEnabled, "the icon texture takes no mouse of its own")
    T.ok(row.cells[1].hover and row.cells[1].hover.mouseEnabled,
        "a hover frame over the icon takes the mouse so the tooltip fires in game")

    row.cells[1].hover:RunScript("OnEnter")
    local tip = client.env.GameTooltip.text or ""
    T.ok(tip:find("Stormwind", 1, true), "the first portal icon tooltip names Stormwind")
    T.eq(row.cells[1].icon.texture, client.env.Muber.PortalByCode.SW.icon, "the icon shows the SW art")

    row.cells[2].hover:RunScript("OnEnter")
    tip = client.env.GameTooltip.text or ""
    T.ok(tip:find("Ironforge", 1, true), "the second portal icon tooltip names Ironforge")
    T.clean(world)
end)

T.test("MUB-80: clicking the Find mage name opens a whisper", function()
    -- The name carries a transparent child button (the favButton pattern)
    -- whose click hands the listing's whisper address to ChatFrameUtil.
    -- SendTell, which only preps the chat edit box for the player to send,
    -- so this is not a protected send and needs no chat-lockdown deferral.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local whispered = nil
    client.env.ChatFrameUtil = { SendTell = function(name) whispered = name end }
    local ui = openWindow(client)

    injectListings(client, {
        { name = "Test A", whisperAddress = "TestA-Realm", zone = "Stormwind City", prices = {} },
    })
    ui:Refresh()
    local row = ui.mageRows[1]

    T.ok(row.nameButton, "the Find row carries a name click button")
    row.nameButton:RunScript("OnClick")
    T.eq(whispered, "TestA-Realm", "the whisper targets the listing's whisper address")

    -- Without a whisper address the display name is the fallback target.
    injectListings(client, { { name = "Test B", zone = "Stormwind City", prices = {} } })
    ui:Refresh()
    row = ui.mageRows[1]
    row.nameButton:RunScript("OnClick")
    T.eq(whispered, "Test B", "without an address the whisper falls back to the display name")
    T.clean(world)
end)

T.test("listing rows show the driver's average rating", function()
    -- The rating rides beacon field 11 and is stored on every listing, so
    -- every user sees every driver's score while browsing - not only the
    -- favorites they track. A driver with no reviews yet shows the star
    -- dimmed grey beside a "(no rating)" label, never a blank cell.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    injectListings(client, {
        { name = "Rated Mage", prices = { SW = 5 }, rating = 4.7 },
        { name = "Plain Mage", prices = { SW = 5 } },
    })
    ui:Refresh()

    -- Locate rows by name; listing order is the finder's job, not this test's.
    local ratedRow, plainRow
    for _, row in ipairs(ui.mageRows) do
        if row.mageName == "Rated Mage" then ratedRow = row
        elseif row.mageName == "Plain Mage" then plainRow = row end
    end
    T.ok(ratedRow and ratedRow.shown, "the rated mage is listed")
    T.ok(ratedRow.ratingIcon.shown, "the rated mage shows the star")
    T.eq(ratedRow.ratingText.text, "4.7", "the row shows the average to one decimal")
    T.eq(ratedRow.ratingIcon.vertexColor[1], 1, "the rated star keeps the natural tint")
    T.ok(plainRow and plainRow.shown, "the unrated mage is listed")
    T.ok(plainRow.ratingIcon.shown, "an unrated driver shows the star")
    T.eq(plainRow.ratingIcon.vertexColor[1], 0.4, "the unrated star is dimmed grey")
    T.eq(plainRow.ratingText.text, "(no rating)", "the unrated row carries the label")
    T.eq(plainRow.ratingText.textColor[1], 0.55, "the label renders in the grey placeholder tone")
    T.clean(world)
end)

T.test("selecting a row shows the gold border and the destination buttons", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    injectListings(client, {
        { name = "Test A", prices = { SW = 5, IF = 3 } },
    })
    ui:Refresh()
    local row = ui.mageRows[1]
    row:RunScript("OnClick")
    T.eq(ui.selectedMage, "Test A", "click selects the mage")
    T.ok(row.border.parts[1].shown, "selected row shows its gold border")
    T.ok(ui.destButtons[1].button.shown, "first destination button visible")
    T.eq(ui.destButtons[1].portalCode, "SW", "first destination is SW")
    T.ok(ui.destButtons[1].border.parts[1].shown, "selected destination shows its gold border")
    T.eq(ui.selectedPortal, "SW", "the filter-less selection lands on the first portal")
    T.ok(ui.selectedInfo.text:find("Test A", 1, true), "selection label names the mage")
    T.ok(ui.selectedInfo.text:find("|cff3FC7EB", 1, true), "the selection label carries the mage blue name (MUB-60)")

    -- Clicking the second destination button switches the selection.
    ui.destButtons[2].button:RunScript("OnClick")
    T.eq(ui.selectedPortal, "IF", "destination button selects its portal")
    T.ok(not ui.destButtons[1].border.parts[1].shown, "first border hides")
    T.ok(ui.destButtons[2].border.parts[1].shown, "second border shows")

    -- The request button sends with the destination; MUB-23 removed the tip
    -- rider, so the request carries the listing's IF price (3).
    ui.requestButton:RunScript("OnClick")
    T.eq(#client.env.MuberDB.outgoing, 1, "an outgoing request was recorded")
    T.eq(client.env.MuberDB.outgoing[1].portalCode, "IF", "the request carries the chosen destination")
    T.eq(client.env.MuberDB.outgoing[1].price, 3, "the request carries the listed price")
    T.ok(ui.outgoingInfo.text:find("Latest request", 1, true), "the latest-request line updates")
    T.ok(ui.outgoingInfo.text:find("|cff3FC7EB", 1, true), "the line carries the mage blue name (MUB-60)")
    T.ok(ui.outgoingInfo.text:find("Ironforge", 1, true), "the line names the destination")
    T.ok(ui.outgoingInfo.text:find("Pending", 1, true), "the line shows the pending status")

    -- beta.5 color round: the outgoing request status follows the calm
    -- palette (soft green accepted, dusty rose declined).
    client.env.MuberDB.outgoing[1].status = "Accepted"
    ui:Refresh()
    T.ok(ui.outgoingInfo.text:find("78c778", 1, true), "Accepted shows the soft green status")
    client.env.MuberDB.outgoing[1].status = "Declined"
    ui:Refresh()
    T.ok(ui.outgoingInfo.text:find("cc7777", 1, true), "Declined shows the dusty rose status")
    T.clean(world)
end)

-- MUB-27: the request button must not be actionable without an offering mage
-- selected. The beta.5 playtest (MUB-54) asked for the button to be hidden
-- entirely instead of greyed: a disabled button still drew a dead grey block
-- inside the request box. RefreshFind shows it only with a selection; the
-- OnClick guard stays as defense for every path a hidden button could still
-- take. Show/Hide is not combat-protected, so no lockdown deferral is needed.

T.test("MUB-54: the Request Portal button hides without a selection", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    -- No listing and no selection: the button is not visible at all.
    T.eq(ui.requestButton.shown, false, "Request Portal starts hidden with no selection")
    ui.requestButton:RunScript("OnClick")
    T.eq(#client.env.MuberDB.outgoing, 0, "the guard refuses the click as defense")

    -- A selection brings it back.
    injectListings(client, { { name = "Test A", prices = { SW = 5 } } })
    ui:Refresh()
    ui.mageRows[1]:RunScript("OnClick")
    T.eq(ui.requestButton.shown, true, "Request Portal shows once a mage and portal are selected")
    ui.requestButton:RunScript("OnClick")
    T.eq(#client.env.MuberDB.outgoing, 1, "the shown button sends the request")
    T.clean(world)
end)

T.test("an expired or filtered-out selection clears itself", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    local NS = client.env.Muber

    injectListings(client, { { name = "Test A", prices = { SW = 5, IF = 3 } } })
    ui:Refresh()
    ui.mageRows[1]:RunScript("OnClick")
    T.eq(ui.selectedMage, "Test A", "selection made")

    -- The listing expires: the selection must clear on the next refresh.
    local key = NS.Util.NameKey("Test A")
    NS.State.listings[key].seen = NS.Util.Now() - (NS.Constants.ListingTTL + 1)
    ui:Refresh()
    T.eq(ui.selectedMage, nil, "expired selection clears")
    T.eq(ui.selectedPortal, nil, "expired destination clears")
    -- MUB-27/MUB-54: the button follows the selection back down and hides.
    T.eq(ui.requestButton.shown, false, "the request button hides again with the selection")

    -- Fresh listing, select again, then hide it behind the filter.
    NS.State.listings[key].seen = NS.Util.Now()
    ui:Refresh()
    ui.mageRows[1]:RunScript("OnClick")
    T.eq(ui.selectedMage, "Test A", "selection restored")
    ui.filterButtons[2].button:RunScript("OnClick") -- SW filter; listing offers SW, stays
    T.eq(ui.selectedPortal, "SW", "SW filter keeps the SW selection")
    ui.filterButtons[3].button:RunScript("OnClick") -- IF filter... listing offers IF too
    T.eq(ui.selectedPortal, "IF", "IF filter keeps the IF selection")

    -- A listing that does not offer the filter city loses its selection.
    NS.State.listings[key].prices = { SW = 5 }
    ui.filterButtons[3].button:RunScript("OnClick") -- IF filter, no longer offered
    T.eq(ui.selectedMage, nil, "selection clears when the filter hides the portal")
    T.eq(ui.findFilter, "IF", "the filter itself stays selected")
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

T.test("the status line reports the network state and listing count", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    local connected = client.env.Muber.Transport.OnNetwork()
    if connected then
        T.ok(ui.statusText.text:find("Connected - ", 1, true),
            "connected status shown: " .. tostring(ui.statusText.text))
        T.ok(ui.statusText.text:find("0 Drivers offering", 1, true), "listing count starts at zero")
        -- The online text carries the same green the My Portals offering
        -- state uses, so both tabs colour a live service identically.
        T.ok(ui.statusText.text:find("78c778", 1, true),
            "the online text uses the offering green: " .. tostring(ui.statusText.text))
        injectListings(client, { { name = "Test A", prices = { SW = 5 } } })
        ui:Refresh()
        T.ok(ui.statusText.text:find("1 Drivers offering", 1, true), "listing count follows the list")
    else
        T.ok(ui.statusText.text:find("Disconnected", 1, true), "disconnected status shown")
    end
    -- MUB-21, beta.4 playtest: the indicator was a neon SetColorTexture
    -- square; it is now Blizzard's own presence circle from the friends
    -- frame, used untinted (the soft colors are baked into the art), same
    -- as Blizzard_SocialUIShared/SocialUIUtil.lua's presence map.
    local expectedAtlas = connected
        and client.env.Muber.Constants.PresenceDots.Online
        or client.env.Muber.Constants.PresenceDots.Offline
    T.eq(ui.statusDot.atlas, expectedAtlas, "the indicator is the Blizzard presence circle")
    T.ok(not ui.statusDot.colorTexture, "the indicator is not tinted with a raw color")

    -- beta.5 color round: force the offline state (the harness client is
    -- always joined to MuberNet) and pin the calmer text palette: dusty
    -- rose, not the neon ffff5555.
    for index, entry in ipairs(client.channelList) do
        if entry[2] == client.env.Muber.NetworkChannel then client.channelList[index] = nil end
    end
    ui:Refresh()
    T.ok(ui.statusText.text:find("cc7777", 1, true),
        "the offline text uses the dusty rose: " .. tostring(ui.statusText.text))
    T.ok(not ui.statusText.text:find("ff5555", 1, true), "the offline text is not neon")
    T.eq(ui.statusDot.atlas, client.env.Muber.Constants.PresenceDots.Offline,
        "the offline indicator is the shared red circle")
    T.clean(world)
end)

T.test("the status dot is vertically centred on the status label", function()
    -- The 19px circle anchored TOPLEFT at a hand-computed offset read low
    -- against GameFontNormal in game: the offset assumed a taller line than
    -- the font has. Anchoring the dot's RIGHT edge to the label's LEFT edge
    -- midpoint (the label's vertical centre) keeps the circle centred on
    -- the text at any font height.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    local point = ui.statusDot.points[1]
    T.eq(point[1], "RIGHT", "the dot anchors by its right edge")
    T.eq(point[2], ui.muberNetLabel, "the dot anchors to the status label itself")
    T.eq(point[3], "LEFT", "the label's LEFT edge midpoint is the label's vertical centre")
    T.eq(point[4], -6, "the dot keeps its 6px gap to the label")
    T.eq(point[5], 0, "the dot shares the label's vertical centre")
    T.eq(ui.statusDot:GetNumPoints(), 1, "the dot carries exactly one anchor")
    T.clean(world)
end)

T.test("F3: driver rows are single-row table cells under the column headers", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    injectListings(client, { { name = "Test A", prices = { SW = 5 } } })
    ui:Refresh()

    local row = ui.mageRows[1]
    T.eq(row.height, 26, "a listing row is 26px tall")
    T.eq(row.nameText.points[1][1], "LEFT", "the name centers vertically on the row")
    T.eq(row.nameText.points[1][5], 0, "the name shares the row's vertical centre")
    T.eq(row.nameText.width, 232, "the name column fits the 25-char Forever name cap")
    T.eq(row.zoneText.points[1][4], 240, "the zone keeps its column x")
    T.eq(row.zoneText.points[1][5], 0, "the zone shares the row's vertical centre")
    T.eq(row.cells[1].icon.points[1][4], 366, "portal cells start under the Portals header")
    T.eq(row.cells[1].icon.points[1][5], -3, "portal cells sit on the single row")
    T.eq(row.cells[3].icon.points[1][4], 366 + 2 * 62, "the cells keep the 62px pitch")
    T.eq(row.noteText.points[1][4], 566, "the note column follows the portal cells")
    T.eq(row.noteText.points[1][5], 0, "the note shares the row's vertical centre")
    T.eq(row.ratingIcon.points[1][4], 1006, "the rating keeps its column")
    T.eq(row.ratingIcon.points[1][5], -5, "the rating icon centers on the row")
    T.eq(row.favButton.points[1][4], 1164, "the favorite toggle keeps its column")
    T.eq(#ui.findHeaders, 6, "the column headers are back")
    T.eq(ui.findHeaders[1].text, "Mage", "the first column header is Mage")
    T.eq(ui.findHeaders[1].points[1][5], -66, "the headers sit on the header band")
    T.eq(ui.findHeaderDivider.points[1][5], -82, "the divider sits below the headers")
    T.ok(ui.findSectionHeaders[1] and ui.findSectionHeaders[1].shown, "a section header renders above the first group")
    T.clean(world)
end)
T.test("F3: section headers group In your zone above Elsewhere", function()
    local world = T.newWorld()
    local client = world:addClient("Solo") -- zone: Stormwind City
    T.settle(world)
    local ui = openWindow(client)
    injectListings(client, {
        { name = "Here Mage", zone = "Stormwind City", prices = { SW = 5 } },
        { name = "Away Mage", zone = "Ironforge", prices = { IF = 2 } },
    })
    ui:Refresh()
    T.eq(ui.findSectionHeaders[1].text, "In your zone (1)", "the local group heads the list")
    T.eq(ui.findSectionHeaders[2].text, "Elsewhere (1)", "the away group follows")
    T.eq(ui.mageRows[1].nameText.text:find("Here Mage", 1, true) and true or false, true, "the local driver renders first")
    T.eq(ui.mageRows[2].nameText.text:find("Away Mage", 1, true) and true or false, true, "the away driver renders second")
    T.clean(world)
end)
T.test("MUB-78: the portal cells sit at the tightened pitch and three FREE prices still fit", function()
    -- The beta.5 playtest found the 68px cell pitch still leaves too much
    -- space between portal cells. The pitch tightens to 62px, the tightest
    -- that keeps three cells disjoint when every price reads "FREE" (the
    -- widest price, ~38px at GameFontHighlight): icon 20 + 4px gap + FREE 38
    -- = 62. The column then ends ~552px, clear of the Note column at 566.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    injectListings(client, { { name = "Test A", prices = { SW = 5, IF = 0, DN = 0 } } })
    ui:Refresh()
    local row = ui.mageRows[1]

    T.eq(row.cells[1].icon.points[1][4], 366, "the first portal cell starts under the Portals header")
    T.eq(row.cells[2].icon.points[1][4], 366 + 62, "the second cell sits one 62px pitch right")
    T.eq(row.cells[3].icon.points[1][4], 366 + 124, "the third cell sits two pitches right")

    -- The tightened pitch still fits the widest price: the third cell's
    -- icon (20px) + 4px gap + the ~38px "FREE" price ends before the Note
    -- column, so three FREE cells never overlap.
    local pitch = row.cells[2].icon.points[1][4] - row.cells[1].icon.points[1][4]
    T.ok(pitch < 68, "the cell pitch tightened below the old 68px")
    T.ok(row.cells[3].icon.points[1][4] + 20 + 4 + 38 < row.noteText.points[1][4],
        "three FREE cells still fit before the Note column")
    T.clean(world)
end)

T.test("MUB-79: the portal icons carry a city-name hover tooltip", function()
    -- The beta.5 playtest asked for a city-name tooltip on each portal icon.
    -- The icon texture stays visual-only: a Texture is not a script region, so
    -- EnableMouse/OnEnter on it would error in the live client. A transparent
    -- hover frame over the icon takes the mouse and carries the tooltip, and
    -- the text is the city name only.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    injectListings(client, { { name = "Test A", prices = { SW = 5, IF = 0 } } })
    ui:Refresh()
    local row = ui.mageRows[1]

    T.ok(not row.cells[1].icon.mouseEnabled, "the icon texture takes no mouse of its own")
    T.ok(row.cells[1].hover and row.cells[1].hover.mouseEnabled,
        "a hover frame over the icon takes the mouse so the tooltip fires in game")

    row.cells[1].hover:RunScript("OnEnter")
    local tip = client.env.GameTooltip.text or ""
    T.ok(tip:find("Stormwind", 1, true), "the first portal icon tooltip names Stormwind")
    T.eq(row.cells[1].icon.texture, client.env.Muber.PortalByCode.SW.icon, "the icon shows the SW art")

    row.cells[2].hover:RunScript("OnEnter")
    tip = client.env.GameTooltip.text or ""
    T.ok(tip:find("Ironforge", 1, true), "the second portal icon tooltip names Ironforge")
    T.clean(world)
end)

T.test("MUB-80: clicking the Find mage name opens a whisper", function()
    -- The name carries a transparent child button (the favButton pattern)
    -- whose click hands the listing's whisper address to ChatFrameUtil.
    -- SendTell, which only preps the chat edit box for the player to send,
    -- so this is not a protected send and needs no chat-lockdown deferral.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local whispered = nil
    client.env.ChatFrameUtil = { SendTell = function(name) whispered = name end }
    local ui = openWindow(client)

    injectListings(client, {
        { name = "Test A", whisperAddress = "TestA-Realm", zone = "Stormwind City", prices = {} },
    })
    ui:Refresh()
    local row = ui.mageRows[1]

    T.ok(row.nameButton, "the Find row carries a name click button")
    row.nameButton:RunScript("OnClick")
    T.eq(whispered, "TestA-Realm", "the whisper targets the listing's whisper address")

    -- Without a whisper address the display name is the fallback target.
    injectListings(client, { { name = "Test B", zone = "Stormwind City", prices = {} } })
    ui:Refresh()
    row = ui.mageRows[1]
    row.nameButton:RunScript("OnClick")
    T.eq(whispered, "Test B", "without an address the whisper falls back to the display name")
    T.clean(world)
end)

T.test("listing rows show the driver's average rating", function()
    -- The rating rides beacon field 11 and is stored on every listing, so
    -- every user sees every driver's score while browsing - not only the
    -- favorites they track. A driver with no reviews yet shows the star
    -- dimmed grey beside a "(no rating)" label, never a blank cell.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    injectListings(client, {
        { name = "Rated Mage", prices = { SW = 5 }, rating = 4.7 },
        { name = "Plain Mage", prices = { SW = 5 } },
    })
    ui:Refresh()

    -- Locate rows by name; listing order is the finder's job, not this test's.
    local ratedRow, plainRow
    for _, row in ipairs(ui.mageRows) do
        if row.mageName == "Rated Mage" then ratedRow = row
        elseif row.mageName == "Plain Mage" then plainRow = row end
    end
    T.ok(ratedRow and ratedRow.shown, "the rated mage is listed")
    T.ok(ratedRow.ratingIcon.shown, "the rated mage shows the star")
    T.eq(ratedRow.ratingText.text, "4.7", "the row shows the average to one decimal")
    T.eq(ratedRow.ratingIcon.vertexColor[1], 1, "the rated star keeps the natural tint")
    T.ok(plainRow and plainRow.shown, "the unrated mage is listed")
    T.ok(plainRow.ratingIcon.shown, "an unrated driver shows the star")
    T.eq(plainRow.ratingIcon.vertexColor[1], 0.4, "the unrated star is dimmed grey")
    T.eq(plainRow.ratingText.text, "(no rating)", "the unrated row carries the label")
    T.eq(plainRow.ratingText.textColor[1], 0.55, "the label renders in the grey placeholder tone")
    T.clean(world)
end)

T.test("selecting a row shows the gold border and the destination buttons", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    injectListings(client, {
        { name = "Test A", prices = { SW = 5, IF = 3 } },
    })
    ui:Refresh()
    local row = ui.mageRows[1]
    row:RunScript("OnClick")
    T.eq(ui.selectedMage, "Test A", "click selects the mage")
    T.ok(row.border.parts[1].shown, "selected row shows its gold border")
    T.ok(ui.destButtons[1].button.shown, "first destination button visible")
    T.eq(ui.destButtons[1].portalCode, "SW", "first destination is SW")
    T.ok(ui.destButtons[1].border.parts[1].shown, "selected destination shows its gold border")
    T.eq(ui.selectedPortal, "SW", "the filter-less selection lands on the first portal")
    T.ok(ui.selectedInfo.text:find("Test A", 1, true), "selection label names the mage")
    T.ok(ui.selectedInfo.text:find("|cff3FC7EB", 1, true), "the selection label carries the mage blue name (MUB-60)")

    -- Clicking the second destination button switches the selection.
    ui.destButtons[2].button:RunScript("OnClick")
    T.eq(ui.selectedPortal, "IF", "destination button selects its portal")
    T.ok(not ui.destButtons[1].border.parts[1].shown, "first border hides")
    T.ok(ui.destButtons[2].border.parts[1].shown, "second border shows")

    -- The request button sends with the destination; MUB-23 removed the tip
    -- rider, so the request carries the listing's IF price (3).
    ui.requestButton:RunScript("OnClick")
    T.eq(#client.env.MuberDB.outgoing, 1, "an outgoing request was recorded")
    T.eq(client.env.MuberDB.outgoing[1].portalCode, "IF", "the request carries the chosen destination")
    T.eq(client.env.MuberDB.outgoing[1].price, 3, "the request carries the listed price")
    T.ok(ui.outgoingInfo.text:find("Latest request", 1, true), "the latest-request line updates")
    T.ok(ui.outgoingInfo.text:find("|cff3FC7EB", 1, true), "the line carries the mage blue name (MUB-60)")
    T.ok(ui.outgoingInfo.text:find("Ironforge", 1, true), "the line names the destination")
    T.ok(ui.outgoingInfo.text:find("Pending", 1, true), "the line shows the pending status")

    -- beta.5 color round: the outgoing request status follows the calm
    -- palette (soft green accepted, dusty rose declined).
    client.env.MuberDB.outgoing[1].status = "Accepted"
    ui:Refresh()
    T.ok(ui.outgoingInfo.text:find("78c778", 1, true), "Accepted shows the soft green status")
    client.env.MuberDB.outgoing[1].status = "Declined"
    ui:Refresh()
    T.ok(ui.outgoingInfo.text:find("cc7777", 1, true), "Declined shows the dusty rose status")
    T.clean(world)
end)

-- MUB-27: the request button must not be actionable without an offering mage
-- selected. The beta.5 playtest (MUB-54) asked for the button to be hidden
-- entirely instead of greyed: a disabled button still drew a dead grey block
-- inside the request box. RefreshFind shows it only with a selection; the
-- OnClick guard stays as defense for every path a hidden button could still
-- take. Show/Hide is not combat-protected, so no lockdown deferral is needed.

T.test("MUB-54: the Request Portal button hides without a selection", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    -- No listing and no selection: the button is not visible at all.
    T.eq(ui.requestButton.shown, false, "Request Portal starts hidden with no selection")
    ui.requestButton:RunScript("OnClick")
    T.eq(#client.env.MuberDB.outgoing, 0, "the guard refuses the click as defense")

    -- A selection brings it back.
    injectListings(client, { { name = "Test A", prices = { SW = 5 } } })
    ui:Refresh()
    ui.mageRows[1]:RunScript("OnClick")
    T.eq(ui.requestButton.shown, true, "Request Portal shows once a mage and portal are selected")
    ui.requestButton:RunScript("OnClick")
    T.eq(#client.env.MuberDB.outgoing, 1, "the shown button sends the request")
    T.clean(world)
end)

T.test("an expired or filtered-out selection clears itself", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    local NS = client.env.Muber

    injectListings(client, { { name = "Test A", prices = { SW = 5, IF = 3 } } })
    ui:Refresh()
    ui.mageRows[1]:RunScript("OnClick")
    T.eq(ui.selectedMage, "Test A", "selection made")

    -- The listing expires: the selection must clear on the next refresh.
    local key = NS.Util.NameKey("Test A")
    NS.State.listings[key].seen = NS.Util.Now() - (NS.Constants.ListingTTL + 1)
    ui:Refresh()
    T.eq(ui.selectedMage, nil, "expired selection clears")
    T.eq(ui.selectedPortal, nil, "expired destination clears")
    -- MUB-27/MUB-54: the button follows the selection back down and hides.
    T.eq(ui.requestButton.shown, false, "the request button hides again with the selection")

    -- Fresh listing, select again, then hide it behind the filter.
    NS.State.listings[key].seen = NS.Util.Now()
    ui:Refresh()
    ui.mageRows[1]:RunScript("OnClick")
    T.eq(ui.selectedMage, "Test A", "selection restored")
    ui.filterButtons[2].button:RunScript("OnClick") -- SW filter; listing offers SW, stays
    T.eq(ui.selectedPortal, "SW", "SW filter keeps the SW selection")
    ui.filterButtons[3].button:RunScript("OnClick") -- IF filter... listing offers IF too
    T.eq(ui.selectedPortal, "IF", "IF filter keeps the IF selection")

    -- A listing that does not offer the filter city loses its selection.
    NS.State.listings[key].prices = { SW = 5 }
    ui.filterButtons[3].button:RunScript("OnClick") -- IF filter, no longer offered
    T.eq(ui.selectedMage, nil, "selection clears when the filter hides the portal")
    T.eq(ui.findFilter, "IF", "the filter itself stays selected")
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

T.test("the status line reports the network state and listing count", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    local connected = client.env.Muber.Transport.OnNetwork()
    if connected then
        T.ok(ui.statusText.text:find("Connected - ", 1, true),
            "connected status shown: " .. tostring(ui.statusText.text))
        T.ok(ui.statusText.text:find("0 Drivers offering", 1, true), "listing count starts at zero")
        -- The online text carries the same green the My Portals offering
        -- state uses, so both tabs colour a live service identically.
        T.ok(ui.statusText.text:find("78c778", 1, true),
            "the online text uses the offering green: " .. tostring(ui.statusText.text))
        injectListings(client, { { name = "Test A", prices = { SW = 5 } } })
        ui:Refresh()
        T.ok(ui.statusText.text:find("1 Drivers offering", 1, true), "listing count follows the list")
    else
        T.ok(ui.statusText.text:find("Disconnected", 1, true), "disconnected status shown")
    end
    -- MUB-21, beta.4 playtest: the indicator was a neon SetColorTexture
    -- square; it is now Blizzard's own presence circle from the friends
    -- frame, used untinted (the soft colors are baked into the art), same
    -- as Blizzard_SocialUIShared/SocialUIUtil.lua's presence map.
    local expectedAtlas = connected
        and client.env.Muber.Constants.PresenceDots.Online
        or client.env.Muber.Constants.PresenceDots.Offline
    T.eq(ui.statusDot.atlas, expectedAtlas, "the indicator is the Blizzard presence circle")
    T.ok(not ui.statusDot.colorTexture, "the indicator is not tinted with a raw color")

    -- beta.5 color round: force the offline state (the harness client is
    -- always joined to MuberNet) and pin the calmer text palette: dusty
    -- rose, not the neon ffff5555.
    for index, entry in ipairs(client.channelList) do
        if entry[2] == client.env.Muber.NetworkChannel then client.channelList[index] = nil end
    end
    ui:Refresh()
    T.ok(ui.statusText.text:find("cc7777", 1, true),
        "the offline text uses the dusty rose: " .. tostring(ui.statusText.text))
    T.ok(not ui.statusText.text:find("ff5555", 1, true), "the offline text is not neon")
    T.eq(ui.statusDot.atlas, client.env.Muber.Constants.PresenceDots.Offline,
        "the offline indicator is the shared red circle")
    T.clean(world)
end)

T.test("the status dot is vertically centred on the status label", function()
    -- The 19px circle anchored TOPLEFT at a hand-computed offset read low
    -- against GameFontNormal in game: the offset assumed a taller line than
    -- the font has. Anchoring the dot's RIGHT edge to the label's LEFT edge
    -- midpoint (the label's vertical centre) keeps the circle centred on
    -- the text at any font height.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    local point = ui.statusDot.points[1]
    T.eq(point[1], "RIGHT", "the dot anchors by its right edge")
    T.eq(point[2], ui.muberNetLabel, "the dot anchors to the status label itself")
    T.eq(point[3], "LEFT", "the label's LEFT edge midpoint is the label's vertical centre")
    T.eq(point[4], -6, "the dot keeps its 6px gap to the label")
    T.eq(point[5], 0, "the dot shares the label's vertical centre")
    T.eq(ui.statusDot:GetNumPoints(), 1, "the dot carries exactly one anchor")
    T.clean(world)
end)

T.test("MUB-78: the portal cells sit at the tightened pitch and three FREE prices still fit", function()
    -- The beta.5 playtest found the 68px cell pitch still leaves too much
    -- space between portal cells. The pitch tightens to 62px, the tightest
    -- that keeps three cells disjoint when every price reads "FREE" (the
    -- widest price, ~38px at GameFontHighlight): icon 20 + 4px gap + FREE 38
    -- = 62. The column then ends ~552px, clear of the Note column at 566.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    injectListings(client, { { name = "Test A", prices = { SW = 5, IF = 0, DN = 0 } } })
    ui:Refresh()
    local row = ui.mageRows[1]

    T.eq(row.cells[1].icon.points[1][4], 366, "the first portal cell starts under the Portals header")
    T.eq(row.cells[2].icon.points[1][4], 366 + 62, "the second cell sits one 62px pitch right")
    T.eq(row.cells[3].icon.points[1][4], 366 + 124, "the third cell sits two pitches right")

    -- The tightened pitch still fits the widest price: the third cell's
    -- icon (20px) + 4px gap + the ~38px "FREE" price ends before the Note
    -- column, so three FREE cells never overlap.
    local pitch = row.cells[2].icon.points[1][4] - row.cells[1].icon.points[1][4]
    T.ok(pitch < 68, "the cell pitch tightened below the old 68px")
    T.ok(row.cells[3].icon.points[1][4] + 20 + 4 + 38 < row.noteText.points[1][4],
        "three FREE cells still fit before the Note column")
    T.clean(world)
end)

T.test("MUB-79: the portal icons carry a city-name hover tooltip", function()
    -- The beta.5 playtest asked for a city-name tooltip on each portal icon.
    -- The icon texture stays visual-only: a Texture is not a script region, so
    -- EnableMouse/OnEnter on it would error in the live client. A transparent
    -- hover frame over the icon takes the mouse and carries the tooltip, and
    -- the text is the city name only.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    injectListings(client, { { name = "Test A", prices = { SW = 5, IF = 0 } } })
    ui:Refresh()
    local row = ui.mageRows[1]

    T.ok(not row.cells[1].icon.mouseEnabled, "the icon texture takes no mouse of its own")
    T.ok(row.cells[1].hover and row.cells[1].hover.mouseEnabled,
        "a hover frame over the icon takes the mouse so the tooltip fires in game")

    row.cells[1].hover:RunScript("OnEnter")
    local tip = client.env.GameTooltip.text or ""
    T.ok(tip:find("Stormwind", 1, true), "the first portal icon tooltip names Stormwind")
    T.eq(row.cells[1].icon.texture, client.env.Muber.PortalByCode.SW.icon, "the icon shows the SW art")

    row.cells[2].hover:RunScript("OnEnter")
    tip = client.env.GameTooltip.text or ""
    T.ok(tip:find("Ironforge", 1, true), "the second portal icon tooltip names Ironforge")
    T.clean(world)
end)

T.test("MUB-80: clicking the Find mage name opens a whisper", function()
    -- The name carries a transparent child button (the favButton pattern)
    -- whose click hands the listing's whisper address to ChatFrameUtil.
    -- SendTell, which only preps the chat edit box for the player to send,
    -- so this is not a protected send and needs no chat-lockdown deferral.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local whispered = nil
    client.env.ChatFrameUtil = { SendTell = function(name) whispered = name end }
    local ui = openWindow(client)

    injectListings(client, {
        { name = "Test A", whisperAddress = "TestA-Realm", zone = "Stormwind City", prices = {} },
    })
    ui:Refresh()
    local row = ui.mageRows[1]

    T.ok(row.nameButton, "the Find row carries a name click button")
    row.nameButton:RunScript("OnClick")
    T.eq(whispered, "TestA-Realm", "the whisper targets the listing's whisper address")

    -- Without a whisper address the display name is the fallback target.
    injectListings(client, { { name = "Test B", zone = "Stormwind City", prices = {} } })
    ui:Refresh()
    row = ui.mageRows[1]
    row.nameButton:RunScript("OnClick")
    T.eq(whispered, "Test B", "without an address the whisper falls back to the display name")
    T.clean(world)
end)

T.test("listing rows show the driver's average rating", function()
    -- The rating rides beacon field 11 and is stored on every listing, so
    -- every user sees every driver's score while browsing - not only the
    -- favorites they track. A driver with no reviews yet shows the star
    -- dimmed grey beside a "(no rating)" label, never a blank cell.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    injectListings(client, {
        { name = "Rated Mage", prices = { SW = 5 }, rating = 4.7 },
        { name = "Plain Mage", prices = { SW = 5 } },
    })
    ui:Refresh()

    -- Locate rows by name; listing order is the finder's job, not this test's.
    local ratedRow, plainRow
    for _, row in ipairs(ui.mageRows) do
        if row.mageName == "Rated Mage" then ratedRow = row
        elseif row.mageName == "Plain Mage" then plainRow = row end
    end
    T.ok(ratedRow and ratedRow.shown, "the rated mage is listed")
    T.ok(ratedRow.ratingIcon.shown, "the rated mage shows the star")
    T.eq(ratedRow.ratingText.text, "4.7", "the row shows the average to one decimal")
    T.eq(ratedRow.ratingIcon.vertexColor[1], 1, "the rated star keeps the natural tint")
    T.ok(plainRow and plainRow.shown, "the unrated mage is listed")
    T.ok(plainRow.ratingIcon.shown, "an unrated driver shows the star")
    T.eq(plainRow.ratingIcon.vertexColor[1], 0.4, "the unrated star is dimmed grey")
    T.eq(plainRow.ratingText.text, "(no rating)", "the unrated row carries the label")
    T.eq(plainRow.ratingText.textColor[1], 0.55, "the label renders in the grey placeholder tone")
    T.clean(world)
end)

T.test("selecting a row shows the gold border and the destination buttons", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    injectListings(client, {
        { name = "Test A", prices = { SW = 5, IF = 3 } },
    })
    ui:Refresh()
    local row = ui.mageRows[1]
    row:RunScript("OnClick")
    T.eq(ui.selectedMage, "Test A", "click selects the mage")
    T.ok(row.border.parts[1].shown, "selected row shows its gold border")
    T.ok(ui.destButtons[1].button.shown, "first destination button visible")
    T.eq(ui.destButtons[1].portalCode, "SW", "first destination is SW")
    T.ok(ui.destButtons[1].border.parts[1].shown, "selected destination shows its gold border")
    T.eq(ui.selectedPortal, "SW", "the filter-less selection lands on the first portal")
    T.ok(ui.selectedInfo.text:find("Test A", 1, true), "selection label names the mage")
    T.ok(ui.selectedInfo.text:find("|cff3FC7EB", 1, true), "the selection label carries the mage blue name (MUB-60)")

    -- Clicking the second destination button switches the selection.
    ui.destButtons[2].button:RunScript("OnClick")
    T.eq(ui.selectedPortal, "IF", "destination button selects its portal")
    T.ok(not ui.destButtons[1].border.parts[1].shown, "first border hides")
    T.ok(ui.destButtons[2].border.parts[1].shown, "second border shows")

    -- The request button sends with the destination; MUB-23 removed the tip
    -- rider, so the request carries the listing's IF price (3).
    ui.requestButton:RunScript("OnClick")
    T.eq(#client.env.MuberDB.outgoing, 1, "an outgoing request was recorded")
    T.eq(client.env.MuberDB.outgoing[1].portalCode, "IF", "the request carries the chosen destination")
    T.eq(client.env.MuberDB.outgoing[1].price, 3, "the request carries the listed price")
    T.ok(ui.outgoingInfo.text:find("Latest request", 1, true), "the latest-request line updates")
    T.ok(ui.outgoingInfo.text:find("|cff3FC7EB", 1, true), "the line carries the mage blue name (MUB-60)")
    T.ok(ui.outgoingInfo.text:find("Ironforge", 1, true), "the line names the destination")
    T.ok(ui.outgoingInfo.text:find("Pending", 1, true), "the line shows the pending status")

    -- beta.5 color round: the outgoing request status follows the calm
    -- palette (soft green accepted, dusty rose declined).
    client.env.MuberDB.outgoing[1].status = "Accepted"
    ui:Refresh()
    T.ok(ui.outgoingInfo.text:find("78c778", 1, true), "Accepted shows the soft green status")
    client.env.MuberDB.outgoing[1].status = "Declined"
    ui:Refresh()
    T.ok(ui.outgoingInfo.text:find("cc7777", 1, true), "Declined shows the dusty rose status")
    T.clean(world)
end)

-- MUB-27: the request button must not be actionable without an offering mage
-- selected. The beta.5 playtest (MUB-54) asked for the button to be hidden
-- entirely instead of greyed: a disabled button still drew a dead grey block
-- inside the request box. RefreshFind shows it only with a selection; the
-- OnClick guard stays as defense for every path a hidden button could still
-- take. Show/Hide is not combat-protected, so no lockdown deferral is needed.

T.test("MUB-54: the Request Portal button hides without a selection", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    -- No listing and no selection: the button is not visible at all.
    T.eq(ui.requestButton.shown, false, "Request Portal starts hidden with no selection")
    ui.requestButton:RunScript("OnClick")
    T.eq(#client.env.MuberDB.outgoing, 0, "the guard refuses the click as defense")

    -- A selection brings it back.
    injectListings(client, { { name = "Test A", prices = { SW = 5 } } })
    ui:Refresh()
    ui.mageRows[1]:RunScript("OnClick")
    T.eq(ui.requestButton.shown, true, "Request Portal shows once a mage and portal are selected")
    ui.requestButton:RunScript("OnClick")
    T.eq(#client.env.MuberDB.outgoing, 1, "the shown button sends the request")
    T.clean(world)
end)

T.test("an expired or filtered-out selection clears itself", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    local NS = client.env.Muber

    injectListings(client, { { name = "Test A", prices = { SW = 5, IF = 3 } } })
    ui:Refresh()
    ui.mageRows[1]:RunScript("OnClick")
    T.eq(ui.selectedMage, "Test A", "selection made")

    -- The listing expires: the selection must clear on the next refresh.
    local key = NS.Util.NameKey("Test A")
    NS.State.listings[key].seen = NS.Util.Now() - (NS.Constants.ListingTTL + 1)
    ui:Refresh()
    T.eq(ui.selectedMage, nil, "expired selection clears")
    T.eq(ui.selectedPortal, nil, "expired destination clears")
    -- MUB-27/MUB-54: the button follows the selection back down and hides.
    T.eq(ui.requestButton.shown, false, "the request button hides again with the selection")

    -- Fresh listing, select again, then hide it behind the filter.
    NS.State.listings[key].seen = NS.Util.Now()
    ui:Refresh()
    ui.mageRows[1]:RunScript("OnClick")
    T.eq(ui.selectedMage, "Test A", "selection restored")
    ui.filterButtons[2].button:RunScript("OnClick") -- SW filter; listing offers SW, stays
    T.eq(ui.selectedPortal, "SW", "SW filter keeps the SW selection")
    ui.filterButtons[3].button:RunScript("OnClick") -- IF filter... listing offers IF too
    T.eq(ui.selectedPortal, "IF", "IF filter keeps the IF selection")

    -- A listing that does not offer the filter city loses its selection.
    NS.State.listings[key].prices = { SW = 5 }
    ui.filterButtons[3].button:RunScript("OnClick") -- IF filter, no longer offered
    T.eq(ui.selectedMage, nil, "selection clears when the filter hides the portal")
    T.eq(ui.findFilter, "IF", "the filter itself stays selected")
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

T.test("the status line reports the network state and listing count", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    local connected = client.env.Muber.Transport.OnNetwork()
    if connected then
        T.ok(ui.statusText.text:find("Connected - ", 1, true),
            "connected status shown: " .. tostring(ui.statusText.text))
        T.ok(ui.statusText.text:find("0 Drivers offering", 1, true), "listing count starts at zero")
        -- The online text carries the same green the My Portals offering
        -- state uses, so both tabs colour a live service identically.
        T.ok(ui.statusText.text:find("78c778", 1, true),
            "the online text uses the offering green: " .. tostring(ui.statusText.text))
        injectListings(client, { { name = "Test A", prices = { SW = 5 } } })
        ui:Refresh()
        T.ok(ui.statusText.text:find("1 Drivers offering", 1, true), "listing count follows the list")
    else
        T.ok(ui.statusText.text:find("Disconnected", 1, true), "disconnected status shown")
    end
    -- MUB-21, beta.4 playtest: the indicator was a neon SetColorTexture
    -- square; it is now Blizzard's own presence circle from the friends
    -- frame, used untinted (the soft colors are baked into the art), same
    -- as Blizzard_SocialUIShared/SocialUIUtil.lua's presence map.
    local expectedAtlas = connected
        and client.env.Muber.Constants.PresenceDots.Online
        or client.env.Muber.Constants.PresenceDots.Offline
    T.eq(ui.statusDot.atlas, expectedAtlas, "the indicator is the Blizzard presence circle")
    T.ok(not ui.statusDot.colorTexture, "the indicator is not tinted with a raw color")

    -- beta.5 color round: force the offline state (the harness client is
    -- always joined to MuberNet) and pin the calmer text palette: dusty
    -- rose, not the neon ffff5555.
    for index, entry in ipairs(client.channelList) do
        if entry[2] == client.env.Muber.NetworkChannel then client.channelList[index] = nil end
    end
    ui:Refresh()
    T.ok(ui.statusText.text:find("cc7777", 1, true),
        "the offline text uses the dusty rose: " .. tostring(ui.statusText.text))
    T.ok(not ui.statusText.text:find("ff5555", 1, true), "the offline text is not neon")
    T.eq(ui.statusDot.atlas, client.env.Muber.Constants.PresenceDots.Offline,
        "the offline indicator is the shared red circle")
    T.clean(world)
end)

T.test("the status dot is vertically centred on the status label", function()
    -- The 19px circle anchored TOPLEFT at a hand-computed offset read low
    -- against GameFontNormal in game: the offset assumed a taller line than
    -- the font has. Anchoring the dot's RIGHT edge to the label's LEFT edge
    -- midpoint (the label's vertical centre) keeps the circle centred on
    -- the text at any font height.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    local point = ui.statusDot.points[1]
    T.eq(point[1], "RIGHT", "the dot anchors by its right edge")
    T.eq(point[2], ui.muberNetLabel, "the dot anchors to the status label itself")
    T.eq(point[3], "LEFT", "the label's LEFT edge midpoint is the label's vertical centre")
    T.eq(point[4], -6, "the dot keeps its 6px gap to the label")
    T.eq(point[5], 0, "the dot shares the label's vertical centre")
    T.eq(ui.statusDot:GetNumPoints(), 1, "the dot carries exactly one anchor")
    T.clean(world)
end)

T.test("MUB-36: a max-length Forever name renders in full", function()
    -- Forever's character creation caps each name field at 12 letters
    -- (letters="12" in the client's own CharacterCreate XML for both the
    -- first-name and surname boxes), so the longest display name is
    -- 12 + 1 space + 12 = 25 chars. The name column is sized for that
    -- cap and the row text never truncates a name.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    injectListings(client, { { name = "AAAAAAAAAAAA BBBBBBBBBBBB", prices = { SW = 5 } } })
    ui:Refresh()

    local row = ui.mageRows[1]
    T.ok(row.nameText.text:find("AAAAAAAAAAAA BBBBBBBBBBBB", 1, true),
        "the 25-char max-length name renders in full")
    T.eq(row.nameText.text, "|cff3FC7EBAAAAAAAAAAAA BBBBBBBBBBBB|r",
        "the rendered name carries no ellipsis or cut")
    T.eq(row.nameText.wordWrap, false, "the name text never wraps to a second line")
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
    T.ok(row.nameText.text:find("Test A", 1, true), "row names the mage")

    -- Select the mage and request Stormwind. MUB-23: no offer box anymore;
    -- the request carries the mage's advertised SW price (the default, 1g).
    row:RunScript("OnClick")
    T.eq(ui.selectedMage, "Test A")
    T.eq(ui.selectedPortal, "SW")
    ui.requestButton:RunScript("OnClick")
    T.settle(world)
    T.eq(#mage.env.MuberDB.incoming, 1, "mage received the request")

    -- The mage opens the window: the request waits on the My Portals tab.
    local mageUI = openWindow(mage)
    T.ok(mageUI.tabs.portals.countLabel.shown, "the tab counter hints at the pending request")
    mageUI:SelectTab("portals")
    local requestRow = mageUI.requestRows[1]
    T.ok(requestRow.shown, "request row visible")
    T.ok(requestRow.label.text:find("Test B", 1, true), "request row names the customer")
    T.ok(requestRow.label.text:find("Stormwind", 1, true), "request row names the destination")
    T.ok(requestRow.label.text:find("1g", 1, true), "request row shows the advertised price")
    requestRow.accept:RunScript("OnClick")
    T.settle(world)
    T.eq(customer.env.MuberDB.outgoing[1].status, "Accepted")
    T.clean(world)
end)

T.test("mage list scales past the old seven-row cap through the scroll area", function()
    -- Any listing count must be reachable. With
    -- the old fixed pool of MaxVisibleMages rows the 8th listing had no row
    -- at all, so this test fails before the scroll-area fix.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    -- ROW_PITCH and VIEWPORT mirror the Find tab geometry in UI/MainFrame
    -- (LIST_VIEWPORT grew 176 -> 280 with the 860x600 window, then 280 -> 262
    -- with the MUB-36 note line, then 262 -> 340 with the MUB-52 resize).
    local ROW_PITCH, VIEWPORT, HEADER = 30, 340, 28
    local function manyNames(count)
        local list = {}
        for index = 1, count do list[#list + 1] = { name = "Mage" .. index, prices = { SW = 5 } } end
        return list
    end
    local function rangeFor(count)
        local range = count * ROW_PITCH + HEADER - VIEWPORT
        return range > 0 and range or 0
    end

    -- The fails-before case: the 12th listing overflows the viewport.
    injectListings(client, manyNames(12))
    ui:Refresh()
    local eighth = ui.mageRows[12]
    T.ok(eighth, "the 12th listing gets a row (the old seven-row cap hid it)")
    T.ok(eighth.shown, "the 12th row is visible")
    local found12 = false
    for _, row in ipairs(ui.mageRows) do
        if row.nameText.text:find("Mage12", 1, true) then found12 = true end
    end
    T.ok(found12, "some row names its 12th mage (sort order is not insertion order)")
    T.ok(ui.mageScroll, "the mage list lives in a scroll frame")
    T.ok(ui.mageScroll.mouseWheelEnabled, "wheel dispatch is enabled once at creation")
    T.eq(ui.mageScrollChild.height, 12 * ROW_PITCH + HEADER, "scroll child spans every row and its header")
    T.eq(ui.mageScroll:GetVerticalScrollRange(), rangeFor(12), "range is child minus viewport")

    -- One wheel notch scrolls by half the bar height, clamped to the range.
    ui.mageScroll:RunScript("OnMouseWheel", -1)
    T.ok(ui.mageScroll:GetVerticalScroll() > 0, "one notch scrolls down")
    T.ok(ui.mageScroll:GetVerticalScroll() <= rangeFor(12), "the notch stays inside the range")
    ui.mageScroll:RunScript("OnMouseWheel", -1)
    T.eq(ui.mageScroll:GetVerticalScroll(), rangeFor(12), "a second notch reaches the bottom of a 12-row list")

    -- 50 listings: every row exists and is shown; the offset spans the range.
    injectListings(client, manyNames(50))
    ui:Refresh()
    T.ok(ui.mageRows[50] and ui.mageRows[50].shown, "row 50 exists and is shown")
    T.eq(ui.mageScrollChild.height, 50 * ROW_PITCH + HEADER, "child spans 50 rows and its header")
    T.eq(ui.mageScroll:GetVerticalScrollRange(), rangeFor(50), "range covers 50 rows")
    local guard = 0
    while ui.mageScroll:GetVerticalScroll() < ui.mageScroll:GetVerticalScrollRange() and guard < 200 do
        ui.mageScroll:RunScript("OnMouseWheel", -1)
        guard = guard + 1
    end
    T.eq(ui.mageScroll:GetVerticalScroll(), ui.mageScroll:GetVerticalScrollRange(), "wheel reaches the last row")
    ui.mageScroll:RunScript("OnMouseWheel", 1)
    T.ok(ui.mageScroll:GetVerticalScroll() < ui.mageScroll:GetVerticalScrollRange(), "wheel up scrolls back")

    -- Shrink: the offset clamps to the new range and spare rows hide.
    injectListings(client, manyNames(3))
    ui:Refresh()
    T.eq(ui.mageScroll:GetVerticalScroll(), 0, "offset clamps to zero when the list shrinks")
    T.eq(ui.mageScroll:GetVerticalScrollRange(), 0, "three rows fit without scrolling")
    T.ok(ui.mageRows[4] and not ui.mageRows[4].shown, "spare row 4 stays pooled but hidden")

    -- 1 and 120 listings (the spec's 1 and 100+ cases).
    injectListings(client, manyNames(1))
    ui:Refresh()
    T.ok(ui.mageRows[1].shown and ui.mageRows[1].nameText.text:find("Mage1", 1, true), "single listing renders")
    injectListings(client, manyNames(120))
    ui:Refresh()
    T.ok(ui.mageRows[120] and ui.mageRows[120].shown, "row 120 exists and is shown")
    T.eq(ui.mageScroll:GetVerticalScrollRange(), rangeFor(120), "range covers 120 rows")
    T.clean(world)
end)

T.test("MUB-34: the Find request row gates muberEats on the selected listing", function()
    local world = T.newWorld()
    local customer = world:addClient("B")
    T.settle(world)
    injectListings(customer, {
        { name = "Mage One", prices = { SW = 5 } },
    })
    local ui = openWindow(customer)

    -- Nothing selected: both request checkboxes stay hidden.
    T.eq(ui.foodCheck.shown, false, "food request hidden with no selection")
    T.eq(ui.waterCheck.shown, false, "water request hidden with no selection")

    -- A selected listing that offers nothing: still hidden.
    ui.mageRows[1]:RunScript("OnClick")
    T.eq(ui.selectedMage, "Mage One", "the mage is selected")
    T.eq(ui.foodCheck.shown, false, "food hidden when the listing offers none")
    T.eq(ui.waterCheck.shown, false, "water hidden when the listing offers none")

    -- The same listing offers both: shown, unchecked, prices on the labels.
    injectListings(customer, {
        { name = "Mage One", prices = { SW = 5 }, food = "0", water = "2" },
    })
    ui:Refresh()
    T.eq(ui.foodCheck.shown, true, "food shown when offered")
    T.eq(ui.waterCheck.shown, true, "water shown when offered")
    T.eq(ui.foodCheck:GetChecked(), false, "food starts unchecked")
    T.ok(ui.findFoodLabel.text:find("FREE", 1, true), "the free food price reads as FREE on the label (MUB-89)")
    T.ok(ui.findFoodLabel.text:find("78c778", 1, true), "the free food price renders in the soft green (MUB-89)")
    T.ok(ui.findWaterLabel.text:find("2g", 1, true), "the water price reads on the label")

    -- Ticking food records the rider-side request state and survives the
    -- refresh while the offer stands.
    ui.foodCheck:RunScript("OnClick")
    T.eq(ui.findFood, true, "the food tick is recorded")
    T.eq(ui.foodCheck:GetChecked(), true, "the check stays ticked")
    ui:Refresh()
    T.eq(ui.findFood, true, "the tick survives a refresh while offered")

    -- The listing withdraws food: the check hides and the tick clears, so a
    -- stale tick can never ride a later request. Water is unaffected.
    injectListings(customer, {
        { name = "Mage One", prices = { SW = 5 }, water = "2" },
    })
    ui:Refresh()
    T.eq(ui.foodCheck.shown, false, "food hides when the offer withdraws")
    T.eq(ui.findFood, nil, "the stale food tick clears")
    T.eq(ui.waterCheck.shown, true, "the water request is unaffected")
    T.clean(world)
end)

T.test("MUB-34: a ticked Muber Eats rides the request and counts on both sides", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    local customer = world:addClient("B")
    T.settle(world)
    T.ok(mage.env.Muber.Services.SetOnline(true))
    -- Offer food free and a priced water before the beacon goes out. The
    -- setters broadcast (the same pattern as SetPrice/SetFree): checking
    -- normalizes the empty price to free, then the price edit replaces it.
    -- Settle delivers the beacons to the rider.
    mage.env.Muber.Services.SetMuberEats("food", true)
    mage.env.Muber.Services.SetMuberEats("water", true)
    mage.env.Muber.Services.SetMuberEatsPrice("water", "2")
    T.settle(world)

    local ui = openWindow(customer)
    ui.mageRows[1]:RunScript("OnClick")
    T.ok(ui.foodCheck.shown, "the food request appears")
    T.ok(ui.waterCheck.shown, "the water request appears")
    ui.foodCheck:RunScript("OnClick")
    ui.waterCheck:RunScript("OnClick")
    ui.requestButton:RunScript("OnClick")
    T.settle(world)

    T.eq(customer.env.MuberDB.outgoing[1].muberEats, "FW", "the request carries both muberEats")
    T.eq(customer.env.MuberDB.stats.rider.muberEatsRequested, 1, "the rider counter bumps on send")
    T.eq(mage.env.MuberDB.stats.provider.muberEats, 0, "the driver counter waits for acceptance")

    -- The driver sees the muberEats on the request row and accepting
    -- counts them alongside the portal.
    local mageUI = openWindow(mage)
    mageUI:SelectTab("portals")
    T.ok(mageUI.requestRows[1].shown, "the request lands on My Portals")
    T.ok(mageUI.requestRows[1].label.text:find("food", 1, true), "the row names the food request")
    T.ok(mageUI.requestRows[1].label.text:find("water", 1, true), "the row names the water request")
    mageUI.requestRows[1].accept:RunScript("OnClick")
    T.settle(world)
    T.eq(mage.env.MuberDB.stats.provider.muberEats, 1, "accepting counts the Muber Eats")
    T.eq(mage.env.MuberDB.stats.provider.portals, 1, "the portal counter still counts it")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- Service level: finder sort and price reset (MUB-8/9 test plans)
-- ---------------------------------------------------------------------------

T.test("ListingsForFinder puts the customer's zone first", function()
    local world = T.newWorld()
    local client = world:addClient("Solo") -- zone defaults to Stormwind City
    T.settle(world)
    local Services = client.env.Muber.Services

    injectListings(client, {
        { name = "Far Mage", zone = "Thunder Bluff", prices = { SW = 1 } },
        { name = "Near Mage", zone = "Stormwind City", prices = { SW = 9 } },
        { name = "Other Mage", zone = "Orgrimmar", prices = { SW = 2 } },
    })
    local result = Services.ListingsForFinder()
    T.eq(#result, 3, "all fresh listings are returned")
    T.eq(result[1].name, "Near Mage", "the same-zone mage sorts first despite the higher price")
    T.ok(result[2].zone ~= "Stormwind City" and result[3].zone ~= "Stormwind City",
        "remote mages follow")
    T.clean(world)
end)

T.test("ListingsForFinder sorts by price, then name, and honors the filter", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local Services = client.env.Muber.Services

    injectListings(client, {
        { name = "Zed", zone = "Thunder Bluff", prices = { SW = 5, IF = 2 } },
        { name = "Ab", zone = "Orgrimmar", prices = { SW = 5 } },
        { name = "Mid", zone = "Undercity", prices = { SW = 3 } },
    })

    -- No filter: cheapest offered price wins (Zed's IF = 2 beats the SW 5s).
    local result = Services.ListingsForFinder()
    T.eq(result[1].name, "Zed", "the lowest offered price sorts first")
    T.eq(result[2].name, "Mid", "then the next cheapest")
    T.eq(result[3].name, "Ab", "and the dearest last")

    -- Filter SW: only the filtered city's price counts.
    result = Services.ListingsForFinder("SW")
    T.eq(#result, 3, "all three offer SW")
    T.eq(result[1].name, "Mid", "the filtered price sorts (3g)")
    T.eq(result[2].name, "Ab", "equal filtered prices fall back to the name key (Ab < Zed)")
    T.eq(result[3].name, "Zed", "Zed's SW price is 5, not its 2g IF price")

    -- A filter nobody offers returns an empty list.
    T.eq(#Services.ListingsForFinder("DN"), 0, "an unoffered filter empties the list")
    T.clean(world)
end)

T.test("ListingsForFinder keeps expired listings out and free listings cheap", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local Services = client.env.Muber.Services
    local NS = client.env.Muber

    injectListings(client, {
        { name = "Stale", prices = { SW = 1 } },
        { name = "Fresh", prices = { SW = 5 } },
        { name = "Giver", prices = { SW = 0 } }, -- FREE is the cheapest price
    })
    NS.State.listings[NS.Util.NameKey("Stale")].seen = NS.Util.Now() - (NS.Constants.ListingTTL + 1)

    local result = Services.ListingsForFinder()
    T.eq(#result, 2, "the expired listing is pruned")
    T.eq(result[1].name, "Giver", "a free listing sorts ahead of paid ones")
    T.eq(result[2].name, "Fresh", "the fresh paid listing follows")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- Driver note (MUB-36): one global note per driver, edited on My Portals and
-- shown in the Find tab's driver area for the selected listing.
-- ---------------------------------------------------------------------------

T.test("MUB-36: the driver note editor commits on focus loss", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    T.ok(ui.noteEdit, "the note editor exists on My Portals")
    T.eq(ui.noteEdit:GetText(), "", "the editor starts with the saved note (empty)")
    T.eq(ui.noteEdit.maxLetters, client.env.Muber.Constants.NoteMaxChars,
        "the editor caps at the note limit")

    -- Commit on focus loss; lastText stays in sync so the next refresh does
    -- not treat the committed text as a stale edit.
    ui.noteEdit:SetText("Back alley teleports")
    ui.noteEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberDB.note, "Back alley teleports", "the note commits on focus loss")
    T.eq(ui.noteEdit.lastText, "Back alley teleports", "lastText stays in sync")

    -- An unchanged focus loss does not re-commit (the save print appears
    -- exactly once for the change above).
    local function saves()
        local count = 0
        for _, text in ipairs(world:visibleTexts()) do
            if text:find("Driver note saved.", 1, true) then count = count + 1 end
        end
        return count
    end
    local before = saves()
    ui.noteEdit:RunScript("OnEditFocusLost")
    T.eq(saves(), before, "an unchanged focus loss does not re-commit")

    -- An empty box clears the note.
    ui.noteEdit:SetText("")
    ui.noteEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberDB.note, "", "an empty box clears the note")

    -- A note set outside the editor resyncs the untouched box on refresh.
    client.env.Muber.Services.SetNote("Whisper first")
    ui:Refresh()
    T.eq(ui.noteEdit:GetText(), "Whisper first", "the box resyncs to a new note")
    T.clean(world)
end)

T.test("MUB-36: the Find tab shows each driver's note in the Note column", function()
    local world = T.newWorld()
    local customer = world:addClient("B")
    T.settle(world)
    injectListings(customer, {
        { name = "Mage One", prices = { SW = 5 } },
        { name = "Mage Two", prices = { SW = 3 }, note = "Back alley teleports" },
    })
    local ui = openWindow(customer)

    -- The note line above the request box is gone; the column replaced it.
    T.eq(ui.noteText, nil, "the note line above the request box is gone")

    -- Rows sort by lowest price, so the 3g noted driver is row 1 and the 5g
    -- un-noted driver is row 2.
    T.ok(ui.mageRows[1].noteText.shown, "the noted driver's row shows the note")
    T.ok(ui.mageRows[1].noteText.text:find("Back alley teleports", 1, true),
        "the note text reads in the column: " .. tostring(ui.mageRows[1].noteText.text))
    T.eq(ui.mageRows[2].noteText.shown, false, "an un-noted driver's cell hides")

    -- The listing withdraws the note: the cell hides without any selection.
    injectListings(customer, {
        { name = "Mage One", prices = { SW = 5 } },
        { name = "Mage Two", prices = { SW = 3 } },
    })
    ui:Refresh()
    T.eq(ui.mageRows[1].noteText.shown, false, "the cell hides when the note withdraws")
    T.clean(world)
end)

T.test("MUB-36: a max-length note renders in full, never truncated", function()
    -- The note column widens to the 48-char wire cap (NoteMaxChars), the
    -- cap every writer enforces, so a real note never truncates; the
    -- truncation remains only as a guard against over-cap data.
    local world = T.newWorld()
    local customer = world:addClient("B")
    T.settle(world)
    injectListings(customer, {
        { name = "Mage One", prices = { SW = 5 }, note = ("x"):rep(48) },
    })
    local ui = openWindow(customer)
    local text = ui.mageRows[1].noteText.text
    T.eq(text, ("x"):rep(48), "the wire-max note renders in full: " .. tostring(text))
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- Favorites (MUB-45): local-only favorite drivers with a private note each,
-- toggled from the Find tab rows and managed on the Favorites tab.
-- ---------------------------------------------------------------------------

T.test("MUB-45: the Find row toggle adds and removes favorites", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    injectListings(client, {
        { name = "Mage One", prices = { SW = 5 } },
        { name = "Mage Two", prices = { SW = 3 } },
    })
    local ui = openWindow(client)
    local Services = client.env.Muber.Services
    local Util = client.env.Muber.Util
    local key = Util.NameKey("Mage One")

    -- Rows sort by lowest price: Mage Two (3g) is row 1, Mage One (5g) row 2.
    local row = ui.mageRows[2]
    T.eq(row.mageName, "Mage One", "the second row is the dearer driver")
    T.eq(row.favIcon.texture, client.env.Muber.Constants.FavoriteIcon,
        "the toggle carries the chocolate box icon")
    T.eq(row.favIcon.vertexColor[1], 0.4, "an unfavorite driver shows the dim tint")

    -- Clicking the toggle favorites the driver without selecting it.
    row.favButton:RunScript("OnClick")
    local record = client.env.MuberDB.favorites[key]
    T.ok(record, "the favorite record exists under the NameKey")
    T.eq(record.name, "Mage One", "the record carries the display name")
    T.eq(record.note, "", "the record starts with an empty note")
    T.eq(ui.selectedMage, nil, "toggling a favorite does not select the driver")
    T.eq(row.favIcon.vertexColor[1], 1, "a favorite driver shows the natural tint")
    T.ok(Services.IsFavorite("Mage One"), "IsFavorite reads the save")

    -- A second click removes it again.
    row.favButton:RunScript("OnClick")
    T.eq(client.env.MuberDB.favorites[key], nil, "the second click removes the favorite")
    T.ok(not Services.IsFavorite("Mage One"), "IsFavorite clears with the save")

    T.clean(world)
end)

T.test("MUB-54: the Find tab bottom carries the manual sentence", function()
    -- The beta.5 playtest moved "Portal casting, grouping, and payment
    -- remain manual." out of the Network footer to the bottom of the Find
    -- tab, where a rider reads it right after the request flow.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    T.ok(ui.manualNote, "the Find tab carries the manual note handle")
    T.ok(ui.manualNote.text:find("Portal casting, grouping, and payment remain manual.", 1, true),
        "the note carries the moved sentence")
    T.eq(ui.manualNote.points[1][4], 12, "the note sits on the content's left margin")
    T.eq(ui.manualNote.points[1][5], -633, "the note sits below the request box, inside the content")
    T.clean(world)
end)

T.test("MUB-81: the request box carries a golden Select Portal label on row two", function()
    -- The beta.5 playtest asked for a golden "Select Portal and optional
    -- Services:" label as the second row of the request box, below the
    -- "Request a portal from <name>" line. The box cannot grow down (the
    -- manual note sits at the content floor) and the rate row already sits
    -- just above the box bottom, so the new row's height is absorbed by the
    -- slack between the outgoing line and the rate row: everything from the
    -- destination row down to the outgoing line shifts down 14px, and the
    -- rate row keeps its place.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)

    -- Row one is the driver line; row two is the golden section label.
    T.eq(ui.selectedInfo.points[1][5], -462, "the driver line stays on row one")
    T.ok(ui.selectPortalLabel, "the request box carries the golden section label")
    T.ok(ui.selectPortalLabel.text:find("Select Portal and optional Services:", 1, true),
        "the label reads Select Portal and optional Services:")
    T.eq(ui.selectPortalLabel.points[1][4], 24, "the label sits on the box's left inset")
    T.eq(ui.selectPortalLabel.points[1][5], -478, "the label is the second row, below the driver line")
    T.eq(ui.selectPortalLabel.textColor[1], 1, "the label text is gold red")
    T.eq(ui.selectPortalLabel.textColor[2], 0.82, "the label text is gold green")
    T.eq(ui.selectPortalLabel.textColor[3], 0, "the label text is gold blue")

    -- The destination row and the services shifted down to make room.
    T.eq(ui.destButtons[1].button.points[1][5], -498, "the destination row shifted down")
    T.eq(ui.requestButton.points[1][5], -501, "the request button shifted down with its row")
    T.eq(ui.foodCheck.points[1][5], -550, "the food check shifted down")
    T.eq(ui.outgoingInfo.points[1][5], -582, "the outgoing line shifted down")

    -- The rate row keeps its place and still clears the box bottom (-629).
    T.eq(ui.rateStars[1].points[1][5], -605, "the rate row did not move")
    T.eq(ui.rateLabel.points[1][5], -608, "the rate label did not move")
    T.ok(ui.rateStars[1].points[1][5] - 20 > -629, "the stars still clear the box bottom")
    T.clean(world)
end)

T.test("MUB-86: the golden Select Portal label shows only with a mage selected", function()
    -- MUB-81 added the golden "Select Portal and optional Services:" label as
    -- a fixed second row. The beta.6 playtest asked for it to appear only
    -- when there is a driver to pick a portal from: with no selection the
    -- label hides, selecting a listing shows it, and a selection that stops
    -- resolving (the listing withdraws) hides it again.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    injectListings(client, {
        { name = "Mage One", prices = { SW = 5 } },
    })
    local ui = openWindow(client)

    -- No selection: the label is hidden and the driver line still prompts.
    T.eq(ui.selectedMage, nil, "no mage is selected yet")
    T.ok(not ui.selectPortalLabel.shown, "the golden label hides with no selection")

    -- Selecting the listing (OnClick sets selectedMage and refreshes) shows it.
    ui.mageRows[1]:RunScript("OnClick")
    T.eq(ui.selectedMage, "Mage One", "the mage is selected")
    T.ok(ui.selectPortalLabel.shown, "the golden label shows with a selection")

    -- The listing withdraws: the selection stops resolving and the next
    -- refresh hides the label again.
    injectListings(client, {})
    ui:Refresh()
    T.ok(not ui.selectPortalLabel.shown, "the golden label hides when the listing withdraws")

    T.clean(world)
end)
