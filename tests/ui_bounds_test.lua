-- No-overlap / no-cutoff geometry invariants (spec section 14.4).
-- Rect resolution lives in tests/harness_rect.lua: it follows each
-- frame's first anchor through the recorded point chain, so these
-- tests assert resolved geometry, not anchor literals. Scroll
-- children are excluded on purpose: they intentionally overflow
-- the viewport. Decorative children (row hover fills, selection
-- borders, divider strips) are excluded too: they overlap their
-- host by design. What is asserted is the static controls a new
-- UI addition would collide with: filter rows, request panels,
-- offer rows, tab strip, and settings rows.
-- Auto-sized labels resolve to zero width (the harness does not
-- measure text), so chains through them shift downstream rects
-- uniformly; disjointness and within-container checks survive
-- that shift. Text fit is proven arithmetically elsewhere
-- (ui_find_test.lua ), never from a resolved label width.

local T, H = ...


local function assertDisjoint(frames, what)
    local rects = {}
    for i, frame in ipairs(frames) do
        rects[i] = T.rect(frame)
        T.ok(rects[i].right > rects[i].left and rects[i].bottom > rects[i].top,
            what .. ": control " .. i .. " has a resolvable, sized rect")
    end
    for i = 1, #rects do
        for j = i + 1, #rects do
            T.ok(not T.overlaps(rects[i], rects[j]),
                what .. ": controls " .. i .. " and " .. j .. " do not overlap")
        end
    end
end

local function assertWithin(frames, container, what)
    local outer = T.rect(container)
    for i, frame in ipairs(frames) do
        T.ok(T.within(T.rect(frame), outer),
            what .. ": control " .. i .. " stays inside its container")
    end
end

T.test("bounds: the tab strip and content frames stay inside the window", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    local buttons, contents = {}, {}
    for _, id in ipairs(ui.tabOrder) do
        buttons[#buttons + 1] = ui.tabs[id].button
        contents[#contents + 1] = ui.tabs[id].content
    end
    assertDisjoint(buttons, "tab strip")
    assertWithin(buttons, ui.frame, "tab strip")
    assertWithin(contents, ui.frame, "content frames")
    T.clean(world)
end)

T.test("bounds: the Find filter row controls are disjoint and inside the Find content", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    local row = {}
    for _, entry in ipairs(ui.filterButtons) do row[#row + 1] = entry.button end
    row[#row + 1] = ui.scanButton
    row[#row + 1] = ui.findSearchEdit
    row[#row + 1] = ui.priceDropdown.button
    row[#row + 1] = ui.findHereOnlyCheck
    row[#row + 1] = ui.ratingDropdown.button
    assertDisjoint(row, "Find filter row")
    assertWithin(row, ui.tabs.requestRide.content, "Find filter row")
    local row2 = { ui.sortDropdown.button, ui.findFavFirstCheck }
    assertDisjoint(row2, "Find sort row")
    assertWithin(row2, ui.tabs.requestRide.content, "Find sort row")
    T.clean(world)
end)

T.test("bounds: the Find request box and its controls stay inside the Find content", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    local controls = { ui.requestBox.borders[1], ui.requestBox.borders[2],
        ui.requestBox.borders[3], ui.requestBox.borders[4] }
    for _, entry in ipairs(ui.requestPortalRows) do
        controls[#controls + 1] = entry.check
    end
    controls[#controls + 1] = ui.foodCheck
    controls[#controls + 1] = ui.waterCheck
    controls[#controls + 1] = ui.requestButton
    assertWithin(controls, ui.tabs.requestRide.content, "Find request box")
    T.ok(T.rect(ui.requestPortalRows[1].check).top > T.rect(ui.requestBox.borders[1]).bottom,
        "the first portal check sits below the request box top strip")
    T.clean(world)
end)

T.test("bounds: Offer Rides offer rows and Muber Eats checks stay inside the content", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    local holders = {}
    for _, entry in ipairs(ui.portalRows) do holders[#holders + 1] = entry.holder end
    assertWithin(holders, ui.tabs.offerRides.content, "Offer Rides offer rows")
    assertWithin({ ui.offerFoodCheck, ui.offerWaterCheck }, ui.tabs.offerRides.content, "Muber Eats checks")
    T.ok(not T.overlaps(T.rect(ui.offerFoodCheck), T.rect(ui.offerWaterCheck)),
        "food and water checks do not overlap")
    -- Row holders span the full list width (they are row bands, and the
    -- Muber Eats column shares their band), so the invariant that keeps
    -- the columns honest is each control inside its own holder.
    for i, entry in ipairs(ui.portalRows) do
        T.ok(T.within(T.rect(entry.check), T.rect(entry.holder)),
            "portal offer check " .. i .. " sits inside its row holder")
        T.ok(T.within(T.rect(entry.priceEdit), T.rect(entry.holder)),
            "portal price box " .. i .. " sits inside its row holder")
    end
    T.clean(world)
end)

T.test("bounds: Modern Find filter bands are disjoint and inside the Find content", function()
    local world = T.newWorld()
    local client = world:addClient("M", {
        spells = H.ALLIANCE_MAGE_SPELLS,
        db = { settings = { appearance = "Modern" } },
    })
    T.settle(world)
    local ui = H.openWindow(client)
    local row1, row2 = {}, {}
    for _, entry in ipairs(ui.filterButtons) do row1[#row1 + 1] = entry.button end
    row1[#row1 + 1] = ui.scanButton
    row1[#row1 + 1] = ui.findSearchEdit
    row2[#row2 + 1] = ui.priceDropdown.button
    row2[#row2 + 1] = ui.findHereOnlyCheck
    row2[#row2 + 1] = ui.ratingDropdown.button
    local row3 = { ui.sortDropdown.button, ui.findFavFirstCheck }
    assertDisjoint(row1, "Modern Find row 1")
    assertDisjoint(row2, "Modern Find row 2")
    assertDisjoint(row3, "Modern Find row 3")
    assertWithin(row3, ui.tabs.requestRide.content, "Modern Find row 3")
    assertWithin(row1, ui.tabs.requestRide.content, "Modern Find row 1")
    assertWithin(row2, ui.tabs.requestRide.content, "Modern Find row 2")
    T.ok(not T.overlaps(T.rect(ui.driverScroll), T.rect(ui.requestBox.fill)),
        "Modern driver list does not overlap the request card")
    T.ok(T.within(T.rect(ui.statusPill), T.rect(ui.frame)),
        "status pill stays inside the window")
    T.clean(world)
end)

T.test("bounds: Settings switch rows are disjoint and inside the Settings content", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    local rows = { ui.requestSoundCheck, ui.autoJoinCheck, ui.showMinimapCheck, ui.autoInviteCheck }
    assertDisjoint(rows, "Settings switch rows")
    assertWithin(rows, ui.tabs.settings.content, "Settings switch rows")
    assertWithin({ ui.settingsScroll }, ui.tabs.settings.content, "Settings scroll box")
    -- The response subrows take one pitch each: the accept picker
    -- under the toggle, the decline picker under the accept picker.
    local response = { ui.responseSoundCheck, ui.acceptSoundMenuButton,
        ui.acceptSoundPlayButton, ui.declineSoundMenuButton, ui.declineSoundPlayButton }
    assertDisjoint(response, "Settings response rows")
    assertWithin(response, ui.tabs.settings.content, "Settings response rows")
    T.clean(world)
end)

T.test("bounds: the Settings Connect toggle and Modern single card stay inside the Settings content", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", {
        spells = H.ALLIANCE_MAGE_SPELLS,
        db = { settings = { appearance = "Modern" } },
    })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("settings")
    T.ok(ui.connectButton, "Settings carries the Connect/Disconnect toggle")
    assertWithin({ ui.connectButton }, ui.tabs.settings.content, "Settings Connect toggle")
    T.ok(not T.overlaps(T.rect(ui.connectButton), T.rect(ui.networkLines[1])),
        "the Connect toggle does not overlap the first status line")
    T.ok(ui.settingsCard, "Modern Settings carries a single card")
    -- The card is a scroll child: it must fit the scroll child, not
    -- the viewport (the tab scrolls past the card bottom on Modern).
    assertWithin({ ui.settingsCard.fill }, ui.settingsScrollChild, "Modern Settings card")
    T.ok(ui.settingsScrollChild.height > ui.settingsScroll.height,
        "the Settings scroll child extends past the viewport on Modern")
    T.ok(T.within(T.rect(ui.statusPill), T.rect(ui.frame)), "Modern status pill stays inside the window")
    T.clean(world)
end)

T.test("bounds: the Find cancel and request again buttons are disjoint and inside the Find content", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    T.ok(ui.cancelRequestButton, "the Find request box carries a Cancel button")
    assertDisjoint({ ui.cancelRequestButton, ui.requestAgainButton }, "Find cancel / request again")
    assertWithin({ ui.cancelRequestButton, ui.requestAgainButton }, ui.tabs.requestRide.content, "Find cancel / request again")
    T.clean(world)
end)

T.test("bounds: a Offer Rides request row cancel stays inside its row", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    client.env.MuberXDB.incoming = {
        { rider = "Rider One", portalCode = "SW", price = 1, status = "Accepted", created = 0 },
    }
    ui:SelectTab("offerRides")
    T.ok(ui.requestRows[1].cancel, "an accepted row carries a Cancel button")
    T.ok(ui.requestRows[1].complete, "an accepted row carries a Complete button")
    T.ok(ui.requestRows[1].rateStars[1] and ui.requestRows[1].rateStars[5], "an accepted row carries rating stars")
    assertDisjoint({ ui.requestRows[1].cancel, ui.requestRows[1].complete,
        ui.requestRows[1].rateStars[1], ui.requestRows[1].rateStars[5] }, "request row cancel / complete / stars")
    assertWithin({ ui.requestRows[1].cancel, ui.requestRows[1].complete,
        ui.requestRows[1].rateStars[1], ui.requestRows[1].rateStars[5] }, ui.requestRows[1], "request row cancel / complete / stars")
    T.clean(world)
end)

T.test("bounds: a completed request row rate and remove stay inside the row", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    client.env.MuberXDB.incoming = {
        { rider = "Rider One", portalCode = "SW", price = 1, status = "Completed", created = 0 },
    }
    ui:SelectTab("offerRides")
    T.ok(ui.requestRows[1].rateStars[1] and ui.requestRows[1].rateStars[5] and ui.requestRows[1].remove,
        "a completed row carries rating stars and Remove")
    assertDisjoint({ ui.requestRows[1].remove,
        ui.requestRows[1].rateStars[1], ui.requestRows[1].rateStars[5] }, "completed request row remove / stars")
    assertWithin({ ui.requestRows[1].remove,
        ui.requestRows[1].rateStars[1], ui.requestRows[1].rateStars[5] }, ui.requestRows[1], "completed request row remove / stars")
    T.clean(world)
end)

T.test("bounds: inline rate stars and Remove stay inside a completed row", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    client.env.MuberXDB.incoming = {
        { rider = "Rider One", portalCode = "SW", price = 1, status = "Completed", created = 0 },
    }
    ui:SelectTab("offerRides")
    local stars = ui.requestRows[1].rateStars
    T.ok(stars[1] and stars[5] and ui.requestRows[1].remove, "the completed row shows five stars and Remove")
    assertDisjoint({ stars[1], stars[2], stars[3], stars[4], stars[5], ui.requestRows[1].remove },
        "completed request row stars / remove")
    assertWithin({ stars[1], stars[2], stars[3], stars[4], stars[5], ui.requestRows[1].remove },
        ui.requestRows[1], "completed request row stars / remove")
    T.clean(world)
end)

T.test("bounds: a request row name button stays inside its row and clear of the answer buttons", function()
    -- The name button is the only whisper hit area on a request row:
    -- it must not reach the destination or price text or the answer
    -- buttons, on pending and accepted rows alike.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    client.env.MuberXDB.incoming = {
        { rider = "Rider One", portalCode = "SW", price = 1, status = "Accepted", created = 0 },
        { rider = "Rider Two", portalCode = "IF", price = 2, status = "New", created = 0 },
    }
    ui:SelectTab("offerRides")
    T.ok(ui.requestRows[1].nameButton and ui.requestRows[2].nameButton,
        "both request rows carry a mage-name button")
    assertDisjoint({ ui.requestRows[1].nameButton, ui.requestRows[1].cancel, ui.requestRows[1].complete },
        "accepted request row name button / answer buttons")
    assertWithin({ ui.requestRows[1].nameButton }, ui.requestRows[1], "accepted request row name button")
    assertDisjoint({ ui.requestRows[2].nameButton, ui.requestRows[2].accept, ui.requestRows[2].decline },
        "pending request row name button / answer buttons")
    assertWithin({ ui.requestRows[2].nameButton }, ui.requestRows[2], "pending request row name button")
    T.clean(world)
end)

T.test("bounds: a pending request row star pair stays inside its row and clear of the answer buttons", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    client.env.MuberXDB.incoming = {
        { rider = "Rider One", portalCode = "SW", price = 1, status = "New", rating = "4.5", ratingCount = 2, created = 0 },
        { rider = "Rider Two", portalCode = "IF", price = 2, status = "New", created = 0 },
    }
    ui:SelectTab("offerRides")
    T.ok(ui.requestRows[1].ratingIcon and ui.requestRows[1].ratingText,
        "pending rows carry the star pair")
    -- The rating text is an auto-sized FontString (zero harness
    -- height by design), so its geometry is pinned by anchor and
    -- measured width; the star and the answer buttons get rects.
    assertDisjoint({ ui.requestRows[1].ratingIcon,
        ui.requestRows[1].accept, ui.requestRows[1].decline }, "pending request row star / answer buttons")
    assertWithin({ ui.requestRows[1].ratingIcon,
        ui.requestRows[1].accept, ui.requestRows[1].decline }, ui.requestRows[1], "pending request row star / answer buttons")
    T.eq(ui.requestRows[1].ratingText.points[1][2], ui.requestRows[1].ratingIcon, "the rating text chains right of the star")
    T.ok(ui.requestRows[1].ratingText.width > 0, "the rating text is sized to its measured text")
    T.eq(ui.requestRows[1].accept.points[1][2], ui.requestRows[1].ratingText, "Accept chains past the rating text")
    assertDisjoint({ ui.requestRows[2].ratingIcon,
        ui.requestRows[2].accept, ui.requestRows[2].decline }, "unrated pending request row star / answer buttons")
    assertWithin({ ui.requestRows[2].ratingIcon,
        ui.requestRows[2].accept, ui.requestRows[2].decline }, ui.requestRows[2], "unrated pending request row star / answer buttons")
    T.clean(world)
end)

T.test("bounds: a worst-case accepted row star pair stays inside its row and clear of the answer buttons", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    -- Longest name and the full Accepted button set; eats text is
    -- covered arithmetically, since the harness counts colour
    -- codes as glyphs and inflates the measured label.
    client.env.MuberXDB.incoming = {
        { rider = "Threlvastrin Dunquorathen", portalCode = "TB", price = 9.99,
          status = "Accepted", rating = "4.5", ratingCount = 2, created = 0 },
    }
    ui:SelectTab("offerRides")
    T.ok(ui.requestRows[1].ratingIcon and ui.requestRows[1].cancel and ui.requestRows[1].complete
        and ui.requestRows[1].rateStars[1] and ui.requestRows[1].rateStars[5],
        "the worst-case row carries the star pair and the answer buttons")
    assertDisjoint({ ui.requestRows[1].ratingIcon, ui.requestRows[1].cancel,
        ui.requestRows[1].complete, ui.requestRows[1].rateStars[1], ui.requestRows[1].rateStars[5] },
        "worst-case accepted row star / answer buttons")
    assertWithin({ ui.requestRows[1].ratingIcon, ui.requestRows[1].cancel,
        ui.requestRows[1].complete, ui.requestRows[1].rateStars[1], ui.requestRows[1].rateStars[5] },
        ui.requestRows[1], "worst-case accepted row star / answer buttons")
    T.clean(world)
end)

T.test("bounds: a Find driver name button stays inside its row and clear of the portal cells and favorite toggle", function()
    -- The name button is the only right-click hit area on a Find row:
    -- it covers the name column only, so it must not reach the portal
    -- cells or the favorite toggle, and must stay inside the row.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    H.injectListings(client, { { name = "Threlvastrin Dunquorathen", zone = "Thunder Bluff", prices = { ORG = 2 } } })
    ui:Refresh()
    local row = ui.driverRows[1]
    T.ok(row.nameButton, "the Find driver row carries a name button")
    assertWithin({ row.nameButton }, row, "Find driver row name button")
    assertDisjoint({ row.nameButton, row.cells[1].hover, row.favButton },
        "Find driver row name button / portal cells / favorite toggle")
    T.clean(world)
end)

T.test("bounds: the Diagnostics buttons are disjoint and inside the Settings content", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("settings")
    T.ok(ui.debugButton, "the Diagnostics section carries a Debug button")
    T.ok(ui.peersButton, "the Diagnostics section carries a Peers button")
    local row = { ui.networkHelpButton, ui.networkTestButton, ui.peersButton, ui.debugButton }
    assertDisjoint(row, "Diagnostics buttons")
    assertWithin(row, ui.tabs.settings.content, "Diagnostics buttons")
    T.clean(world)
end)
