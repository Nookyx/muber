-- My Portals tab tests: the offering toggle, the portal checklist, the
-- price boxes and the default price, the Muber Eats offer rows, the note
-- row and the incoming and outgoing request sections.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 } -- Portal: SW, IF, DN

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

-- Own-faction portals in Constants order (Alliance: SW, IF, DN).
local function ownPortals(client)
    local result = {}
    for _, portal in ipairs(client.env.Muber.Portals) do
        if portal.faction == client.env.Muber.Util.Faction() then result[#result + 1] = portal end
    end
    return result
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

local function injectRequest(db, customer, portalCode, price)
    db.incoming[#db.incoming + 1] = {
        customer = customer, portalCode = portalCode, price = price or 0,
        status = "New", created = 0,
    }
end

-- ---------------------------------------------------------------------------
-- My Portals tab (MUB-9)
-- ---------------------------------------------------------------------------

T.test("the offering toggle flips the service state and its label", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    T.eq(ui.onlineButton.text, "Start offering")
    T.ok(ui.onlineButton.enabled, "Start offering is live while portals are learned and selected")
    T.ok(ui.portalStateLabel.text:find("NOT OFFERING", 1, true), "state label starts NOT OFFERING")
    T.ok(ui.portalStateLabel.text:find("cc7777", 1, true),
        "NOT OFFERING uses the dusty rose: " .. ui.portalStateLabel.text)
    ui.onlineButton:RunScript("OnClick")
    T.eq(client.env.MuberDB.online, true)
    T.eq(ui.onlineButton.text, "Stop offering")
    T.ok(ui.portalStateLabel.text:find("OFFERING", 1, true) and not ui.portalStateLabel.text:find("NOT", 1, true),
        "state label switches to OFFERING: " .. ui.portalStateLabel.text)
    T.ok(ui.portalStateLabel.text:find("78c778", 1, true), "OFFERING uses the soft green")
    ui.onlineButton:RunScript("OnClick")
    T.eq(client.env.MuberDB.online, false)
    T.eq(ui.onlineButton.text, "Start offering")
    T.clean(world)
end)

T.test("F7: the state line counts the enabled portals", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")
    T.ok(ui.portalStateLabel.text:find("(3 portals)", 1, true),
        "the state line counts the enabled portals: " .. ui.portalStateLabel.text)
    T.clean(world)
end)

T.test("the state label hints at learned portals when none are known", function()
    local world = T.newWorld()
    local client = world:addClient("Solo") -- no portal spells at all
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    T.ok(ui.portalStateLabel.text:find("check a learned portal below", 1, true),
        "the no-learned-portals hint shows: " .. ui.portalStateLabel.text)
    -- MUB-20: with nothing learned and nothing selected there is nothing to
    -- offer, so the button disables; MUB-30: the native disabled grey-out is
    -- the only disabled cue. The OnClick guard stays as defense on top.
    T.eq(ui.onlineButton.enabled, false, "Start offering is disabled with nothing to offer")
    T.ok(ui.onlineButton.alpha == nil or ui.onlineButton.alpha == 1,
        "the disabled button keeps the native grey-out, no alpha dimming (MUB-30)")
    ui.onlineButton:RunScript("OnClick")
    T.eq(client.env.MuberDB.online, false, "the disabled button refuses the click as defense")
    T.eq(ui.onlineButton.text, "Start offering", "the refused click leaves the label alone")
    T.clean(world)
end)

T.test("portal rows carry icons, offer checks and explain unlearned portals", function()
    -- Forever's UICheckButtonTemplate is pure art: no OnClick script and no
    -- auto-toggle. Production computes the next state from MuberDB and the
    -- refresh re-syncs the widget. Unlearned rows show a grey name plus a
    -- separate "(unlearned)" marker and hide the price box; the check stays
    -- visible but disabled (native grey-out, per Button:SetEnabled which
    -- CheckButton inherits); SetDestination still refuses a stray click as
    -- defense. The name label carries the hover explanation.
    local world = T.newWorld()
    local learner = world:addClient("Learner", { spells = { 10059 } }) -- only Stormwind
    T.settle(world)
    local ui = openWindow(learner)
    ui:SelectTab("portals")

    local own = ownPortals(learner)
    T.eq(#ui.portalRows, #own, "one row per own-faction destination")
    for index, portal in ipairs(own) do
        local row = ui.portalRows[index]
        T.eq(row.portal.code, portal.code, "row " .. index .. " is " .. portal.code)
        T.eq(row.icon.texture, portal.icon, portal.code .. " row shows its icon")
        T.ok(row.nameLabel.text:find(portal.name, 1, true), portal.code .. " row names the portal")
        T.ok(row.unlearnedLabel, portal.code .. " row has an unlearned marker")
    end

    -- Stormwind is learned and enabled by default; Ironforge is not.
    local sw, ironforge = ui.portalRows[1], ui.portalRows[2]
    T.ok(sw.check:GetChecked(), "learned portal check starts checked")
    T.ok(sw.priceEdit.shown, "learned portal shows its price box")
    T.ok(sw.check.shown, "learned check is visible")
    T.ok(sw.check:IsEnabled(), "learned check is enabled")
    T.ok(not sw.unlearnedLabel.shown, "learned row hides the unlearned marker")

    T.ok(ironforge.unlearnedLabel.shown, "unlearned row shows the marker")
    T.ok(ironforge.unlearnedLabel.text:find("(unlearned)", 1, true), "the marker reads (unlearned)")
    T.ok(not ironforge.priceEdit.shown, "unlearned portal hides its price box")
    T.ok(ironforge.check.shown, "unlearned check stays visible")
    T.ok(not ironforge.check:IsEnabled(), "unlearned check is disabled, not hidden")

    ironforge.nameLabel:RunScript("OnEnter")
    local tip = learner.env.GameTooltip.text or ""
    T.ok(tip:find("haven't learned", 1, true), "unlearned name tooltip explains the missing spell")

    -- The click guard stays as defense even though the disabled check
    -- cannot be clicked in-game; a stray script call is still refused.
    ironforge.check:RunScript("OnClick")
    local guidance = false
    for _, text in ipairs(world:visibleTexts("Learner")) do
        if text:find("You haven't learned Portal: Ironforge", 1, true) then guidance = true end
    end
    T.ok(guidance, "click prints the SetDestination guidance")
    T.ok(not ironforge.check:GetChecked(), "the refused click leaves the check unchecked")

    -- Learn Ironforge mid-session and refresh: marker, check enabled state
    -- and tooltip switch.
    learner.env.LearnSpellForTests(11416)
    ui:Refresh()
    T.ok(not ironforge.unlearnedLabel.shown, "learned row drops the marker")
    T.ok(ironforge.check.shown, "check is visible")
    T.ok(ironforge.check:IsEnabled(), "learned check is enabled again")
    ironforge.nameLabel:RunScript("OnEnter")
    tip = learner.env.GameTooltip.text or ""
    T.ok(tip:find("Toggle", 1, true), "learned tooltip explains the toggle")
    T.ok(not tip:find("haven't learned", 1, true), "learned tooltip no longer claims the spell is missing")

    -- Toggling the offer check writes the DB and stays in sync on refresh.
    sw.check:RunScript("OnClick")
    T.eq(learner.env.MuberDB.destinations.SW, false, "unchecking clears the destination")
    T.ok(not sw.check:GetChecked(), "the check reflects the DB")
    sw.check:RunScript("OnClick")
    T.eq(learner.env.MuberDB.destinations.SW, true, "rechecking enables the destination")
    T.ok(sw.check:GetChecked(), "the check reflects the DB again")
    T.clean(world)
end)

T.test("horde portal rows are compact: three own-faction rows, no holes", function()
    local world = T.newWorld()
    local horde = world:addClient("H", { faction = "Horde" })
    T.settle(world)
    local ui = openWindow(horde)
    ui:SelectTab("portals")

    T.eq(#ui.portalRows, 3, "only own-faction portals get rows")
    local names = {}
    for index, row in ipairs(ui.portalRows) do
        names[#names + 1] = row.portal.code
    end
    local text = table.concat(names, "|")
    T.ok(text:find("ORG", 1, true), "Orgrimmar row present")
    T.ok(text:find("UC", 1, true), "Undercity row present")
    T.ok(text:find("TB", 1, true), "Thunder Bluff row present")
    T.ok(not text:find("SW", 1, true), "no Alliance portal row")
    T.clean(world)
end)

T.test("price boxes show the default state, own prices and the reset path", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")
    local sw = ui.portalRows[1]

    -- The row carries no Reset button and no last-price affordance (MUB-40):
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

T.test("MUB-24: the price box filters input to a decimal gold amount", function()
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

-- MUB-43: the "Set default" button is gone, reversing MUB-28 on the user's
-- explicit call. Every price box already commits on Enter or focus loss, so
-- the button added no capability. The row keeps the coin, the label, the box
-- and the "g" (MUB-20 pins that geometry), and the single focus-loss commit
-- path stays exactly as it was.

T.test("MUB-43: the Set default button is gone and focus loss still commits", function()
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

T.test("MUB-40: the default price and the free-portals check share one left-column line", function()
    -- Beta.5 playtest feedback: both controls live in the LEFT column (the
    -- right column holds only Muber Eats), the default price FIRST, the
    -- free-portals check after it. ONE line at the -553 band: coin + label
    -- + box + "g", then the 24px check with its label anchored to the
    -- check's right edge. MUB-41 shrank the box from 52px to 40px, so the
    -- "g" follows the narrower box. MUB-48 pushed the band down with the
    -- header row; MUB-54 pushed it another 8px below the roomier 36px rows;
    -- the taller GameFontNormal headers pushed the divider (and the whole
    -- table below it) another 4px in the beta.8 gap round.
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
    T.eq(label.points[1][1], "LEFT", "the label anchors LEFT to the coin (MUB-88)")
    T.eq(label.points[1][2], coin, "the label anchors to the coin icon")
    T.eq(label.points[1][4], 10, "the label sits 10px right of the coin (x=48)")
    T.eq(label.points[1][5], 0, "the label rides the coin's vertical center")
    T.eq(box.points[1][4], 142, "the box follows the label")
    T.eq(box.points[1][5], -553, "the box sits on the coin/free-check line")
    T.eq(box.width, 40, "the box is the MUB-41 40px width")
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
    -- MUB-20: the label anchors LEFT to the checkbox's RIGHT edge with no
    -- vertical offset, so its center lines up with the 24px checkbox instead
    -- of drifting above it (beta.4 feedback).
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

T.test("incoming requests live in their own titled section", function()
    -- The Accept/Decline pair answers inbound
    -- requests under a "Requests (N)" title, N counting the pending ones,
    -- separated from the services column by a hairline.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    T.ok(ui.requestsTitle, "the requests section has a stored title")
    T.eq(ui.requestsTitle.text, "Requests (0)", "the title counts pending requests")
    T.ok(ui.requestSeparator and ui.requestSeparator.colorTexture, "a drawn separator marks the section")

    -- With no pending requests every pooled row is hidden.
    for index, row in ipairs(ui.requestRows) do
        T.ok(not row.shown, "request row " .. index .. " hidden with no pending request")
    end

    -- One pending request: the title counts it and the row appears with a
    -- live Accept handler (wired per refresh, never by a stale index).
    injectRequest(client.env.MuberDB, "Test B", "SW", 5)
    ui:Refresh()
    T.eq(ui.requestsTitle.text, "Requests (1)", "the title counts one pending request")
    T.ok(ui.requestRows[1].shown, "the request row appears")
    T.ok(ui.requestRows[1].label.text:find("Test B", 1, true), "the row names the customer")
    T.ok(ui.requestRows[1].label.text:find("|cff3FC7EB", 1, true), "the customer name rides in mage blue (MUB-60)")
    -- A Muber Eats-flagged request names the food and water on its row.
    client.env.MuberDB.incoming[#client.env.MuberDB.incoming + 1] = {
        customer = "Test C", portalCode = "IF", price = 0, status = "New", created = 0, muberEats = "FW",
    }
    ui:Refresh()
    T.eq(ui.requestsTitle.text, "Requests (2)", "the title counts both pending requests")
    T.ok(ui.requestRows[2].label.text:find("+ food", 1, true), "the row names the food")
    T.ok(ui.requestRows[2].label.text:find("+ water", 1, true), "the row names the water")
    T.ok(ui.requestRows[2].label.text:find("FREE", 1, true), "unpriced eats render free (MUB-132)")
    T.clean(world)
end)

T.test("MUB-9: the request row centres its text and buttons on the 22px row", function()
    -- The label anchors LEFT-to-LEFT: its edge midpoint sits on the row's
    -- vertical centre, so the text centres on the 22px row instead of
    -- hanging at its top, and the 22px Accept/Decline buttons chained to
    -- the label's RIGHT edge midpoint centre exactly on the row inside
    -- the hover highlight.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    local row = ui.requestRows[1]
    T.eq(row.height, 22, "the row holder is 22px tall")
    T.eq(row.label.points[1][1], "LEFT", "the label anchors its edge midpoint")
    T.eq(row.label.points[1][2], row, "to the row holder")
    T.eq(row.label.points[1][3], "LEFT", "left edge to left edge")
    T.eq(row.label.points[1][4], 0, "at the row's left edge")
    T.eq(row.label.points[1][5], 0, "on the row's vertical centre")
    T.eq(row.accept.points[1][1], "LEFT", "Accept anchors to the label edge")
    T.eq(row.accept.points[1][2], row.label, "Accept follows the label, not a fixed x")
    T.eq(row.accept.points[1][3], "RIGHT", "Accept sits right of the label text")
    T.eq(row.accept.points[1][4], 12, "Accept sits 12px after the label text")
    T.eq(row.accept.points[1][5], 0, "Accept rides the label's vertical centre")
    T.eq(row.accept.height, 22, "the button is the row's full height")
    T.eq(row.decline.points[1][2], row.accept, "Decline chains to Accept")
    T.eq(row.decline.height, 22, "the button is the row's full height")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- Muber Eats (MUB-34): the mage offers conjured food/water with the
-- service, the rider requests them alongside the portal.
-- ---------------------------------------------------------------------------

T.test("MUB-34: My Portals Muber Eats rows offer food and water with a price", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(mage)
    ui:SelectTab("portals")

    -- Both rows exist, unchecked, with empty price boxes (0 = free once the
    -- offer stands). The offer checks carry the offer* prefix: the Find tab
    -- owns the bare foodCheck/waterCheck names for the request row, and the
    -- mage client builds both tabs, so the two rows cannot share widget
    -- names. Each row also carries a green FREE marker that replaces the "g"
    -- suffix while the offer stands and its price reads free.
    T.ok(ui.offerFoodCheck and ui.foodEdit, "the food row widgets exist")
    T.ok(ui.offerWaterCheck and ui.waterEdit, "the water row widgets exist")
    T.ok(ui.foodFreeLabel and ui.waterFreeLabel, "the free markers exist")
    T.eq(ui.offerFoodCheck:GetChecked(), false, "food starts unchecked")
    T.eq(ui.offerWaterCheck:GetChecked(), false, "water starts unchecked")
    T.eq(ui.foodEdit:GetText(), "", "the food price box starts empty")
    T.eq(ui.waterEdit:GetText(), "", "the water price box starts empty")
    T.eq(ui.foodFreeLabel.shown, false, "no FREE marker while food is unoffered")
    T.eq(ui.foodGLabel.shown, true, "the food g suffix shows while unoffered")
    T.eq(ui.waterFreeLabel.shown, false, "no FREE marker while water is unoffered")
    T.eq(ui.waterGLabel.shown, true, "the water g suffix shows while unoffered")

    -- Checking food offers it; an empty box falls back to the eats
    -- default price (1g), so the "g" suffix stays and no FREE marker
    -- shows. A 0 eats default swaps in the green FREE marker.
    ui.offerFoodCheck:RunScript("OnClick")
    T.eq(mage.env.MuberDB.offerFood, true, "checking offers food")
    T.eq(mage.env.MuberDB.foodPrice, "", "an empty box stays empty and uses the default")
    T.eq(ui.offerFoodCheck:GetChecked(), true, "the refresh re-syncs the check")
    T.eq(ui.foodFreeLabel.shown, false, "a default-priced offer shows no FREE marker")
    T.eq(ui.foodGLabel.shown, true, "the g suffix stays for a default-priced offer")
    ui.eatsDefaultEdit:SetText("0")
    ui.eatsDefaultEdit:RunScript("OnEditFocusLost")
    T.eq(ui.foodFreeLabel.shown, true, "the FREE marker shows at a 0 eats default")
    T.eq(ui.foodGLabel.shown, false, "the g suffix yields to the FREE marker")
    ui.eatsDefaultEdit:SetText("1")
    ui.eatsDefaultEdit:RunScript("OnEditFocusLost")

    -- Typing a price commits on focus loss; the raw sanitized text stores
    -- (not the FormatGold rendering), so "2.5" never becomes "2.50". The
    -- priced offer returns the "g" suffix.
    ui.foodEdit:SetText("5")
    ui.foodEdit:RunScript("OnEditFocusLost")
    T.eq(mage.env.MuberDB.foodPrice, "5", "the typed price commits")
    T.eq(ui.foodEdit.lastText, "5", "lastText stays in sync")
    T.eq(ui.foodFreeLabel.shown, false, "the FREE marker hides for a priced offer")
    T.eq(ui.foodGLabel.shown, true, "the g suffix returns for a priced offer")

    -- Unchecking withdraws the offer but keeps the price string; rechecking
    -- restores it unchanged. The FREE marker only ever rides a standing
    -- offer, so it stays hidden while withdrawn.
    ui.offerFoodCheck:RunScript("OnClick")
    T.eq(mage.env.MuberDB.offerFood, false, "unchecking withdraws the offer")
    T.eq(mage.env.MuberDB.foodPrice, "5", "the price string survives")
    T.eq(ui.foodFreeLabel.shown, false, "the FREE marker hides with the withdrawn offer")
    ui.offerFoodCheck:RunScript("OnClick")
    T.eq(mage.env.MuberDB.offerFood, true, "rechecking restores the offer")
    T.eq(mage.env.MuberDB.foodPrice, "5", "the restored offer keeps its price")
    T.eq(ui.foodFreeLabel.shown, false, "the restored priced offer shows no FREE marker")

    -- The water mirrors with its own switch and box.
    ui.offerWaterCheck:RunScript("OnClick")
    T.eq(mage.env.MuberDB.offerWater, true, "checking offers water")
    T.eq(mage.env.MuberDB.waterPrice, "", "an empty water box stays empty and uses the default")
    T.eq(ui.waterFreeLabel.shown, false, "a default-priced water offer shows no FREE marker")
    T.eq(ui.waterGLabel.shown, true, "the water g suffix stays for a default-priced offer")
    ui.waterEdit:SetText("2.5")
    ui.waterEdit:RunScript("OnEditFocusLost")
    T.eq(mage.env.MuberDB.waterPrice, "2.5", "the raw price text stores")
    T.eq(ui.waterFreeLabel.shown, false, "the water FREE marker hides for a priced offer")
    T.clean(world)
end)

T.test("MUB-37: the Find request row and the My Portals offer row own separate widgets", function()
    local world = T.newWorld()
    local mage = world:addClient("M", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(mage)

    -- Structural: the Find request row owns find-prefixed icon/label handles.
    -- Before the fix both tabs wrote the same four handles (foodIcon,
    -- foodLabel, waterIcon, waterLabel); the My Portals build, running last,
    -- left those pointing at its own widgets and orphaned the Find ones.
    T.ok(ui.findFoodIcon and ui.findFoodLabel and ui.findWaterIcon and ui.findWaterLabel,
        "the Find request row owns findFoodIcon/findFoodLabel/findWaterIcon/findWaterLabel")
    T.ok(ui.findFoodIcon ~= ui.foodIcon and ui.findWaterIcon ~= ui.waterIcon,
        "the Find icons are distinct from the My Portals offer icons")

    -- Behavioral: the harness starts controls hidden, so Show the offer icons
    -- first to model their in-game default (visible). A Find refresh with no
    -- listing selected must not hide them: pre-fix, RefreshFind's hide branch
    -- hid the My Portals widgets through the collided handles, which is the
    -- missing-icons bug the user reported.
    ui.foodIcon:Show()
    ui.waterIcon:Show()
    ui:Refresh()
    T.ok(ui.foodIcon.shown, "the My Portals food offer icon survives a Find refresh with no selection")
    T.ok(ui.waterIcon.shown, "the My Portals water offer icon survives a Find refresh with no selection")
    T.eq(ui.findFoodIcon.shown, false, "the Find food icon stays hidden with no selection")
    T.eq(ui.findWaterIcon.shown, false, "the Find water icon stays hidden with no selection")

    -- The show branch drives the Find widgets: a selected listing that offers
    -- both muberEats shows the Find icons and price labels and leaves the
    -- offer row visible.
    injectListings(mage, { { name = "Mage One", prices = { SW = 5 }, food = "0", water = "2" } })
    ui:Refresh()
    ui.mageRows[1]:RunScript("OnClick")
    T.ok(ui.findFoodIcon.shown, "the Find food icon shows when the listing offers food")
    T.ok(ui.findWaterIcon.shown, "the Find water icon shows when the listing offers water")
    T.ok(ui.findFoodLabel and ui.findFoodLabel.text:find("FREE", 1, true), "the Find food price reads as FREE on the Find label (MUB-89)")
    T.ok(ui.findFoodLabel and ui.findFoodLabel.text:find("78c778", 1, true), "the Find food price renders in the soft green (MUB-89)")
    T.ok(ui.findWaterLabel and ui.findWaterLabel.text:find("2g", 1, true), "the Find water price reads on the Find label")
    T.ok(ui.foodIcon.shown, "the offer food icon stays visible while the Find row shows")
    T.ok(ui.waterIcon.shown, "the offer water icon stays visible while the Find row shows")
    T.clean(world)
end)

T.test("MUB-37: the offer rows sit in the right column beside the portal rows", function()
    local world = T.newWorld()
    local mage = world:addClient("M", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(mage)
    ui:SelectTab("portals")

    -- MUB-40 moved the Muber Eats rows to the right column beside
    -- the portal rows; MUB-52 shifted the column +100px with the resize.
    -- The icon-to-label gap matches the portals column's 10px: the 24px
    -- icon at x=634 ends at 658, the w44 name starts at 668 and ends at
    -- 712, the check follows at 716, the box at 746 and the "g" at 790.
    -- The food row aligns with the first portal row (top -445); the water
    -- row sits one 34px pitch below it. MUB-48 moved the label into the
    -- header band (level with Portal / Offer / Price at -422).
    T.eq(ui.muberEatsLabel.points[1][4], 634, "the Muber Eats label heads the right column")
    T.eq(ui.muberEatsLabel.points[1][5], -422, "the label sits in the header band")
    T.eq(ui.foodIcon.points[1][4], 634, "the food offer icon starts the right column")
    T.eq(ui.foodIcon.points[1][5], -445, "the food icon re-centers on the first portal row")
    T.eq(ui.foodIcon.width, 24, "the food offer icon is the harmonized 24px size")
    T.eq(ui.foodLabel.points[1][1], "LEFT", "the food name anchors by its left edge")
    T.eq(ui.foodLabel.points[1][2], ui.foodIcon, "the food name anchors to its icon")
    T.eq(ui.foodLabel.points[1][4], 10, "the food name follows its icon at the 10px gap")
    T.eq(ui.foodLabel.points[1][5], 0, "the food name shares the icon's vertical center")
    T.eq(ui.offerFoodCheck.points[1][4], 716, "the food check follows the label")
    T.eq(ui.offerFoodCheck.points[1][5], -445, "the food check aligns with the portal row top")
    T.eq(ui.foodEdit.points[1][4], 762, "the food price box aligns with the default price box")
    T.eq(ui.foodEdit.points[1][5], -445, "the food box shares the check/icon line")
    T.eq(ui.foodEdit.width, 40, "the food box is the MUB-41 40px width")
    T.eq(ui.foodGLabel.points[1][2], ui.foodEdit, "the food g label anchors to its box")
    T.eq(ui.foodGLabel.points[1][4], 4, "the food g label follows the box at 4px")
    T.eq(ui.foodGLabel.points[1][5], 0, "the food g label shares the box's vertical center")
    T.eq(ui.waterIcon.points[1][4], 634, "the water offer icon starts the right column")
    T.eq(ui.waterIcon.points[1][5], -479, "the water icon re-centers one pitch below the food icon")
    T.eq(ui.waterIcon.width, 24, "the water offer icon is the harmonized 24px size")
    T.eq(ui.waterLabel.points[1][2], ui.waterIcon, "the water name anchors to its icon")
    T.eq(ui.waterLabel.points[1][4], 10, "the water name follows its icon at the 10px gap")
    T.eq(ui.waterLabel.points[1][5], 0, "the water name shares the icon's vertical center")
    T.eq(ui.offerWaterCheck.points[1][4], 716, "the water check follows the label")
    T.eq(ui.offerWaterCheck.points[1][5], -479, "the water check sits one pitch below the food check")
    T.eq(ui.waterEdit.points[1][4], 762, "the water price box aligns with the default price box")
    T.eq(ui.waterEdit.points[1][5], -479, "the water box shares the check/icon line")
    T.eq(ui.waterEdit.width, 40, "the water box is the MUB-41 40px width")
    T.eq(ui.waterGLabel.points[1][2], ui.waterEdit, "the water g label anchors to its box")
    T.eq(ui.waterGLabel.points[1][4], 4, "the water g label follows the box at 4px")
    T.eq(ui.waterGLabel.points[1][5], 0, "the water g label shares the box's vertical center")

    -- The green FREE markers sit in the "g" suffix's place (the refresh
    -- swaps them while a free offer stands), one per row on the row's line.
    T.eq(ui.foodFreeLabel.points[1][1], "LEFT", "the food FREE marker anchors LEFT to its box")
    T.eq(ui.foodFreeLabel.points[1][2], ui.foodEdit, "the food FREE marker anchors to its box")
    T.eq(ui.foodFreeLabel.points[1][4], 4, "the food FREE marker takes the g suffix's place, right of the box")
    T.eq(ui.foodFreeLabel.points[1][5], 0, "the food FREE marker shares the box's vertical center")
    T.eq(ui.waterFreeLabel.points[1][1], "LEFT", "the water FREE marker anchors LEFT to its box")
    T.eq(ui.waterFreeLabel.points[1][2], ui.waterEdit, "the water FREE marker anchors to its box")
    T.eq(ui.waterFreeLabel.points[1][4], 4, "the water FREE marker takes the g suffix's place, right of the box")
    T.eq(ui.waterFreeLabel.points[1][5], 0, "the water FREE marker shares the box's vertical center")

    -- The offer icons carry the Muber Eats textures (symbolic: the picks
    -- live in Constants so the UI cannot drift from them).
    T.eq(ui.foodIcon.texture, mage.env.Muber.Constants.MuberEatsIcons.Food, "the food icon uses the food texture")
    T.eq(ui.waterIcon.texture, mage.env.Muber.Constants.MuberEatsIcons.Water, "the water icon uses the water texture")
    T.clean(world)
end)

-- ---------------------------------------------------------------------------
-- MUB-40/41/42: the two-column upper zone, the full-width note row and the
-- full-width Requests band (beta.4 playtest feedback).
-- ---------------------------------------------------------------------------

T.test("MUB-40: the divider spans the portal rows and stops above the free line", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    -- The vertical hairline separates the portal rows from the Muber Eats
    -- column and ends above the free/default line (-553), so that line and
    -- the note line below run undivided. MUB-52 moved the column boundary
    -- right with the resize; MUB-54 grew the divider with the roomier rows;
    -- the beta.8 header round moved the whole table down 4px with it.
    T.ok(ui.columnDivider, "the upper zone carries a vertical divider")
    T.eq(ui.columnDivider.points[1][4], 620, "the divider sits between the two columns")
    T.eq(ui.columnDivider.points[1][5], -445, "the divider starts at the first portal row")
    T.eq(ui.columnDivider.height, 104, "the divider ends at -179, above the free/default line")
    T.eq(ui.columnDivider.colorTexture[4], 0.25, "the divider uses the separator hairline treatment")
    T.clean(world)
end)

T.test("MUB-41: every gold price box is 40px wide and the portal row reflows", function()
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

T.test("MUB-42: the driver note row carries its icon and a cap-sized field", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    -- The note row harmonizes with the rest of the tab: the 24px icon on the
    -- left margin at x=14 (aligned with the coin and the portal icons), the
    -- label on the city-name x (48), and the box right of the label, sized
    -- to the 48-char wire cap with buffer (MUB-76: the field ran ~1100px for
    -- a 48-char note).
    T.ok(ui.noteIcon, "the note row carries an icon")
    T.eq(ui.noteIcon.points[1][4], 14, "the note icon aligns with the coin and portal icons")
    T.eq(ui.noteIcon.points[1][5], -581, "the note icon re-centers on the note row")
    T.eq(ui.noteIcon.width, 24, "the note icon is the harmonized 24px size")
    T.eq(ui.noteIcon.texture, client.env.Muber.Constants.NoteIcon, "the icon uses the NoteIcon texture")

    local labelPoint = ui.noteLabel.points[1]
    T.eq(labelPoint[1], "LEFT", "the label anchors on its left edge")
    T.eq(labelPoint[2], ui.noteEdit, "relative to the note editor")
    T.eq(labelPoint[3], "LEFT", "to the editor's left edge")
    T.eq(labelPoint[4], -84, "offset back to the city-name x")
    T.eq(labelPoint[5], 0, "and no vertical offset")
    T.eq(ui.noteEdit.points[1][4] + labelPoint[4], 48,
        "the label lands on the city-name x (MUB-88)")

    T.eq(ui.noteEdit.points[1][4], 132, "the editor starts right of the icon and label")
    T.eq(ui.noteEdit.points[1][5], -581, "the editor sits on the note row")
    T.eq(ui.noteEdit.width, 360, "the editor is sized to the 48-char cap with buffer")
    T.clean(world)
end)

T.test("MUB-75: every gold g renders in the shared gold triple", function()
    -- The beta.3 playtest caught the "g" suffix rendering white next to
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

T.test("MUB-40: Requests fills the band below a full-width separator", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    -- The separator moved below the note row and spans the content; the
    -- title sits under it; the twelve-row pool starts at -84 with the 28px
    -- pitch and the last row ends well inside the resized content bottom.
    -- MUB-77 opened the note-row-to-separator gap to 6px; the separator,
    -- title and pool rise 8px with the note row's smaller icons (the note
    -- icon's bottom edge now ends 8px higher) so the 6px note-to-separator
    -- gap holds, keeping the 6px separator-to-title and the 22px title-to-row
    -- gaps.
    T.eq(ui.requestSeparator.points[1][4], 12, "the separator spans the content from the left margin")
    T.eq(ui.requestSeparator.points[1][5], -56, "the separator sits 6px below the header band")
    T.eq(ui.requestSeparator.width, 1228, "the separator is full width")
    T.eq(ui.requestsTitle.points[1][4], 12, "the title sits on the left margin")
    T.eq(ui.requestsTitle.points[1][5], -62, "the title sits 6px below the separator")
    T.eq(#ui.requestRows, 12, "the pool carries twelve rows")
    T.eq(ui.requestRows[1].points[1][5], -84, "the first row starts below the title")
    T.eq(ui.requestRows[2].points[1][5], -84 - 28, "the rows keep the 28px pitch")
    T.eq(ui.requestRows[12].points[1][5], -84 - 11 * 28, "the last row stays inside the content bottom")
    T.clean(world)
end)

T.test("MUB-48: both portal tables carry yellow headers over a hairline divider", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)

    -- Find tab: the column headers sit over the list, yellow, with a
    -- hairline divider below them (the in-list section headers group
    -- the rows below).
    T.eq(#ui.findHeaders, 6, "the find table carries six headers")
    T.eq(ui.findHeaders[1].text, "Mage", "the first column header is Mage")
    T.eq(ui.findHeaders[2].text, "Zone", "the zone column header is Zone")
    T.eq(ui.findHeaders[3].text, "Portals", "the portals column header is Portals")
    T.eq(ui.findHeaders[4].text, "Note", "the note column header is Note")
    T.eq(ui.findHeaders[5].text, "Rating", "the rating column header is Rating")
    T.eq(ui.findHeaders[6].text, "Favorite", "the favorite column header is Favorite")
    for index = 1, 6 do
        local header = ui.findHeaders[index]
        T.eq(header.points[1][5], -66, "find header " .. index .. " sits on the header row")
        T.eq(header.textColor[1], 1, "find header " .. index .. " is gold")
        T.eq(header.textColor[2], 0.82, "find header " .. index .. " keeps the selection gold")
        T.eq(header.textColor[3], 0, "find header " .. index .. " has no blue")
    end
    T.eq(ui.findHeaderDivider.width, 1228, "the find divider spans the list width")
    T.eq(ui.findHeaderDivider.points[1][5], -82, "the find divider sits below the headers")
    T.eq(ui.findHeaderDivider.colorTexture[4], 0.25, "the find divider uses the hairline treatment")

    -- My Portals: Portal / Offer / Price headers over the first row, the
    -- divider between them, and the rows start at -445 with the 36px pitch
    -- (MUB-54: 32px rows plus a 4px gap; beta.8: 4px more for the taller
    -- headers and the 6px divider gap).
    ui:SelectTab("portals")
    T.eq(#ui.portalHeaders, 3, "the portal table carries three headers")
    T.eq(ui.portalHeaders[1].text, "Portal", "the first column header is Portal")
    T.eq(ui.portalHeaders[2].text, "Offer", "the offer column header is Offer")
    T.eq(ui.portalHeaders[3].text, "Price", "the price column header is Price")
    for index = 1, 3 do
        local header = ui.portalHeaders[index]
        T.eq(header.points[1][5], -422, "portal header " .. index .. " sits on the header band")
        T.eq(header.textColor[1], 1, "portal header " .. index .. " is gold")
        T.eq(header.textColor[2], 0.82, "portal header " .. index .. " keeps the selection gold")
        T.eq(header.textColor[3], 0, "portal header " .. index .. " has no blue")
    end
    T.eq(ui.portalHeaderDivider.width, 1228, "the portal divider spans the content width")
    T.eq(ui.portalHeaderDivider.points[1][5], -438, "the portal divider sits below the headers")
    T.eq(ui.portalHeaderDivider.colorTexture[4], 0.25, "the portal divider uses the hairline treatment")

    T.eq(ui.portalRows[1].holder.points[1][5], -445, "the first portal row starts below the divider")
    T.eq(ui.portalRows[2].holder.points[1][5], -445 - 36, "the rows keep the 36px pitch (MUB-54)")
    T.eq(ui.portalRows[3].holder.points[1][5], -445 - 72, "the last row ends above the free/default line")
    T.clean(world)
end)

T.test("MUB-77: the portal-row and rune icons harmonize their sizes", function()
    -- MUB-77 harmonized the tab icons; MUB-88 settles every one of them at
    -- the 24px band. The coin, food, water and note icons are pinned by
    -- their own tests; this pins the two that had no geometry pin: the
    -- portal-row icon (24px, recentered in the 32px row) and the rune icon
    -- (24px, keeping its optical center on the label).
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    -- The portal-row icon: 24px, anchored 2px in from the holder's left
    -- edge and recentered vertically in the 32px row (top -4).
    local icon = ui.portalRows[1].icon
    T.eq(icon.width, 24, "the portal-row icon is the harmonized 24px")
    T.eq(icon.points[1][4], 2, "the icon keeps its 2px left inset in the row")
    T.eq(icon.points[1][5], -4, "the icon re-centers vertically in the 32px row")

    -- The rune icon: 24px, TOPRIGHT-anchored to the name label's left edge,
    -- top 6px above it so the icon keeps its optical center (the lift grows
    -- with the icon: 18px@+3, 24px@+6, 28px@+8).
    T.eq(ui.runeIcon.width, 24, "the rune icon is the harmonized 24px")
    T.eq(ui.runeIcon.points[1][1], "TOPRIGHT", "the rune icon anchors to the name label")
    T.eq(ui.runeIcon.points[1][4], -4, "the icon sits 4px left of the name label")
    T.eq(ui.runeIcon.points[1][5], 6, "the icon top sits 6px above the name label")

    T.clean(world)
end)

T.test("MUB-88: every My Portals icon is 24px and the left column aligns", function()
    -- The beta.6 playtest confirmed the MUB-85 harmonization but preferred
    -- the smaller 24px icons with tighter spacing. The per-control tests
    -- above pin each piece; this pins the harmonization as a whole so a
    -- future edit cannot drop one icon back to a different size or margin:
    -- all six icons at 24px, the left-column icons (portal row, coin, note)
    -- on x=14, and the three row labels (city name, default price, driver
    -- note) on the city-name x=48 with the portals column's 10px
    -- icon-to-label gap.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    -- Size: every icon harmonized to 24px.
    T.eq(ui.portalRows[1].icon.width, 24, "the portal-row icon is 24px")
    T.eq(ui.runeIcon.width, 24, "the rune icon is 24px")
    T.eq(ui.defaultPriceCoin.width, 24, "the coin icon is 24px")
    T.eq(ui.foodIcon.width, 24, "the food icon is 24px")
    T.eq(ui.waterIcon.width, 24, "the water icon is 24px")
    T.eq(ui.noteIcon.width, 24, "the note icon is 24px")

    -- Left alignment: the left-column icons all start at x=14. The portal-row
    -- icon sits 2px into its holder, which the tab places at x=12.
    local row = ui.portalRows[1]
    T.eq(row.holder.points[1][4] + row.icon.points[1][4], 14,
        "the portal-row icon starts at the left margin")
    T.eq(ui.defaultPriceCoin.points[1][4], 14, "the coin starts at the left margin")
    T.eq(ui.noteIcon.points[1][4], 14, "the note icon starts at the left margin")

    -- Label spacing: the three row labels all start at the city-name x=48.
    T.eq(row.nameLabel.points[1][1], "LEFT", "the city name anchors by its left edge")
    T.eq(row.nameLabel.points[1][2], row.icon, "the city name anchors to the row icon")
    T.eq(row.nameLabel.points[1][4], 10, "the city name starts 10px right of the icon (x=48)")
    T.eq(ui.defaultPriceLabel.points[1][1], "LEFT", "the default price label anchors LEFT to the coin")
    T.eq(ui.defaultPriceLabel.points[1][2], ui.defaultPriceCoin, "the default price label anchors to the coin icon")
    T.eq(ui.defaultPriceLabel.points[1][4], 10, "the default price label starts 10px right of the coin (x=48)")
    T.eq(ui.noteEdit.points[1][4] + ui.noteLabel.points[1][4], 48,
        "the driver note label starts at x=48")

    T.clean(world)
end)

T.test("MUB-40: overflow requests collapse into a +N more line", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    -- Twelve pending fit the pool exactly: every row shows, no overflow line.
    for index = 1, 12 do
        injectRequest(client.env.MuberDB, "Customer " .. index, "SW", 5)
    end
    ui:Refresh()
    T.eq(ui.requestsTitle.text, "Requests (12)", "the title counts all twelve")
    for index = 1, 12 do
        T.ok(ui.requestRows[index].shown, "row " .. index .. " shows at twelve pending")
    end
    T.ok(not ui.requestRows[12].label.text:find("more", 1, true), "no overflow line at twelve pending")

    -- Two more: rows 1..11 stay real, slot 12 becomes the "+3 more" line
    -- (N = pending - 11), its answer buttons hidden, title keeps the truth.
    injectRequest(client.env.MuberDB, "Customer 13", "SW", 5)
    injectRequest(client.env.MuberDB, "Customer 14", "SW", 5)
    ui:Refresh()
    T.eq(ui.requestsTitle.text, "Requests (14)", "the title keeps the true count")
    for index = 1, 11 do
        T.ok(ui.requestRows[index].shown, "row " .. index .. " stays a real row")
        T.ok(ui.requestRows[index].accept.shown, "row " .. index .. " keeps its answer buttons")
    end
    T.ok(ui.requestRows[12].shown, "the overflow line shows")
    T.ok(ui.requestRows[12].label.text:find("+3 more", 1, true),
        "the overflow line counts the hidden requests: " .. tostring(ui.requestRows[12].label.text))
    T.ok(not ui.requestRows[12].accept.shown, "the overflow line hides Accept")
    T.ok(not ui.requestRows[12].decline.shown, "the overflow line hides Decline")

    -- Back to twelve pending: the overflow line becomes a real row again, with
    -- its answer buttons restored.
    client.env.MuberDB.incoming[13].status = "Declined"
    client.env.MuberDB.incoming[14].status = "Declined"
    ui:Refresh()
    T.eq(ui.requestsTitle.text, "Requests (12)", "the title recounts the pending twelve")
    T.ok(not ui.requestRows[12].label.text:find("more", 1, true), "the overflow line is gone")
    T.ok(ui.requestRows[12].accept.shown, "the restored row shows Accept again")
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

T.test("MUB-54: the request box is a hairline border with padded content", function()
    -- Beta.5 playtest (MUB-54 tweaks 2-4): the request box lost its dark
    -- fill, its border took the divider hairline color (white @ 0.25), and
    -- everything inside the box gained a 12px left inset so the content
    -- clears the border. The box position and the y layout are unchanged
    -- from MUB-51; the rate row below stays outside. Before the fix the box
    -- still carried the #1f1a13 fill and the un-inset content.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)

    local box = ui.requestBox
    T.ok(box, "the request section carries a box handle")
    -- Classic backs the box in a dark neutral at the shared 0.45 alpha
    -- (MUB-123); the border still takes the divider hairline color.
    T.ok(box.fill, "the box carries a backfill")
    T.eq(box.fill.colorTexture[1], 0, "the Classic fill is black")
    T.eq(box.fill.colorTexture[4], 0.45, "the Classic fill sits at the shared alpha")

    -- Four 1px border strips in the divider hairline color.
    T.eq(#box.borders, 4, "the box carries four border strips")
    for index, strip in ipairs(box.borders) do
        T.ok(strip.shown, "border strip " .. index .. " shows with no selection")
        T.eq(strip.colorTexture[1], 1, "strip " .. index .. " is white")
        T.eq(strip.colorTexture[2], 1, "strip " .. index .. " stays white")
        T.eq(strip.colorTexture[3], 1, "strip " .. index .. " stays white")
        T.eq(strip.colorTexture[4], 0.25, "strip " .. index .. " uses the hairline alpha")
    end
    -- The top strip pins the box geometry: from the content's left margin
    -- at -454 across the full width; the box grows to contain the rate row
    -- (bottom strip at -629).
    T.eq(box.borders[1].points[1][4], 12, "the box starts at the content's left margin")
    T.eq(box.borders[1].points[1][5], -454, "the box top sits below the note line")
    T.eq(box.borders[1].width, 1228, "the box spans the content width")
    T.eq(box.borders[2].points[1][5], -634, "the box bottom clears the rate row")

    -- The content inside the box clears the border with the 12px inset.
    T.eq(ui.selectedInfo.points[1][4], 24, "the header text insets from the border")
    T.eq(ui.requestPortalRows[1].check.points[1][4], 24, "the portal checks inset too")
    T.eq(ui.foodCheck.points[1][4], 346, "the Muber Eats check sits in the column right of the portals")
    T.eq(ui.requestButton.points[1][4], 470, "the request button sits right of the driver line")
    T.eq(ui.outgoingInfo.points[1][4], 24, "the latest-request line insets too")

    -- The y layout: the header (-462) through the latest request (-582,
    -- shifted down by the golden Select Portal label row) and the rate row
    -- (-608) all sit inside the box, which grows to contain the rate row
    -- (bottom -629); the rate row insets from the border like every other
    -- control in the box.
    T.eq(ui.selectedInfo.points[1][5], -462, "the header sits inside the box top")
    T.eq(ui.outgoingInfo.points[1][5], -594, "the latest-request line sits inside the box")
    T.eq(ui.rateLabel.points[1][5], -616, "the rate row sits inside the box")
    T.eq(ui.rateLabel.points[1][4], 24, "the rate row insets from the border")
    T.clean(world)
end)

T.test("MUB-128: a portal priced at 0 shows FREE in the g suffix's place, undimmed", function()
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
