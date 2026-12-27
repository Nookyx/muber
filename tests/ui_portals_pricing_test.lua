-- My Portals price tests: per-portal and default price boxes, the
-- free-portal check, input filtering, and the shared gold rendering.
-- Extracted from ui_portals_test.lua; the helpers are duplicated here
-- on purpose so the files stay independent.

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

T.test("price boxes show the default state, own prices and the reset path", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")
    local sw = ui.portalRows[1]

    -- The row carries no Reset button and no last-price affordance:
    -- the box prefills the effective price, typing saves it, and emptying
    -- the box is the one reset path.
    T.eq(sw.resetButton, nil, "the row carries no Reset button")
    T.eq(sw.lastLabel, nil, "the row carries no last-price label")
    T.eq(sw.lastLabelButton, nil, "the row carries no last-price click target")

    -- Default state: grey number, grey "default" label.
    T.eq(client.env.MuberDB.prices.SW, nil, "no own price starts")
    T.eq(sw.priceEdit:GetText(), "1", "the box prefills the effective price")
    T.eq(sw.priceEdit.textColor[1], 136 / 255, "default price renders grey")
    T.ok(sw.defaultLabel.shown, "the default label shows")

    -- The tooltip explains the empty-box path (the Reset button is gone).
    sw.priceEdit:RunScript("OnEnter")
    local tip = client.env.GameTooltip.text or ""
    T.ok(tip:find("Leave empty to use the default price", 1, true),
        "the tooltip explains the empty-box reset path")

    -- Commit a new price on focus loss (Enter releases focus, which fires
    -- OnEditFocusLost, so one commit path covers both).
    sw.priceEdit:SetText("7")
    sw.priceEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberDB.prices.SW, 7, "the edit commits on focus loss")
    T.eq(sw.priceEdit.textColor[1], 1, "own price renders white")
    T.ok(not sw.defaultLabel.shown, "the default label hides")

    -- An empty box means "back to default": the only reset path now.
    sw.priceEdit:SetText("9")
    sw.priceEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberDB.prices.SW, 9, "second price commits")
    sw.priceEdit:SetText("")
    sw.priceEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberDB.prices.SW, nil, "the empty box resets to the default")
    T.eq(sw.priceEdit:GetText(), "1", "the box resyncs to the default price")
    T.ok(sw.defaultLabel.shown, "the default label returns")
    T.clean(world)
end)

T.test("the price box filters input to a decimal gold amount", function()
    -- SetNumeric(true) blocks "." and "," on Forever, so the box is a plain
    -- edit box with an OnTextChanged filter (Util.SanitizeGoldText) instead.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")
    local sw = ui.portalRows[1]

    sw.priceEdit:SetText("0..5,,x")
    sw.priceEdit:RunScript("OnTextChanged", true)
    T.eq(sw.priceEdit:GetText(), "0.5", "the filter keeps digits and one dot")

    sw.priceEdit:SetText("0.50")
    sw.priceEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberDB.prices.SW, 0.5, "the decimal price commits")

    -- The default price box carries the same filter.
    ui.defaultPriceEdit:SetText("2,25")
    ui.defaultPriceEdit:RunScript("OnTextChanged", true)
    T.eq(ui.defaultPriceEdit:GetText(), "2.25", "a comma decimal normalizes")
    ui.defaultPriceEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberDB.defaultPrice, 2.25, "the decimal default commits")

    -- Display sites render the decimal in the shared gold: a listing at
    -- 0.5g shows "0.50g" on its mage cell and destination button
    -- (FormatGold wrapped in the GoldCode).
    ui:SelectTab("find")
    injectListings(client, { { name = "Test A", prices = { SW = 0.5 } } })
    ui:Refresh()
    ui.mageRows[1]:RunScript("OnClick")
    local gold = client.env.Muber.Constants.GoldCode
    T.eq(ui.mageRows[1].cells[1].price.text, gold .. "0.50g|r", "the mage cell renders two decimals in gold")
    T.eq(ui.requestPortalRows[1].label.text, "Stormwind (" .. gold .. "0.50g|r)", "the portal row renders two decimals in gold")
    T.clean(world)
end)

T.test("the default price box commits the new default on focus loss", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    T.eq(client.env.MuberDB.defaultPrice, 1, "default price starts at 1")
    ui.defaultPriceEdit:SetText("2")
    ui.defaultPriceEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberDB.defaultPrice, 2, "the default price box commits")

    -- A portal with its own price ignores the new default.
    client.env.Muber.Services.SetPrice("SW", 5)
    ui.defaultPriceEdit:SetText("3")
    ui.defaultPriceEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.Muber.Services.PortalPrice("SW"), 5, "the own price wins over the default")
    T.eq(client.env.Muber.Services.PortalPrice("IF"), 3, "other portals follow the new default")
    T.clean(world)
end)

-- the "Set default" button is gone, reversing on the user's
-- explicit call. Every price box already commits on Enter or focus loss, so
-- the button added no capability. The row keeps the coin, the label, the box
-- and the "g" ( pins that geometry), and the single focus-loss commit
-- path stays exactly as it was.

T.test("the Set default button is gone and focus loss still commits", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    T.eq(ui.defaultPriceButton, nil, "the Set default button is gone")
    T.eq(client.env.MuberDB.defaultPrice, 1, "default price starts at 1")

    -- The box still commits on focus loss (Enter clears focus, which fires
    -- the same handler).
    ui.defaultPriceEdit:SetText("2")
    ui.defaultPriceEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberDB.defaultPrice, 2, "focus loss still commits")
    T.eq(ui.defaultPriceEdit.lastText, "2", "lastText follows the committed text")

    -- An over-cap amount is refused and lastText stays put.
    ui.defaultPriceEdit:SetText("9999999")
    ui.defaultPriceEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberDB.defaultPrice, 2, "an over-cap amount is refused")
    T.eq(ui.defaultPriceEdit.lastText, "2", "lastText survives a refused commit")
    T.clean(world)
end)

T.test("the default price and the free-portals check share one left-column line", function()
    -- Beta.5 playtest feedback: both controls live in the LEFT column (the
    -- right column holds only Muber Eats), the default price FIRST, the
    -- free-portals check after it. ONE line at the -553 band: coin + label
    -- + box + "g", then the 24px check with its label anchored to the
    -- check's right edge. shrank the box from 52px to 40px, so the
    -- "g" follows the narrower box. pushed the band down with the
    -- header row; pushed it another 8px below the roomier 36px rows;
    -- the taller GameFontNormal headers pushed the divider (and the whole
    -- table below it) another 4px in the gap round.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    local coin = ui.defaultPriceCoin
    local label = ui.defaultPriceLabel
    local box = ui.defaultPriceEdit
    local g = ui.defaultPriceGLabel
    local check = ui.freeCheck
    T.ok(coin, "the coin is stored for pinning")
    T.ok(label, "the label is stored for pinning")
    T.ok(g, "the g label is stored for pinning")

    -- The coin harmonizes with every other tab icon at 24px and puts the
    -- label on the city-name x (48): the 24px coin at x=14 ends at 38, a
    -- 10px gap lands the label on 48, the portal-row icon-to-city spacing.
    -- The price block shifts left with the label so the row keeps its gaps.
    T.eq(coin.width, 24, "the coin is the harmonized 24px size")
    T.eq(coin.points[1][4], 14, "the coin fronts the block at the left margin")
    T.eq(coin.points[1][5], -553, "the coin re-centers on the free/default line")
    T.eq(label.points[1][1], "LEFT", "the label anchors LEFT to the coin")
    T.eq(label.points[1][2], coin, "the label anchors to the coin icon")
    T.eq(label.points[1][4], 10, "the label sits 10px right of the coin (x=48)")
    T.eq(label.points[1][5], 0, "the label rides the coin's vertical center")
    T.eq(box.points[1][4], 142, "the box follows the label")
    T.eq(box.points[1][5], -553, "the box sits on the coin/free-check line")
    T.eq(box.width, 40, "the box is the 40px width")
    T.eq(g.points[1][1], "LEFT", "the default-price g anchors LEFT to its box")
    T.eq(g.points[1][2], box, "the default-price g anchors to the box")
    T.eq(g.points[1][4], 4, "the g sits right of the 40px box")
    T.eq(g.points[1][5], 0, "the g rides the box's vertical center")

    -- The check follows the price block and stays left of the divider.
    T.eq(check.points[1][4], 244, "the free check clears the default FREE label")
    T.eq(check.points[1][5], -553, "the check sits on the free/default line")
    T.ok(g.points[1][4] + g.width < check.points[1][4],
        "the price block stays left of the check")
    T.clean(world)
end)

T.test("the free checkbox hides the price boxes behind a green FREE label", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")
    local sw = ui.portalRows[1]

    T.ok(not ui.freeCheck:GetChecked(), "free mode starts off")
    T.ok(sw.priceEdit.shown, "price box visible while paid")
    T.ok(not sw.freeLabel.shown, "no FREE label while paid")

    ui.freeCheck:RunScript("OnClick")
    T.eq(client.env.MuberDB.free, true, "the click turns free mode on")
    T.ok(ui.freeCheck:GetChecked(), "the check reflects the DB")
    T.ok(sw.priceEdit.shown, "the price box stays editable in free mode")
    T.ok(not sw.gLabel.shown, "the g suffix yields to FREE in free mode")
    T.ok(sw.freeLabel.shown, "the FREE label shows")
    T.ok(sw.freeLabel.text:find("FREE", 1, true), "the FREE label reads FREE")
    T.eq(client.env.Muber.Services.PortalPrice("SW"), 0, "every price reads 0 in free mode")

    ui.freeCheck:RunScript("OnClick")
    T.eq(client.env.MuberDB.free, false, "the click turns free mode off")
    T.ok(not ui.freeCheck:GetChecked(), "the check unchecks")
    T.ok(sw.priceEdit.shown, "price boxes return")
    T.ok(not sw.freeLabel.shown, "the FREE label hides")
    T.clean(world)
end)

T.test("the free portals label centers vertically on its checkbox", function()
    -- the label anchors LEFT to the checkbox's RIGHT edge with no
    -- vertical offset, so its center lines up with the 24px checkbox instead
    -- of drifting above it ( feedback).
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    T.ok(ui.freePortalsLabel, "the label is stored for anchoring")
    local pt = ui.freePortalsLabel.points and ui.freePortalsLabel.points[1]
    T.ok(pt, "the label is anchored")
    T.eq(pt[1], "LEFT", "the label anchors on its left edge")
    T.eq(pt[2], ui.freeCheck, "relative to the free checkbox")
    T.eq(pt[3], "RIGHT", "to the checkbox's right edge")
    T.eq(pt[4], 4, "with a 4px gap")
    T.eq(pt[5], 0, "and no vertical offset")
    T.clean(world)
end)

T.test("every gold price box is 40px wide and the portal row reflows", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")
    local sw = ui.portalRows[1]

    -- All four call sites shrink from 52px to 40px.
    T.eq(sw.priceEdit.width, 40, "the portal row box is 40px")
    T.eq(ui.defaultPriceEdit.width, 40, "the default price box is 40px")
    T.eq(ui.foodEdit.width, 40, "the food box is 40px")
    T.eq(ui.waterEdit.width, 40, "the water box is 40px")

    -- The portal row reflows around the narrower box: the "g" follows it at
    -- x=310 and the "default" label at x=324; with the Reset button and the
    -- last-price label gone the row ends at the "default" label.
    T.eq(sw.priceEdit.points[1][4], 266, "the portal price box keeps its column")
    T.eq(sw.gLabel.points[1][2], sw.priceEdit, "the g anchors to the 40px box")
    T.eq(sw.gLabel.points[1][4], 4, "the g follows the 40px box at 4px")
    T.eq(sw.gLabel.points[1][5], 0, "the g shares the box's vertical center")
    T.eq(sw.defaultLabel.points[1][2], sw.gLabel, "the default label anchors to the g")
    T.eq(sw.defaultLabel.points[1][4], 4, "the default label follows the g at 4px")
    T.clean(world)
end)

T.test("every gold g renders in the shared gold triple", function()
    -- The playtest caught the "g" suffix rendering white next to
    -- the gold amount: the four g labels inherited the white highlight.
    -- Each must tint itself with Constants.GoldColor instead. The harness
    -- records textColor only when SetTextColor runs, so it is nil before
    -- the fix.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    local gold = client.env.Muber.Constants.GoldColor
    local gLabels = { ui.defaultPriceGLabel, ui.foodGLabel, ui.waterGLabel }
    for _, row in ipairs(ui.portalRows) do
        gLabels[#gLabels + 1] = row.gLabel
    end
    for index, label in ipairs(gLabels) do
        T.ok(label.textColor, "g label " .. index .. " tints itself instead of inheriting white")
        T.eq(label.textColor[1], gold[1], "g label " .. index .. " matches the gold red")
        T.eq(label.textColor[2], gold[2], "g label " .. index .. " matches the gold green")
        T.eq(label.textColor[3], gold[3], "g label " .. index .. " matches the gold blue")
    end

    T.clean(world)
end)

T.test("ResetPrice clears one portal's own price and rejects unknown codes", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local Services = client.env.Muber.Services

    Services.SetPrice("SW", 7)
    T.eq(client.env.MuberDB.prices.SW, 7, "the own price is set")
    T.ok(Services.ResetPrice("SW"), "reset reports success")
    T.eq(client.env.MuberDB.prices.SW, nil, "the own price is gone")
    T.eq(Services.PortalPrice("SW"), client.env.MuberDB.defaultPrice, "the price falls back to the default")

    local printed = false
    for _, text in ipairs(client.chatTexts) do
        if text:find("Stormwind price reset to the default", 1, true) then printed = true end
    end
    T.ok(printed, "the reset prints the effective default")

    T.eq(Services.ResetPrice("XX"), false, "an unknown code is refused")
    T.eq(Services.ResetPrice(nil), false, "a missing code is refused")
    T.clean(world)
end)

T.test("a portal priced at 0 shows FREE in the g suffix's place, undimmed", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")
    local sw = ui.portalRows[1]

    -- Own price 0: the box stays editable, the suffix reads FREE and the
    -- number is not dimmed.
    ui.portalRows[1].priceEdit:SetText("0")
    ui.portalRows[1].priceEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberDB.prices.SW, 0, "the zero price commits")
    T.ok(sw.priceEdit.shown, "the price box stays editable at 0")
    T.ok(sw.freeLabel.shown, "the FREE marker shows at price 0")
    T.ok(not sw.gLabel.shown, "the g suffix yields to FREE at price 0")
    T.eq(sw.freeLabel.points[1][1], "LEFT", "the portal FREE marker anchors LEFT to its box")
    T.eq(sw.freeLabel.points[1][2], sw.priceEdit, "the portal FREE marker anchors to its box")
    T.eq(sw.freeLabel.points[1][4], 4, "the portal FREE marker takes the g suffix's place")
    T.eq(sw.priceEdit.textColor[1], 1, "a free price is not dimmed")

    -- Back to a paid price: the g suffix returns.
    sw.priceEdit:SetText("3")
    sw.priceEdit:RunScript("OnEditFocusLost")
    T.ok(sw.gLabel.shown, "the g suffix returns for a paid price")
    T.ok(not sw.freeLabel.shown, "the FREE marker hides for a paid price")
    T.clean(world)
end)

