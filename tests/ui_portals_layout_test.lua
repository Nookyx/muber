-- My Portals layout tests: portal row geometry, the offer rows, the
-- driver note row, the section headers, and icon sizes. Extracted from
-- ui_portals_test.lua; the helpers are duplicated here on purpose so
-- the files stay independent.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 } -- Portal: SW, IF, DN

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

local function ownPortals(client)
    local result = {}
    for _, portal in ipairs(client.env.Muber.Portals) do
        if portal.faction == client.env.Muber.Util.Faction() then result[#result + 1] = portal end
    end
    return result
end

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

T.test("the offer rows sit in the right column beside the portal rows", function()
    local world = T.newWorld()
    local mage = world:addClient("M", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(mage)
    ui:SelectTab("portals")

    -- moved the Muber Eats rows to the right column beside
    -- the portal rows; shifted the column +100px with the resize.
    -- The icon-to-label gap matches the portals column's 10px: the 24px
    -- icon at x=634 ends at 658, the w44 name starts at 668 and ends at
    -- 712, the check follows at 716, the box at 746 and the "g" at 790.
    -- The food row aligns with the first portal row (top -445); the water
    -- row sits one 34px pitch below it. moved the label into the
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
    T.eq(ui.foodEdit.width, 40, "the food box is the 40px width")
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
    T.eq(ui.waterEdit.width, 40, "the water box is the 40px width")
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

-- full-width Requests band ( playtest feedback).

T.test("the divider spans the portal rows and stops above the free line", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    -- The vertical hairline separates the portal rows from the Muber Eats
    -- column and ends above the free/default line (-553), so that line and
    -- the note line below run undivided. moved the column boundary
    -- right with the resize; grew the divider with the roomier rows;
    -- the header round moved the whole table down 4px with it.
    T.ok(ui.columnDivider, "the upper zone carries a vertical divider")
    T.eq(ui.columnDivider.points[1][4], 620, "the divider sits between the two columns")
    T.eq(ui.columnDivider.points[1][5], -445, "the divider starts at the first portal row")
    T.eq(ui.columnDivider.height, 104, "the divider ends at -179, above the free/default line")
    T.eq(ui.columnDivider.colorTexture[4], 0.25, "the divider uses the separator hairline treatment")
    T.clean(world)
end)

T.test("the driver note row carries its icon and a cap-sized field", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    -- The note row harmonizes with the rest of the tab: the 24px icon on the
    -- left margin at x=14 (aligned with the coin and the portal icons), the
    -- label on the city-name x (48), and the box right of the label, sized
    -- to the 48-char wire cap with buffer (the field ran ~1100px for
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
        "the label lands on the city-name x")

    T.eq(ui.noteEdit.points[1][4], 132, "the editor starts right of the icon and label")
    T.eq(ui.noteEdit.points[1][5], -581, "the editor sits on the note row")
    T.eq(ui.noteEdit.width, 360, "the editor is sized to the 48-char cap with buffer")
    T.clean(world)
end)

T.test("both portal tables carry yellow headers over a hairline divider", function()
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
    -- (32px rows plus a 4px gap; : 4px more for the taller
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
    T.eq(ui.portalRows[2].holder.points[1][5], -445 - 36, "the rows keep the 36px pitch")
    T.eq(ui.portalRows[3].holder.points[1][5], -445 - 72, "the last row ends above the free/default line")
    T.clean(world)
end)

T.test("the portal-row and rune icons harmonize their sizes", function()
    -- harmonized the tab icons; settles every one of them at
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

T.test("every My Portals icon is 24px and the left column aligns", function()
    -- The playtest confirmed the harmonization but preferred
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

T.test("the request box is a hairline border with padded content", function()
    -- Beta.5 playtest ( tweaks 2-4): the request box lost its dark
    -- fill, its border took the divider hairline color (white @ 0.25), and
    -- everything inside the box gained a 12px left inset so the content
    -- clears the border. The box position and the y layout are unchanged
    -- from ; the rate row below stays outside. Before the fix the box
    -- still carried the #1f1a13 fill and the un-inset content.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)

    local box = ui.requestBox
    T.ok(box, "the request section carries a box handle")
    -- Default backs the box in a dark neutral at 0.45 alpha; the border
    -- still takes the divider hairline color.
    T.ok(box.fill, "the box carries a backfill")
    T.eq(box.fill.colorTexture[1], 0, "the Default fill is black")
    T.eq(box.fill.colorTexture[4], 0.45, "the Default fill sits at 0.45 alpha")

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
    T.eq(ui.selectedInfo.points[1][5], -466, "the header sits inside the box top")
    T.eq(ui.outgoingInfo.points[1][5], -594, "the latest-request line sits inside the box")
    T.eq(ui.rateLabel.points[1][5], -616, "the rate row sits inside the box")
    T.eq(ui.rateLabel.points[1][4], 24, "the rate row insets from the border")
    T.clean(world)
end)

