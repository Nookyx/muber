-- Find a Portal tab tests: the request row with the Muber Eats gate,
-- the ListingsForFinder ordering rules, the driver note, the favorites row
-- toggle, the tab-bottom note, and the request box label. Filters live in
-- ui_find_filters_test.lua, row rendering in ui_find_rows_test.lua, and row
-- selection in ui_find_selection_test.lua.

local T, H = ...


T.test("the Find request row gates muberxXEats on the selected listing", function()
    local world = T.newWorld()
    local rider = world:addClient("B")
    T.settle(world)
    H.injectListings(rider, {
        { name = "Mage One", prices = { SW = 5 } },
    })
    local ui = H.openWindow(rider)

    -- Nothing selected: both request checkboxes stay hidden.
    T.eq(ui.foodCheck.shown, false, "food request hidden with no selection")
    T.eq(ui.waterCheck.shown, false, "water request hidden with no selection")

    -- A selected listing that offers nothing: still hidden.
    ui.driverRows[1]:RunScript("OnClick")
    T.eq(ui.selectedDriver, "Mage One", "the driver is selected")
    T.eq(ui.foodCheck.shown, false, "food hidden when the listing offers none")
    T.eq(ui.waterCheck.shown, false, "water hidden when the listing offers none")

    -- The same listing offers both: shown, unchecked, prices on the labels.
    H.injectListings(rider, {
        { name = "Mage One", prices = { SW = 5 }, food = "0", water = "2" },
    })
    ui:Refresh()
    T.eq(ui.foodCheck.shown, true, "food shown when offered")
    T.eq(ui.waterCheck.shown, true, "water shown when offered")
    T.eq(ui.foodCheck:GetChecked(), false, "food starts unchecked")
    T.ok(ui.findFoodLabel.text:find("FREE", 1, true), "the free food price reads as FREE on the label")
    T.ok(ui.findFoodLabel.text:find("78c778", 1, true), "the free food price renders in the soft green")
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
    H.injectListings(rider, {
        { name = "Mage One", prices = { SW = 5 }, water = "2" },
    })
    ui:Refresh()
    T.eq(ui.foodCheck.shown, false, "food hides when the offer withdraws")
    T.eq(ui.findFood, nil, "the stale food tick clears")
    T.eq(ui.waterCheck.shown, true, "the water request is unaffected")
    T.clean(world)
end)

T.test("a ticked Muber Eats rides the request and counts on both sides", function()
    local world = T.newWorld()
    local driver = world:addClient("A", { spells = H.ALLIANCE_MAGE_SPELLS })
    local rider = world:addClient("B")
    T.settle(world)
    T.ok(driver.env.MuberX.Services.SetOnline(true))
    -- Offer food free and a priced water before the beacon goes out. The
    -- setters broadcast (the same pattern as SetPrice/SetFree): checking
    -- normalizes the empty price to free, then the price edit replaces it.
    -- Settle delivers the beacons to the rider.
    driver.env.MuberX.Services.SetMuberXEats("food", true)
    driver.env.MuberX.Services.SetMuberXEats("water", true)
    driver.env.MuberX.Services.SetMuberXEatsPrice("water", "2")
    T.settle(world)

    local ui = H.openWindow(rider)
    ui.driverRows[1]:RunScript("OnClick")
    T.ok(ui.foodCheck.shown, "the food request appears")
    T.ok(ui.waterCheck.shown, "the water request appears")
    ui.foodCheck:RunScript("OnClick")
    ui.waterCheck:RunScript("OnClick")
    ui.requestPortalRows[1].check:RunScript("OnClick")
    ui.requestButton:RunScript("OnClick")
    T.settle(world)

    T.eq(rider.env.MuberXDB.outgoing[1].muberxXEats, "FW", "the request carries both muberxXEats")
    T.eq(rider.env.MuberXDB.stats.rider.muberxXEatsRequested, 1, "the rider counter bumps on send")
    T.eq(driver.env.MuberXDB.stats.driver.muberxXEats, 0, "the driver counter waits for acceptance")

    -- The driver sees the muberxXEats on the request row and accepting
    -- counts them alongside the portal.
    local driverUI = H.openWindow(driver)
    driverUI:SelectTab("offerRides")
    T.ok(driverUI.requestRows[1].shown, "the request lands on Offer Rides")
    T.ok(driverUI.requestRows[1].label.text:find("food", 1, true), "the row names the food request")
    T.ok(driverUI.requestRows[1].label.text:find("water", 1, true), "the row names the water request")
    driverUI.requestRows[1].accept:RunScript("OnClick")
    T.settle(world)
    T.eq(driver.env.MuberXDB.stats.driver.muberxXEats, 1, "accepting counts the Muber Eats")
    T.eq(driver.env.MuberXDB.stats.driver.portals, 1, "the portal counter still counts it")
    T.clean(world)
end)

T.test("ListingsForFinder puts the rider's zone first", function()
    local world = T.newWorld()
    local client = world:addClient("Solo") -- zone defaults to Stormwind City
    T.settle(world)
    local Services = client.env.MuberX.Services

    H.injectListings(client, {
        { name = "Far Mage", zone = "Thunder Bluff", prices = { SW = 1 } },
        { name = "Near Mage", zone = "Stormwind City", prices = { SW = 9 } },
        { name = "Other Mage", zone = "Orgrimmar", prices = { SW = 2 } },
    })
    local result = Services.ListingsForFinder()
    T.eq(#result, 3, "all fresh listings are returned")
    T.eq(result[1].name, "Near Mage", "the same-zone driver sorts first despite the higher price")
    T.ok(result[2].zone ~= "Stormwind City" and result[3].zone ~= "Stormwind City",
        "remote drivers follow")
    T.clean(world)
end)

T.test("ListingsForFinder sorts by price, then name, and honors the filter", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local Services = client.env.MuberX.Services

    H.injectListings(client, {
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
    local Services = client.env.MuberX.Services
    local NS = client.env.MuberX

    H.injectListings(client, {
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

-- shown in the Request a Ride tab's driver area for the selected listing.

T.test("the driver note editor commits on focus loss", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("offerRides")

    T.ok(ui.noteEdit, "the note editor exists on Offer Rides")
    T.eq(ui.noteEdit:GetText(), "", "the editor starts with the saved note (empty)")
    T.eq(ui.noteEdit.maxLetters, client.env.MuberX.Constants.NoteMaxChars,
        "the editor caps at the note limit")

    -- Commit on focus loss; lastText stays in sync so the next refresh does
    -- not treat the committed text as a stale edit.
    ui.noteEdit:SetText("Back alley teleports")
    ui.noteEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberXDB.note, "Back alley teleports", "the note commits on focus loss")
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
    T.eq(client.env.MuberXDB.note, "", "an empty box clears the note")

    -- A note set outside the editor resyncs the untouched box on refresh.
    client.env.MuberX.Services.SetNote("Whisper first")
    ui:Refresh()
    T.eq(ui.noteEdit:GetText(), "Whisper first", "the box resyncs to a new note")
    T.clean(world)
end)

T.test("the Request a Ride tab shows each driver's note in the Note column", function()
    local world = T.newWorld()
    local rider = world:addClient("B")
    T.settle(world)
    H.injectListings(rider, {
        { name = "Mage One", prices = { SW = 5 } },
        { name = "Mage Two", prices = { SW = 3 }, note = "Back alley teleports" },
    })
    local ui = H.openWindow(rider)

    -- The note line above the request box is gone; the column replaced it.
    T.eq(ui.noteText, nil, "the note line above the request box is gone")

    -- Rows sort by lowest price, so the 3g noted driver is row 1 and the 5g
    -- un-noted driver is row 2.
    T.ok(ui.driverRows[1].noteText.shown, "the noted driver's row shows the note")
    T.ok(ui.driverRows[1].noteText.text:find("Back alley teleports", 1, true),
        "the note text reads in the column: " .. tostring(ui.driverRows[1].noteText.text))
    T.eq(ui.driverRows[2].noteText.shown, false, "an un-noted driver's cell hides")

    -- The listing withdraws the note: the cell hides without any selection.
    H.injectListings(rider, {
        { name = "Mage One", prices = { SW = 5 } },
        { name = "Mage Two", prices = { SW = 3 } },
    })
    ui:Refresh()
    T.eq(ui.driverRows[1].noteText.shown, false, "the cell hides when the note withdraws")
    T.clean(world)
end)

T.test("a max-length note renders in full, never truncated", function()
    -- The note column widens to the 48-char wire cap (NoteMaxChars), the
    -- cap every writer enforces, so a real note never truncates; the
    -- truncation remains only as a guard against over-cap data.
    local world = T.newWorld()
    local rider = world:addClient("B")
    T.settle(world)
    H.injectListings(rider, {
        { name = "Mage One", prices = { SW = 5 }, note = ("x"):rep(48) },
    })
    local ui = H.openWindow(rider)
    local text = ui.driverRows[1].noteText.text
    T.eq(text, ("x"):rep(48), "the wire-max note renders in full: " .. tostring(text))
    T.clean(world)
end)

-- toggled from the Request a Ride tab rows and managed on the Favorites tab.

T.test("the Find row toggle adds and removes favorites", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    H.injectListings(client, {
        { name = "Mage One", prices = { SW = 5 } },
        { name = "Mage Two", prices = { SW = 3 } },
    })
    local ui = H.openWindow(client)
    local Services = client.env.MuberX.Services
    local Util = client.env.MuberX.Util
    local key = Util.NameKey("Mage One")

    -- Rows sort by lowest price: Mage Two (3g) is row 1, Mage One (5g) row 2.
    local row = ui.driverRows[2]
    T.eq(row.driverName, "Mage One", "the second row is the dearer driver")
    T.eq(row.favIcon.texture, client.env.MuberX.Constants.FavoriteIcon,
        "the toggle carries the chocolate box icon")
    T.eq(row.favIcon.vertexColor[1], 0.4, "an unfavorite driver shows the dim tint")

    -- Clicking the toggle favorites the driver without selecting it.
    row.favButton:RunScript("OnClick")
    local record = client.env.MuberXDB.favorites[key]
    T.ok(record, "the favorite record exists under the NameKey")
    T.eq(record.name, "Mage One", "the record carries the display name")
    T.eq(record.note, "", "the record starts with an empty note")
    T.eq(ui.selectedDriver, nil, "toggling a favorite does not select the driver")
    T.eq(row.favIcon.vertexColor[1], 1, "a favorite driver shows the natural tint")
    T.ok(Services.IsFavorite("Mage One"), "IsFavorite reads the save")

    -- A second click removes it again.
    row.favButton:RunScript("OnClick")
    T.eq(client.env.MuberXDB.favorites[key], nil, "the second click removes the favorite")
    T.ok(not Services.IsFavorite("Mage One"), "IsFavorite clears with the save")

    T.clean(world)
end)

T.test("the Request a Ride tab bottom carries the manual sentence", function()
    -- The playtest moved "Portal casting, grouping, and payment
 -- remain manual." out of the Network footer to the bottom of the Find
    -- tab, where a rider reads it right after the request flow.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)

    T.ok(ui.manualNote, "the Request a Ride tab carries the manual note handle")
    T.ok(ui.manualNote.text:find("Portal casting, grouping, and payment remain manual.", 1, true),
        "the note carries the moved sentence")
    T.eq(ui.manualNote.points[1][4], 12, "the note sits on the content's left margin")
    T.eq(ui.manualNote.points[1][5], -638, "the note sits below the grown request box")
    T.clean(world)
end)

T.test("the request box carries a golden Select Portal label on row two", function()
    -- The playtest asked for a golden "Select Portal and optional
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
    local ui = H.openWindow(client)

    -- Row one is the driver line; row two carries the two gold column headings.
    T.eq(ui.selectedInfo.points[1][5], -466, "the driver line stays on row one")
    T.ok(ui.portalHeading.text:find("Portal", 1, true), "the left heading reads Portal")
    T.eq(ui.portalHeading.points[1][4], 24, "the Portal heading sits on the box's left inset")
    T.eq(ui.portalHeading.points[1][5], -478, "the headings sit on row two, below the driver line")
    T.eq(ui.portalHeading.textColor[1], 1, "the heading text is gold red")
    T.eq(ui.portalHeading.textColor[2], 0.82, "the heading text is gold green")
    T.eq(ui.portalHeading.textColor[3], 0, "the heading text is gold blue")
    T.ok(ui.eatsHeading.text:find("Muber Eats", 1, true), "the right heading reads Muber Eats")
    T.eq(ui.eatsHeading.points[1][4], 346, "the Muber Eats heading heads the column right of the portals")
    T.eq(ui.eatsHeading.points[1][5], -478, "the Muber Eats heading shares the heading row")

    -- The portal rows sit under the headings at a 28px pitch; the
    -- request button rides the driver line at the top of the box.
    T.eq(ui.requestPortalRows[1].check.points[1][5], -498, "the first portal row sits under its heading")
    T.eq(ui.requestPortalRows[2].check.points[1][5], -526, "portal rows run at a 28px pitch")
    T.eq(ui.requestButton.points[1][4], 470, "the request button sits right of the driver line")
    T.eq(ui.requestButton.points[1][5], -466, "the request button shares the driver line row")
    T.eq(ui.foodCheck.points[1][4], 346, "the food check sits in the Muber Eats column")
    T.eq(ui.outgoingInfo.points[1][5], -594, "the outgoing line sits clear below the portal rows")

    -- The rate row sits below the outgoing line and still clears the
    -- grown box bottom (-634).
    T.eq(ui.rateStars[1].points[1][1], "LEFT", "the stars midpoint-anchor to the rate label")
    T.eq(ui.rateStars[1].points[1][5], 0, "the stars centre on the label row")
    T.eq(ui.rateLabel.points[1][5], -616, "the rate label sits below the outgoing line")
    T.clean(world)
end)

