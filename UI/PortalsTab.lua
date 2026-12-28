-- Offer Rides tab (Mages only): the offering controls, the portal
-- checklist and the incoming and outgoing request sections. Split out of
-- UI/MainFrame.lua so each tab owns its build and refresh in one file;
-- the methods live on the UI table (NS.UI) so the Refresh dispatch and
-- the tests see them like every other tab's methods.

local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

NS.Module("UI.PortalsTab", { "Core.Constants", "Core.Theme", "Core.Appearance", "Core.Util", "Services.PortalServices", "UI.Widgets", "UI.MainFrame" })
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local ThemeMod = NS.Mod("Core.Theme")
local AppearanceMod = NS.Mod("Core.Appearance")
local ServicesMod = NS.Mod("Services.PortalServices")
local WidgetsMod = NS.Mod("UI.Widgets")
local UI = NS.UI
local SafeClick = WidgetsMod.SafeClick
local SetControlTooltip = WidgetsMod.SetControlTooltip
local CreateLabel = WidgetsMod.CreateLabel
local CreateTextEditBox = WidgetsMod.CreateTextEditBox
local CreateButton = WidgetsMod.CreateButton
local AddHeader = WidgetsMod.AddHeader
local CreateNumericEditBox = WidgetsMod.CreateNumericEditBox
local AddRowHover = WidgetsMod.AddRowHover

-- Offer Rides tab: portal rows and the requests section. The 36px pitch
-- leaves a 4px gap between the 32px rows (the zero-gap rows read
-- clamped), keeping the three-row stack clear of the free/default line
-- below, with room for the header band above.
local PORTAL_ROW_PITCH, PORTAL_ROW_HEIGHT = 36, 32
-- The portal-row icon is harmonized with the other tab icons (24px band)
-- rather than filling the 32px row; it re-centers vertically in the row.
local PORTAL_ICON = 24
local REQUEST_ROW_PITCH = 28

-- Portal tooltip that matches the current learned state. The unlearned
-- explanation is carried by the name label, which keeps the mouse, as well
-- as the check; the check is disabled while unlearned (Button:SetEnabled,
-- inherited by CheckButton, works on Forever), so a stray script call on it
-- is still refused by Services.SetDestination, which prints the guidance.
local function PortalTooltip(portal, learned)
    if learned == false then
        return "You haven't learned Portal: " .. portal.name .. " yet, so it cannot be offered."
    end
    return "Toggle whether " .. portal.name .. " is included in your portal advert."
end

-- The Rune of Portals bag count and the item's own icon, both read live and
-- guarded (rule 5): a missing or erroring item API reads as count 0 with no
-- icon, never an error. The count comes from the shared Services reader
-- (the rune guard reads the same value); the icon comes from the item
-- itself, so no texture path is hardcoded and the art always matches it.
local function RuneInfo()
    local count = ServicesMod.RuneCount()
    local icon = nil
    if type(C_Item) == "table" and type(C_Item.GetItemInfoInstant) == "function" then
        -- The icon is the fifth return: itemID, itemType, itemSubType,
        -- itemEquipLoc, icon, classID, subClassID.
        local ok, _, _, _, _, itemIcon = pcall(C_Item.GetItemInfoInstant, ConstantsMod.RuneOfPortalsId)
        icon = UtilMod.Plain(ok and itemIcon or nil)
    end
    return count, icon
end

-- Row and divider width: the content width minus the 12px side margins,
-- the same rule as the Find list. Kept local like the other tab geometry.
local PORTAL_LIST_WIDTH = 1228

-- Fallback advance for a name measurement when GetStringWidth is
-- unavailable, matching the rate-label fallback in FindRequestPanel.
local REQUEST_NAME_CHAR_PITCH = 9.5

-- Measured width of plain text (no colour codes) in the row's font,
-- through a hidden FontString the caller owns. The fallback prices
-- the same text at a flat per-character pitch.
local function MeasureTextWidth(measure, text)
    measure:SetText(text or "")
    if type(measure.GetStringWidth) == "function" then
        return math.ceil(measure:GetStringWidth())
    end
    return math.ceil(REQUEST_NAME_CHAR_PITCH * #(text or ""))
end

-- One request row inside the scroll child. Created on demand by
-- RefreshPortals so any number of accepted and pending lines is
-- reachable; the Accept/Decline handlers are wired per refresh.
local function CreateRequestRow(scrollChild, index)
    local rowHolder = CreateFrame("Frame", nil, scrollChild)
    rowHolder:SetSize(PORTAL_LIST_WIDTH, 22)
    rowHolder:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, -((index - 1) * REQUEST_ROW_PITCH))
    -- The request rows are data rows like the Find listing and the
    -- favorites blocks: they take the mouse and carry the shared
    -- hover highlight (the child buttons still own their clicks).
    rowHolder:EnableMouse(true)
    AddRowHover(rowHolder)
    -- The label anchors LEFT-to-LEFT so its edge midpoint carries the
    -- row's vertical centre. Accept anchors 12px right of the label's
    -- right edge (LEFT-to-RIGHT, y 0), so the buttons follow the row
    -- text instead of sitting at a fixed x; Decline chains 8px right
    -- of Accept. The buttons are 16 tall in the 22-tall row, so they
    -- sit inside the row fill instead of cutting through it.
    rowHolder.label = CreateLabel(rowHolder, "", 0, 0, nil, "GameFontHighlight")
    rowHolder.label:ClearAllPoints()
    rowHolder.label:SetPoint("LEFT", rowHolder, "LEFT", 0, 0)
    -- RefreshPortals sizes the label to its measured text, so the
    -- answer buttons chain off a real right edge and the line never
    -- wraps onto a second line inside the 22px row.
    rowHolder.label:SetWordWrap(false)
    -- Hidden measuring FontString for the name button below: same
    -- font as the label, plain text only, so GetStringWidth measures
    -- the name glyphs and not the label's colour codes. Never shown
    -- and never takes the mouse.
    rowHolder.nameMeasure = rowHolder:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    rowHolder.nameMeasure:Hide()
    -- The mage name is the row's only whisper hit area: a transparent
    -- button over the name glyphs only, sized per refresh from the
    -- measured name. Left click preps a whisper straight away, right
    -- click opens the Whisper context menu, the same one the Find
    -- driver rows open. The worst case, a 25-char name, still ends
    -- well before the destination and price text. Created before
    -- the answer buttons
    -- so they stay on top of it if a measurement ever overshoots.
    rowHolder.nameButton = CreateFrame("Button", nil, rowHolder)
    rowHolder.nameButton:SetSize(0, 22)
    rowHolder.nameButton:SetPoint("LEFT", rowHolder.label, "LEFT", 0, 0)
    rowHolder.nameButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    rowHolder.nameButton:SetScript("OnClick", SafeClick(function(self, button)
        if button == "RightButton" then
            WidgetsMod.OpenWhisperContextMenu(self, self.whisperName)
        else
            WidgetsMod.OpenWhisper(self.whisperName)
        end
    end))
    -- The creation-time handlers are no-ops so a stale row index can
    -- never fire ReplyToRequest or CancelIncomingRide.
    rowHolder.accept = CreateButton(rowHolder, "Accept", 0, 0, 72, 16, function() end)
    rowHolder.accept:ClearAllPoints()
    rowHolder.accept:SetPoint("LEFT", rowHolder.label, "RIGHT", 12, 0)
    rowHolder.decline = CreateButton(rowHolder, "Decline", 0, 0, 84, 16, function() end)
    rowHolder.decline:ClearAllPoints()
    rowHolder.decline:SetPoint("LEFT", rowHolder.accept, "RIGHT", 8, 0)
    -- Cancel takes the Accept slot on accepted rows, anchored to the
    -- label like Accept, so pending and accepted rows share one
    -- button column instead of a second one. Complete chains 8px
    -- right of Cancel, in the Decline column accepted rows do not
    -- use, so the two accepted-row actions stay disjoint.
    rowHolder.cancel = CreateButton(rowHolder, "Cancel", 0, 0, 72, 16, function() end)
    rowHolder.cancel:ClearAllPoints()
    rowHolder.cancel:SetPoint("LEFT", rowHolder.label, "RIGHT", 12, 0)
    rowHolder.complete = CreateButton(rowHolder, "Complete", 0, 0, 72, 16, function() end)
    rowHolder.complete:ClearAllPoints()
    rowHolder.complete:SetPoint("LEFT", rowHolder.cancel, "RIGHT", 8, 0)
    return rowHolder
end

-- Decline opens a reason menu instead of declining outright: one
-- entry per code, following the guarded context-menu pattern in
-- Widgets. Without MenuUtil the button declines with the Other
-- default, so it never becomes a dead button.
local function OpenDeclineMenu(row, item)
    if type(MenuUtil) ~= "table" or type(MenuUtil.CreateContextMenu) ~= "function" then
        ServicesMod.ReplyToRequest(item, false)
        return
    end
    MenuUtil.CreateContextMenu(row.decline, function(_, rootDescription)
        for _, reason in ipairs(ConstantsMod.DeclineReasons) do
            rootDescription:CreateButton(reason.code, function()
                ServicesMod.ReplyToRequest(item, false, reason.code)
            end)
        end
    end)
end

-- Built once from UI:Show() through the addTab closure, which registers
-- the tab and returns its content frame. The Mage-only branch stays a
-- build-time branch here (class cannot change during a session).
function UI:BuildPortalsTab(addTab)
    local tabIcons = ConstantsMod.TabIcons
    self.portalRows = {}
    self.requestRows = {}
    local modern = AppearanceMod.IsModern()
    if UtilMod.IsMage() then
        local portals = addTab("portals", "Offer Rides", tabIcons.MyPortals)

        -- Gold "(N)" pending-request counter, beside the tab label:
        -- the red corner badge read as an error state. RefreshBadge (the
        -- shell's, pcall-guarded like the tab refreshes) fills and shows it.
        local counter = self.tabs.portals.button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        counter:SetPoint("LEFT", self.tabs.portals.button.labelText, "RIGHT", 8, 0)
        counter:SetTextColor(ThemeMod.Gold()[1], ThemeMod.Gold()[2], ThemeMod.Gold()[3])
        counter:Hide()
        self.tabs.portals.countLabel = counter

        -- 600px, no word wrap: the longest state line (59 visible
        -- characters) fits at over 10px/char, so no branch leaks right.
        self.portalStateLabel = CreateLabel(portals, "Portal Service: NOT OFFERING", 12, -6, 600, "GameFontNormal")
        self.portalStateLabel:SetWordWrap(false)
        self.onlineButton = CreateButton(portals, "Start offering", 12, -26, 130, 24, function()
            -- With nothing learned and nothing selected
            -- there is nothing to offer, so starting is refused. Stopping
            -- stays available in every state. RefreshPortals disables and
            -- dims the button in that state; this guard covers a stray
            -- click or a stale enabled state during lockdown.
            if not MuberDB.online and #ServicesMod.EnabledPortals() == 0 then return end
            ServicesMod.SetOnline(not MuberDB.online)
        end, "Offer or stop offering portal services. Network presence is unaffected.", modern and true or nil)

        -- Rune of Portals count, top-right of the header band: the
        -- item's own icon, a "Rune of Portals:" name label and the bag
        -- count. The colon follows the addon's label-value convention
        -- ("Portal Service:", "MuberNet Status:").
        -- The count auto-sizes with its right edge pinned to the list's
        -- right margin; the name label and the icon track the count's left
        -- edge, so the [icon][name][count] block stays right-aligned at any
        -- count. The name reads white; the count tiers by how many runes the
        -- bag holds (RefreshPortals). The icon hides when the item art
        -- cannot be resolved.
        self.runeCountLabel = portals:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        self.runeCountLabel:SetPoint("TOPRIGHT", portals, "TOPRIGHT", -12, -7)
        self.runeCountLabel:SetText("0")
        local runeNameColor = modern and ThemeMod.TextPrimary() or { 1, 1, 1 }
        self.runeCountLabel:SetTextColor(runeNameColor[1], runeNameColor[2], runeNameColor[3])
        self.runeNameLabel = portals:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        self.runeNameLabel:SetPoint("TOPRIGHT", self.runeCountLabel, "TOPLEFT", -6, 0)
        self.runeNameLabel:SetText("Rune of Portals:")
        self.runeNameLabel:SetTextColor(runeNameColor[1], runeNameColor[2], runeNameColor[3])
        self.runeIcon = portals:CreateTexture(nil, "ARTWORK")
        self.runeIcon:SetSize(24, 24)
        -- Every Offer Rides icon harmonizes to 24px. The icon lifts so its
        -- optical center stays on the name label line (the lift grows with
        -- the icon: the 18px version sat at +3, the 24px at +6, the 28px
        -- at +8).
        self.runeIcon:SetPoint("TOPRIGHT", self.runeNameLabel, "TOPLEFT", -4, 6)
        self.runeIcon:Hide()

        -- The portal table's column headers, yellow, with a hairline
        -- divider before the first row.
        self.portalHeaders = {
            AddHeader(portals, "Portal", 14, -422, 100),
            AddHeader(portals, "Offer", 244, -422, 44),
            AddHeader(portals, "Price", 288, -422, 52),
        }
        local portalHeaderDivider = portals:CreateTexture(nil, "ARTWORK")
        portalHeaderDivider:SetSize(PORTAL_LIST_WIDTH, 1)
        -- The divider sits 16px below the header top edge (4px of clearance
        -- under the taller GameFontNormal header box), and the first row
        -- starts 6px below the divider: the standard table gap.
        portalHeaderDivider:SetPoint("TOPLEFT", portals, "TOPLEFT", 12, -438)
        local hairline = ThemeMod.Hairline()
        portalHeaderDivider:SetColorTexture(hairline[1], hairline[2], hairline[3], hairline[4])
        self.portalHeaderDivider = portalHeaderDivider

        -- One row per own-faction portal (compacted like the old grid:
        -- no holes for the other faction).
        for _, portal in ipairs(ConstantsMod.Portals) do
            if portal.faction == UtilMod.Faction() then
                local index = #self.portalRows + 1
                local y = -445 - (index - 1) * PORTAL_ROW_PITCH
                local holder = CreateFrame("Frame", nil, portals)
                holder:SetSize(PORTAL_LIST_WIDTH, PORTAL_ROW_HEIGHT)
                holder:SetPoint("TOPLEFT", portals, "TOPLEFT", 12, y)

                local icon = holder:CreateTexture(nil, "ARTWORK")
                icon:SetSize(PORTAL_ICON, PORTAL_ICON)
                -- The 24px icon re-centers in the 32px row (top -4).
                icon:SetPoint("TOPLEFT", holder, "TOPLEFT", 2, -4)
                icon:SetTexture(portal.icon)

                -- Row layout: <icon> <city
                -- name> <(unlearned) marker, unlearned only> <offer
                -- check, visible always and disabled while unlearned>.
                -- The name label takes the mouse so it can carry the
                -- hover explanation. The 24px icon at holder x=2 ends at
                -- 26, and the 10px icon-to-label gap lands the name on
                -- holder x=36 (the city-name x the whole left column
                -- harmonizes to).
                local nameLabel = CreateLabel(holder, portal.name, 36, -6, 104, "GameFontHighlight")
                -- Centered on the row icon: LEFT anchor only, so the
                -- label's midpoint rides the icon's vertical center.
                nameLabel:ClearAllPoints()
                nameLabel:SetPoint("LEFT", icon, "RIGHT", 10, 0)
                nameLabel:EnableMouse(true)

                local unlearnedLabel = CreateLabel(holder, "(unlearned)", 144, -6, 80, "GameFontDisable")
                unlearnedLabel:ClearAllPoints()
                unlearnedLabel:SetPoint("LEFT", nameLabel, "RIGHT", 4, 0)
                unlearnedLabel:SetTextColor(ThemeMod.DimRGB()[1], ThemeMod.DimRGB()[2], ThemeMod.DimRGB()[3])
                unlearnedLabel:Hide()

                -- "Offer" check button bound to MuberDB.destinations.
                -- Forever's UICheckButtonTemplate is pure art (no OnClick
                -- script, no auto-toggle), so the click computes the
                -- desired state from the DB and the refresh re-syncs the
                -- widget from the DB; this is correct whether or not the
                -- engine toggles CheckButtons natively. Button:SetEnabled
                -- (inherited by CheckButton) works on Forever: unlearned
                -- rows keep the check visible but disabled (RefreshPortals);
                -- SetDestination still refuses a stray click as defense.
                local check = CreateFrame("CheckButton", nil, holder, "UICheckButtonTemplate")
                check:SetSize(24, 24)
                check:SetPoint("TOPLEFT", holder, "TOPLEFT", 232, -4)
                check:SetScript("OnClick", SafeClick(function()
                    ServicesMod.SetDestination(portal.code, not MuberDB.destinations[portal.code])
                end))

                local priceEdit = CreateNumericEditBox(holder, 40, ServicesMod.PortalPrice(portal.code),
                    "Leave empty to use the default price.",
                    function(self, text)
                        if text == nil or text == "" then
                            -- Empty box: back to the default price. This
                            -- is the one reset path (the Reset button is
                            -- gone); typing any amount saves it.
                            ServicesMod.ResetPrice(portal.code)
                            -- Resync the box to the effective price so the
                            -- grey state shows a number, not an empty box.
                            -- The refresh inside ResetPrice cannot do this:
                            -- its typing guard still sees the pre-commit
                            -- text and refuses to clobber it.
                            local price = UtilMod.FormatGold(ServicesMod.PortalPrice(portal.code))
                            self:SetText(price)
                            self.lastText = price
                        elseif ServicesMod.SetPrice(portal.code, text) then
                            self.lastText = text
                        end
                    end)
                priceEdit:SetPoint("TOPLEFT", holder, "TOPLEFT", 266, -4)

                local gLabel = CreateLabel(holder, "g", 310, -6, 12, "GameFontHighlight")
                gLabel:ClearAllPoints()
                gLabel:SetPoint("LEFT", priceEdit, "RIGHT", 4, 0)
                -- The gold "g" tints with the shared gold triple: it sits
                -- next to a gold amount and must never render white.
                gLabel:SetTextColor(ThemeMod.Gold()[1], ThemeMod.Gold()[2], ThemeMod.Gold()[3])
                local defaultLabel = CreateLabel(holder, "default", 324, -6, 50, "GameFontDisable")
                defaultLabel:ClearAllPoints()
                defaultLabel:SetPoint("LEFT", gLabel, "RIGHT", 4, 0)
                local dim = ThemeMod.DimRGB()
                defaultLabel:SetTextColor(dim[1], dim[2], dim[3])
                -- The FREE marker takes the "g" suffix's place (right of
                -- the box) when the effective price reads free; the box
                -- stays editable, so the price can change back.
                local freeLabel = CreateLabel(holder, ThemeMod.PositiveCode() .. "FREE|r", 266, -6, 50, "GameFontHighlight")
                freeLabel:ClearAllPoints()
                freeLabel:SetPoint("LEFT", priceEdit, "RIGHT", 4, 0)
                freeLabel:Hide()

                self.portalRows[#self.portalRows + 1] = {
                    portal = portal, holder = holder, icon = icon, nameLabel = nameLabel,
                    unlearnedLabel = unlearnedLabel,
                    check = check, priceEdit = priceEdit, gLabel = gLabel, defaultLabel = defaultLabel,
                    freeLabel = freeLabel,
                }
            end
        end

        -- The free/default line (the -553 band), ONE row, entirely in
        -- the left column: the default price block first - coin +
        -- label + box + "g" - then the free-portals check with its
        -- label. Enter or focus loss commits; a portal with its own
        -- price ignores the default. The coin fronts the block, the
        -- label and the "g" sit level on the line. pushed the
        -- band down 8px with the roomier portal rows, and again with the
        -- taller headers in the gap round.
        -- The coin harmonizes with every other tab icon at 24px and puts the
        -- label on the city-name x (48): the 24px coin at x=14 ends at 38, a
        -- 10px gap lands the label on 48, exactly the portal-row
        -- icon-to-city-name spacing. The price block's text shifts left with
        -- it so the whole row keeps its gaps.
        self.defaultPriceCoin = portals:CreateTexture(nil, "ARTWORK")
        self.defaultPriceCoin:SetSize(24, 24)
        self.defaultPriceCoin:SetPoint("TOPLEFT", portals, "TOPLEFT", 14, modern and -560 or -553)
        self.defaultPriceCoin:SetTexture(ConstantsMod.CoinIcon)
        -- GameFontHighlight, not GameFontNormal: the Normal font
        -- object's client default color is gold, and this label is
        -- plain body text (Modern recolors it anyway).
        self.defaultPriceLabel = CreateLabel(portals, "Default price", 48, -558, 90, "GameFontHighlight")
        -- Midpoint-centered on the coin icon: a LEFT anchor takes the
        -- label's vertical center from the icon's, no font offset.
        self.defaultPriceLabel:ClearAllPoints()
        self.defaultPriceLabel:SetPoint("LEFT", self.defaultPriceCoin, "RIGHT", 10, 0)
        self.defaultPriceEdit = CreateNumericEditBox(portals, 40, MuberDB.defaultPrice,
            "Enter the default advertised price in gold, up to two decimals. 0 means free. A portal with its own price ignores the default.",
            function(self, text)
                if ServicesMod.SetPrice(nil, text) then self.lastText = text end
            end)
        self.defaultPriceEdit:SetPoint("TOPLEFT", portals, "TOPLEFT", 142, modern and -560 or -553)
        self.defaultPriceGLabel = CreateLabel(portals, "g", 186, -558, 12, "GameFontHighlight")
        self.defaultPriceGLabel:ClearAllPoints()
        self.defaultPriceGLabel:SetPoint("LEFT", self.defaultPriceEdit, "RIGHT", 4, 0)
        self.defaultPriceGLabel:SetTextColor(ThemeMod.Gold()[1], ThemeMod.Gold()[2], ThemeMod.Gold()[3])
        -- A 0 default replaces the "g" with a green FREE, same as the
        -- portal and Muber Eats rows; RefreshPortals swaps the two.
        self.defaultFreeLabel = CreateLabel(portals, ThemeMod.PositiveCode() .. "FREE|r", 186, -558, 50, "GameFontHighlight")
        self.defaultFreeLabel:ClearAllPoints()
        self.defaultFreeLabel:SetPoint("LEFT", self.defaultPriceEdit, "RIGHT", 4, 0)
        self.defaultFreeLabel:Hide()

        self.freeCheck = CreateFrame("CheckButton", nil, portals, "UICheckButtonTemplate")
        self.freeCheck:SetSize(24, 24)
        self.freeCheck:SetPoint("TOPLEFT", portals, "TOPLEFT", 244, modern and -560 or -553)
        self.freeCheck:SetScript("OnClick", SafeClick(function()
            ServicesMod.SetFree(not MuberDB.free)
        end))
        SetControlTooltip(self.freeCheck, "List every enabled portal at 0 gold. Unchecking restores your saved prices.")
        -- Anchor the label LEFT to the checkbox's RIGHT edge so
        -- its vertical center matches the 24px checkbox.
        self.freePortalsLabel = CreateLabel(portals, "Free portals (all prices 0)", 228, -551, 240, "GameFontHighlight")
        self.freePortalsLabel:ClearAllPoints()
        self.freePortalsLabel:SetPoint("LEFT", self.freeCheck, "RIGHT", 4, 0)

        -- The column divider: a vertical hairline between the portal
        -- rows and the Muber Eats column. It spans the portal rows and
        -- stops above the free/default line (-553), so that line and
        -- the note row below run undivided, full width.
        local divider = portals:CreateTexture(nil, "ARTWORK")
        divider:SetSize(1, 104)
        divider:SetPoint("TOPLEFT", portals, "TOPLEFT", 620, -445)
        local hairline = ThemeMod.Hairline()
        divider:SetColorTexture(hairline[1], hairline[2], hairline[3], hairline[4])
        self.columnDivider = divider

        -- Muber Eats. The driver optionally offers conjured food
        -- and water with the portal service; each row is an offer check
        -- plus a price box. 0 means free, and while the offer stands and
        -- its price reads free a green FREE marker takes the "g" suffix's
        -- place, so the free state never hides behind an unexplained zero.
        -- The rows always show: the check is the only
        -- way to offer, and unchecking withdraws the offer but keeps the
        -- price string for the next check. The beacon tail carries the
        -- offers (Beacons.BuildBeacon); riders request them per booking
        -- on the Find tab.
        -- The block is the right column beside the portal rows: the
        -- label heads it in the header band (level with the Portal /
        -- Offer / Price headers), the rows keep the
        -- <icon> <name> <check> <price box> <g|FREE> order. The
        -- icon-to-label gap matches the portals column's 10px (the 24px
        -- icon at x=634 ends at 658, the w44 name starts at 668 and ends
        -- at 712, the check follows at 716). The food row aligns with the
        -- first portal row (top -445); the water row sits one 34px pitch
        -- below.
        self.muberEatsLabel = AddHeader(portals, "Muber Eats", 634, -422, 120)
        self.eatsHeaders = {
            AddHeader(portals, "Offer", 716, -422, 44),
            AddHeader(portals, "Price", 762, -422, 52),
        }

        self.foodIcon = portals:CreateTexture(nil, "ARTWORK")
        self.foodIcon:SetSize(24, 24)
        self.foodIcon:SetPoint("TOPLEFT", portals, "TOPLEFT", 634, -445)
        self.foodIcon:SetTexture(ConstantsMod.MuberEatsIcons.Food)
        self.foodLabel = CreateLabel(portals, "Food", 668, -451, 44, "GameFontHighlight")
        self.foodLabel:ClearAllPoints()
        self.foodLabel:SetPoint("LEFT", self.foodIcon, "RIGHT", 10, 0)
        self.offerFoodCheck = CreateFrame("CheckButton", nil, portals, "UICheckButtonTemplate")
        self.offerFoodCheck:SetSize(24, 24)
        self.offerFoodCheck:SetPoint("TOPLEFT", portals, "TOPLEFT", 716, -445)
        self.offerFoodCheck:SetScript("OnClick", SafeClick(function()
            ServicesMod.SetMuberEats("food", not MuberDB.offerFood)
        end))
        SetControlTooltip(self.offerFoodCheck, "Offer conjured food with your portals. 0 means free. An empty price box uses the Muber Eats default price.")
        self.foodEdit = CreateNumericEditBox(portals, 40, MuberDB.foodPrice,
            "Enter the food price in gold, up to two decimals. 0 means free. Leave empty to use the Muber Eats default price.",
            function(self, text)
                if ServicesMod.SetMuberEatsPrice("food", text) then self.lastText = text end
            end)
        self.foodEdit:SetPoint("TOPLEFT", portals, "TOPLEFT", 762, -445)
        self.foodGLabel = CreateLabel(portals, "g", 790, -449, 12, "GameFontHighlight")
        self.foodGLabel:ClearAllPoints()
        self.foodGLabel:SetPoint("LEFT", self.foodEdit, "RIGHT", 4, 0)
        self.foodGLabel:SetTextColor(ThemeMod.Gold()[1], ThemeMod.Gold()[2], ThemeMod.Gold()[3])
        -- The green FREE marker sits in the "g" suffix's place; the
        -- Refresh swaps the two while a free offer stands. Hidden at
        -- build like the portal rows' free labels.
        self.foodFreeLabel = CreateLabel(portals, ThemeMod.PositiveCode() .. "FREE|r", 790, -449, 50, "GameFontHighlight")
        self.foodFreeLabel:ClearAllPoints()
        self.foodFreeLabel:SetPoint("LEFT", self.foodEdit, "RIGHT", 4, 0)
        self.foodFreeLabel:Hide()

        self.waterIcon = portals:CreateTexture(nil, "ARTWORK")
        self.waterIcon:SetSize(24, 24)
        self.waterIcon:SetPoint("TOPLEFT", portals, "TOPLEFT", 634, -479)
        self.waterIcon:SetTexture(ConstantsMod.MuberEatsIcons.Water)
        self.waterLabel = CreateLabel(portals, "Water", 668, -485, 44, "GameFontHighlight")
        self.waterLabel:ClearAllPoints()
        self.waterLabel:SetPoint("LEFT", self.waterIcon, "RIGHT", 10, 0)
        self.offerWaterCheck = CreateFrame("CheckButton", nil, portals, "UICheckButtonTemplate")
        self.offerWaterCheck:SetSize(24, 24)
        self.offerWaterCheck:SetPoint("TOPLEFT", portals, "TOPLEFT", 716, -479)
        self.offerWaterCheck:SetScript("OnClick", SafeClick(function()
            ServicesMod.SetMuberEats("water", not MuberDB.offerWater)
        end))
        SetControlTooltip(self.offerWaterCheck, "Offer conjured water with your portals. 0 means free. An empty price box uses the Muber Eats default price.")
        self.waterEdit = CreateNumericEditBox(portals, 40, MuberDB.waterPrice,
            "Enter the water price in gold, up to two decimals. 0 means free. Leave empty to use the Muber Eats default price.",
            function(self, text)
                if ServicesMod.SetMuberEatsPrice("water", text) then self.lastText = text end
            end)
        self.waterEdit:SetPoint("TOPLEFT", portals, "TOPLEFT", 762, -479)
        self.waterGLabel = CreateLabel(portals, "g", 790, -483, 12, "GameFontHighlight")
        self.waterGLabel:ClearAllPoints()
        self.waterGLabel:SetPoint("LEFT", self.waterEdit, "RIGHT", 4, 0)
        self.waterGLabel:SetTextColor(ThemeMod.Gold()[1], ThemeMod.Gold()[2], ThemeMod.Gold()[3])
        self.waterFreeLabel = CreateLabel(portals, ThemeMod.PositiveCode() .. "FREE|r", 790, -483, 50, "GameFontHighlight")
        self.waterFreeLabel:ClearAllPoints()
        self.waterFreeLabel:SetPoint("LEFT", self.waterEdit, "RIGHT", 4, 0)
        self.waterFreeLabel:Hide()

        -- The Muber Eats default/free line, mirroring the portal
        -- free/default line on the same -507 band but in the right
        -- column: coin + label + box + "g" first, then the free check.
        -- An empty Food/Water box falls back to this default; checking
        -- the free switch sets the field to 0 (and sends it) and
        -- unchecking restores the previous default.
        self.eatsDefaultCoin = portals:CreateTexture(nil, "ARTWORK")
        self.eatsDefaultCoin:SetSize(24, 24)
        self.eatsDefaultCoin:SetPoint("TOPLEFT", portals, "TOPLEFT", 634, -507)
        self.eatsDefaultCoin:SetTexture(ConstantsMod.CoinIcon)
        -- GameFontHighlight, not GameFontNormal (gold by default):
        -- plain body text, like the portal column's label.
        self.eatsDefaultLabel = CreateLabel(portals, "Default price", 668, -558, 90, "GameFontHighlight")
        self.eatsDefaultLabel:ClearAllPoints()
        self.eatsDefaultLabel:SetPoint("LEFT", self.eatsDefaultCoin, "RIGHT", 10, 0)
        self.eatsDefaultEdit = CreateNumericEditBox(portals, 40, MuberDB.eatsDefaultPrice,
            "Enter the default Muber Eats price in gold, up to two decimals. 0 means free. A food or water price box with its own price ignores the default; an empty box uses it.",
            function(self, text)
                if ServicesMod.SetEatsDefaultPrice(text) then self.lastText = text end
            end)
        self.eatsDefaultEdit:SetPoint("TOPLEFT", portals, "TOPLEFT", 762, -507)
        self.eatsDefaultGLabel = CreateLabel(portals, "g", 790, -558, 12, "GameFontHighlight")
        self.eatsDefaultGLabel:ClearAllPoints()
        self.eatsDefaultGLabel:SetPoint("LEFT", self.eatsDefaultEdit, "RIGHT", 4, 0)
        self.eatsDefaultGLabel:SetTextColor(ThemeMod.Gold()[1], ThemeMod.Gold()[2], ThemeMod.Gold()[3])
        self.eatsDefaultFreeLabel = CreateLabel(portals, ThemeMod.PositiveCode() .. "FREE|r", 790, -558, 50, "GameFontHighlight")
        self.eatsDefaultFreeLabel:ClearAllPoints()
        self.eatsDefaultFreeLabel:SetPoint("LEFT", self.eatsDefaultEdit, "RIGHT", 4, 0)
        self.eatsDefaultFreeLabel:Hide()

        self.eatsFreeCheck = CreateFrame("CheckButton", nil, portals, "UICheckButtonTemplate")
        self.eatsFreeCheck:SetSize(24, 24)
        self.eatsFreeCheck:SetPoint("TOPLEFT", portals, "TOPLEFT", 864, -507)
        self.eatsFreeCheck:SetScript("OnClick", SafeClick(function()
            ServicesMod.SetEatsFree(not MuberDB.eatsFree)
        end))
        SetControlTooltip(self.eatsFreeCheck, "List every offered Muber Eats at 0 gold. Unchecking restores your saved default price.")
        self.eatsFreeLabel = CreateLabel(portals, "Free Muber Eats (all prices 0)", 832, -551, 220, "GameFontHighlight")
        self.eatsFreeLabel:ClearAllPoints()
        self.eatsFreeLabel:SetPoint("LEFT", self.eatsFreeCheck, "RIGHT", 4, 0)

        -- The single global driver note. The note row harmonizes with the
        -- rest of the tab: the 24px icon on the left margin at x=14
        -- (aligned with the coin and the portal icons), the label on the
        -- city-name x (48) with the portals column's 10px icon-to-label
        -- gap, and the box right of the label, sized to the 48-char wire
        -- cap with buffer instead of stretching across the tab (a
        -- full-width field for a 48-character note read as empty space).
        -- The row rises 4px with the smaller icons to hold the coin's
        -- 4px clearance. The note cap (NoteMaxChars) rides with
        -- SetMaxLetters and Services.SetNote is the writer of record. The
        -- note rides the beacon's field 10 and shows in the Find tab for
        -- the selected listing.
        self.noteIcon = portals:CreateTexture(nil, "ARTWORK")
        self.noteIcon:SetSize(24, 24)
        self.noteIcon:SetPoint("TOPLEFT", portals, "TOPLEFT", 14, modern and -588 or -581)
        self.noteIcon:SetTexture(ConstantsMod.NoteIcon)
        self.noteEdit = CreateTextEditBox(portals, 360, MuberDB.note,
            "A note riders see when they select your listing (max 48 characters). Leave it empty for no note.",
            function(self, text)
                if ServicesMod.SetNote(text) then self.lastText = text end
            end)
        self.noteEdit:SetPoint("TOPLEFT", portals, "TOPLEFT", 132, modern and -588 or -581)
        -- The label sits left of the box on the city-name x (48), vertically
        -- centred on the box: anchored LEFT to the box's left edge (its
        -- midpoint) and offset back by the box x minus 48 (132-48=84).
        -- GameFontHighlight, not GameFontNormal (gold by default):
        -- plain body text beside the note box.
        self.noteLabel = CreateLabel(portals, "Driver note", 0, 0, 80, "GameFontHighlight")
        self.noteLabel:ClearAllPoints()
        self.noteLabel:SetPoint("LEFT", self.noteEdit, "LEFT", -84, 0)

        -- Inbound requests get their own titled section in the band
        -- under the header band, above the offer form: requests are
        -- time-sensitive, so a driver answers them without scrolling
        -- past the whole form. The scroll viewport is the former
        -- twelve-row extent (12 * REQUEST_ROW_PITCH) starting at -84,
        -- so the offer form below keeps the 6px gaps it had above the
        -- old requests band; rows beyond the viewport scroll into view
        -- (RefreshPortals sizes the scroll child to the entry count).
        local separator = portals:CreateTexture(nil, "ARTWORK")
        separator:SetSize(PORTAL_LIST_WIDTH, 1)
        separator:SetPoint("TOPLEFT", portals, "TOPLEFT", 12, -56)
        local hairline = ThemeMod.Hairline()
        separator:SetColorTexture(hairline[1], hairline[2], hairline[3], hairline[4])
        self.requestSeparator = separator
        self.requestsTitle = CreateLabel(portals, "Requests (0)", 12, -62, 300, "GameFontNormal")
        local requestScroll = CreateFrame("ScrollFrame", nil, portals, "UIPanelScrollFrameTemplate")
        requestScroll:SetSize(PORTAL_LIST_WIDTH, 12 * REQUEST_ROW_PITCH)
        requestScroll:SetPoint("TOPLEFT", portals, "TOPLEFT", 12, -84)
        requestScroll:EnableMouseWheel(true)
        local requestScrollChild = CreateFrame("Frame", nil, requestScroll)
        requestScroll:SetScrollChild(requestScrollChild)
        requestScrollChild:SetSize(PORTAL_LIST_WIDTH, REQUEST_ROW_PITCH)
        self.requestScroll = requestScroll
        self.requestScrollChild = requestScrollChild
        -- Rows are children of the scroll child and are created on
        -- demand by RefreshPortals, so the band covers any count.
        self.requestRows = {}
        self.requestSectionHeaders = {}
        if modern then
            -- One raised card covering the whole offer form: 12px
            -- above the header top (-422) so the headings, their
            -- divider (-438) and the first icon row (holder top
            -- -445, icon top -449) sit inside it, and ending at
            -- -616, 4px below the Driver note row (top -588, 24px
            -- tall) and 4px above the content bottom, so the card
            -- never clamps to the window edge. The vertical column
            -- divider inside still separates the portal and Muber
            -- Eats columns. Request rows keep their SurfaceRaised
            -- row fills instead of a card, whose height would have
            -- to track the visible request count.
            -- The card is inset 8px left and 4px right of the
            -- content (8..1244 of 1248): the portal icons sit at
            -- x 14, clear of the border, and the header divider and
            -- row holders end at 1240, inside the card's right
            -- edge instead of crossing it.
            self.offerCard = WidgetsMod.CreateBoxedPanel(portals, 8, -410, 1236, 206, nil)
        end
    end
end

function UI:RefreshPortals()
    -- Show is protected; Hide is not. RefreshPortals runs outside
    -- combat via UI:Refresh, but direct callers may run it locked,
    -- so shows defer through this helper and the next refresh
    -- re-applies them.
    local function ShowWhenFree(frame)
        if UtilMod.CanMutateUI() then frame:Show() end
    end
    local learned = #ServicesMod.EnabledPortals()
    -- The state line carries what the beacon advertises: the count of
    -- enabled portals, in the header band where a driver glances first.
    local count = learned > 0 and (" (" .. learned .. (learned == 1 and " portal)" or " portals)")) or ""
    if MuberDB.online and ServicesMod.RunePaused() then
        -- Intent is on but the guard paused at zero; outranks OFFERING.
        self.portalStateLabel:SetText("Portal Service: " .. ThemeMod.WarningCode() .. "PAUSED - no Rune of Portals|r")
    elseif MuberDB.online then
        self.portalStateLabel:SetText("Portal Service: " .. ThemeMod.PositiveCode() .. "OFFERING|r" .. count)
    elseif learned == 0 then
        self.portalStateLabel:SetText("Portal Service: " .. ThemeMod.WarningCode() .. "NOT OFFERING|r (check a learned portal below)")
    else
        self.portalStateLabel:SetText("Portal Service: " .. ThemeMod.NegativeCode() .. "NOT OFFERING|r" .. count)
    end
    self.onlineButton:SetText(MuberDB.online and "Stop offering" or "Start offering")
    -- Disable the button when there is nothing to offer:
    -- the native disabled grey-out is the only disabled
    -- cue; the extra SetAlpha dimming is gone. SetEnabled is lockdown-
    -- sensitive (AGENTS.md rule 6), so it applies only outside combat and the
    -- next refresh re-applies it. The OnClick guard is the defense either way.
    local canOffer = MuberDB.online or learned > 0
    if UtilMod.CanMutateUI() then self.onlineButton:SetEnabled(canOffer) end

    -- The Rune of Portals count in the header: bag count between the item's
    -- own icon and its name label, both read guarded (RuneInfo). A failed
    -- read shows 0 with no icon. The count tiers by how many runes the bag
    -- holds: the dusty-rose disconnect red (cc7777) at zero, so an
    -- empty bag stands out without another word; the shared gold at 1-3;
    -- white at 4+. Text and texture updates on the tab's own
    -- widgets, the same surface the portal rows already refresh on.
    local runeCount, runeIcon = RuneInfo()
    self.runeCountLabel:SetText(tostring(runeCount))
    if runeCount > 3 then
        local countColor = AppearanceMod.IsModern() and ThemeMod.TextPrimary() or { 1, 1, 1 }
        self.runeCountLabel:SetTextColor(countColor[1], countColor[2], countColor[3])
    elseif runeCount > 0 then
        self.runeCountLabel:SetTextColor(
            ThemeMod.Gold()[1], ThemeMod.Gold()[2], ThemeMod.Gold()[3])
    else
        local negative = ThemeMod.NegativeRGB()
        self.runeCountLabel:SetTextColor(negative[1], negative[2], negative[3])
    end
    if runeIcon ~= nil then
        self.runeIcon:SetTexture(runeIcon)
        -- Show is protected; Hide is not, so only the show defers.
        ShowWhenFree(self.runeIcon)
    else
        self.runeIcon:Hide()
    end

    for _, entry in ipairs(self.portalRows) do
        local portal = entry.portal
        local isLearned = ServicesMod.IsPortalLearned(portal)
        if isLearned == false then
            -- Grey name plus the separate "(unlearned)" marker; no price box.
            -- The check is disabled below and SetDestination refuses a
            -- stray click as defense. The name label carries the hover
            -- explanation.
            entry.nameLabel:SetText(ThemeMod.DimCode()  .. portal.name .. "|r")
            ShowWhenFree(entry.unlearnedLabel)
            entry.priceEdit:Hide()
            entry.gLabel:Hide()
            entry.defaultLabel:Hide()
            entry.freeLabel:Hide()
        else
            -- One learned branch: a free effective price (free mode, an
            -- own 0, or a 0 default) swaps the "g" suffix for the green
            -- FREE marker, and the number never dims. The box stays
            -- editable either way, so a free price can change back.
            entry.nameLabel:SetText(portal.name)
            entry.unlearnedLabel:Hide()
            ShowWhenFree(entry.priceEdit)
            -- Prefill the effective price, but never clobber text the player
            -- is typing (a network refresh must not eat an in-progress edit):
            -- only resync when the box still holds the last synced text.
            if entry.priceEdit.lastText == nil or entry.priceEdit:GetText() == entry.priceEdit.lastText then
                local price = UtilMod.FormatGold(ServicesMod.PortalPrice(portal.code))
                entry.priceEdit:SetText(price)
                entry.priceEdit.lastText = price
            end
            if UtilMod.MuberEatsIsFree(ServicesMod.PortalPrice(portal.code)) then
                entry.priceEdit:SetTextColor(1, 1, 1)
                entry.defaultLabel:Hide()
                entry.gLabel:Hide()
                ShowWhenFree(entry.freeLabel)
            elseif MuberDB.prices[portal.code] == nil then
                -- Default state: grey number plus the grey "default" label.
                entry.priceEdit:SetTextColor(ThemeMod.DimRGB()[1], ThemeMod.DimRGB()[2], ThemeMod.DimRGB()[3])
                entry.defaultLabel:SetText("default")
                ShowWhenFree(entry.defaultLabel)
                ShowWhenFree(entry.gLabel)
                entry.freeLabel:Hide()
            else
                -- Own price: white number.
                entry.priceEdit:SetTextColor(1, 1, 1)
                entry.defaultLabel:Hide()
                ShowWhenFree(entry.gLabel)
                entry.freeLabel:Hide()
            end
        end
        entry.check:SetChecked(not not MuberDB.destinations[portal.code])
        -- Unlearned rows keep the check visible but disabled: the native
        -- grey-out states it better than a hole in the row, and Button
        --SetEnabled (which CheckButton inherits) works on Forever. The
        -- disabled check cannot be clicked in-game; SetDestination still
        -- refuses a stray script call as defense. Show is plain widget
        -- state and always applies; SetEnabled is lockdown-sensitive,
        -- so it applies only outside combat and the next refresh
        -- re-applies it, matching the onlineButton gate below.
        ShowWhenFree(entry.check)
        if UtilMod.CanMutateUI() then entry.check:SetEnabled(isLearned ~= false) end
        SetControlTooltip(entry.check, PortalTooltip(portal, isLearned))
        -- The name label carries the same explanation (it keeps the mouse).
        SetControlTooltip(entry.nameLabel, PortalTooltip(portal, isLearned))
    end

    self.freeCheck:SetChecked(not not MuberDB.free)

    -- The default-price box resyncs through the typing guard (the free
    -- check writes the field too), and a 0 default swaps the "g" for a
    -- green FREE, same as every other price row.
    if self.defaultPriceEdit.lastText == nil or self.defaultPriceEdit:GetText() == self.defaultPriceEdit.lastText then
        local price = UtilMod.FormatGold(MuberDB.defaultPrice)
        self.defaultPriceEdit:SetText(price)
        self.defaultPriceEdit.lastText = price
    end
    if UtilMod.MuberEatsIsFree(MuberDB.defaultPrice) then
        ShowWhenFree(self.defaultFreeLabel)
        self.defaultPriceGLabel:Hide()
    else
        self.defaultFreeLabel:Hide()
        ShowWhenFree(self.defaultPriceGLabel)
    end

    -- The Muber Eats offer checks mirror the DB (the same resync
    -- pattern as freeCheck and the portal checks). The price boxes keep the
    -- typing guard of the portal price boxes: a network refresh must never
    -- eat an in-progress edit, so resync only when the box still holds the
    -- last synced text.
    self.offerFoodCheck:SetChecked(not not MuberDB.offerFood)
    self.offerWaterCheck:SetChecked(not not MuberDB.offerWater)
    if self.foodEdit.lastText == nil or self.foodEdit:GetText() == self.foodEdit.lastText then
        self.foodEdit:SetText(MuberDB.foodPrice or "")
        self.foodEdit.lastText = MuberDB.foodPrice or ""
    end
    if self.waterEdit.lastText == nil or self.waterEdit:GetText() == self.waterEdit.lastText then
        self.waterEdit:SetText(MuberDB.waterPrice or "")
        self.waterEdit.lastText = MuberDB.waterPrice or ""
    end
    -- The green FREE marker mirrors the rider's free reading: it shows
    -- while the offer stands AND its effective price reads free (an own
    -- 0, an empty box over a 0 default, or free mode), taking the "g"
    -- suffix's place. The setters all Refresh, so checking and
    -- committing keep it in sync.
    if MuberDB.offerFood and UtilMod.MuberEatsIsFree(ServicesMod.EatsPrice("food")) then
        ShowWhenFree(self.foodFreeLabel)
        self.foodGLabel:Hide()
    else
        self.foodFreeLabel:Hide()
        ShowWhenFree(self.foodGLabel)
    end
    if MuberDB.offerWater and UtilMod.MuberEatsIsFree(ServicesMod.EatsPrice("water")) then
        ShowWhenFree(self.waterFreeLabel)
        self.waterGLabel:Hide()
    else
        self.waterFreeLabel:Hide()
        ShowWhenFree(self.waterGLabel)
    end
    -- The eats default line mirrors the portal default line: the box
    -- resyncs through the typing guard and a 0 default swaps the "g"
    -- for FREE.
    self.eatsFreeCheck:SetChecked(not not MuberDB.eatsFree)
    if self.eatsDefaultEdit.lastText == nil or self.eatsDefaultEdit:GetText() == self.eatsDefaultEdit.lastText then
        local price = UtilMod.FormatGold(MuberDB.eatsDefaultPrice)
        self.eatsDefaultEdit:SetText(price)
        self.eatsDefaultEdit.lastText = price
    end
    if UtilMod.MuberEatsIsFree(MuberDB.eatsDefaultPrice) then
        ShowWhenFree(self.eatsDefaultFreeLabel)
        self.eatsDefaultGLabel:Hide()
    else
        self.eatsDefaultFreeLabel:Hide()
        ShowWhenFree(self.eatsDefaultGLabel)
    end
    -- The note box carries the same typing guard: a beacon-driven
    -- refresh resyncs an untouched box, never an in-progress edit.
    if self.noteEdit.lastText == nil or self.noteEdit:GetText() == self.noteEdit.lastText then
        self.noteEdit:SetText(MuberDB.note or "")
        self.noteEdit.lastText = MuberDB.note or ""
    end

    -- Requests section: title carries the pending count; rows keep the
    -- per-refresh wiring of the click handlers (no stale row index).
    -- Accepted lines come first, grouped by destination (one line per
    -- rider, so price and eats stay per rider), then pending requests:
    -- an accepted cast must stay visible even when the pending pool
    -- fills. The band scrolls, so every line is reachable.
    local pending = ServicesMod.PendingIncoming()
    local pendingCount = #pending
    local entries = {}
    local groups, groupOrder = {}, {}
    for _, request in ipairs(ServicesMod.ActiveIncoming()) do
        local group = groups[request.portalCode]
        if not group then
            group = {}
            groups[request.portalCode] = group
            groupOrder[#groupOrder + 1] = request.portalCode
        end
        group[#group + 1] = request
    end
    for _, code in ipairs(groupOrder) do
        for _, request in ipairs(groups[code]) do
            entries[#entries + 1] = { accepted = true, request = request }
        end
    end
    for _, request in ipairs(pending) do
        entries[#entries + 1] = { accepted = false, request = request }
    end
    self.requestsTitle:SetText("Requests (" .. pendingCount .. ")")

    -- One line shape for pending and accepted rides: rider, destination,
    -- portal price, each booked Muber Eats with its price, and the
    -- total. Accepted lines price from the acceptance snapshot (the
    -- amount whispered on accept); pending lines price from the
    -- request-time quote, and only records with neither fall back to
    -- the driver's current eats prices.
    local function RequestLineText(request, accepted)
        local portal = ConstantsMod.PortalByCode[request.portalCode]
        local snapshotted = type(request.acceptedTotal) == "number"
        local function eatsPriceFor(kind)
            if snapshotted and type(request.acceptedEatsPrices) == "table" and
                type(request.acceptedEatsPrices[kind]) == "number" then
                return request.acceptedEatsPrices[kind]
            end
            -- A pending row prices from the request-time quote when one
            -- rides on the record; only records without a quote fall
            -- back to the driver's current eats prices.
            if type(request.quotedEatsPrices) == "table" and
                type(request.quotedEatsPrices[kind]) == "number" then
                return request.quotedEatsPrices[kind]
            end
            return ServicesMod.EatsPrice(kind)
        end
        -- A free portal price renders green FREE, not a golden 0g;
        -- a paid one keeps the shared gold.
        local priceText
        if UtilMod.MuberEatsIsFree(request.price or 0) then
            priceText = ThemeMod.PositiveCode() .. "FREE|r"
        else
            priceText = UtilMod.FormatGoldText(request.price or 0)
        end
        -- A request that carried a Muber Eats flag names each eat
        -- with its price, so the driver knows what to bring and what
        -- it earns. A free eats price renders green FREE like the
        -- portal price.
        local function eatsText(kind, label)
            local price = eatsPriceFor(kind)
            if UtilMod.MuberEatsIsFree(price) then
                return " + " .. label .. " " .. ThemeMod.PositiveCode() .. "FREE|r"
            end
            return " + " .. label .. " " .. UtilMod.FormatGoldText(tonumber(price))
        end
        local muberEatsNote = ""
        local total = snapshotted and request.acceptedTotal or (request.price or 0)
        if request.muberEats then
            if request.muberEats:find("F", 1, true) then
                muberEatsNote = muberEatsNote .. eatsText("food", "food")
                if not snapshotted then total = total + (tonumber(eatsPriceFor("food")) or 0) end
            end
            if request.muberEats:find("W", 1, true) then
                muberEatsNote = muberEatsNote .. eatsText("water", "water")
                if not snapshotted then total = total + (tonumber(eatsPriceFor("water")) or 0) end
            end
        end
        -- The total (portal plus requested eats) closes the row. A
        -- zero total renders green FREE like every other free price.
        local totalText
        if UtilMod.MuberEatsIsFree(total) then
            totalText = "  Total: " .. ThemeMod.PositiveCode() .. "FREE|r"
        else
            totalText = "  Total: " .. UtilMod.FormatGoldText(total)
        end
        -- Paid/Unpaid on accepted rows only, from paidAt: a free
        -- total never sets paidAt, so marking it Unpaid would be
        -- wrong, and pending rows have nothing to pay yet.
        local paymentText = ""
        if accepted and total > 0 then
            paymentText = request.paidAt
                and "  " .. ThemeMod.PositiveCode() .. "Paid|r"
                or "  " .. ThemeMod.NegativeCode() .. "Unpaid|r"
        end
        -- Mage blue on the rider name, like every other
        -- list name.
        return ThemeMod.MageCode() .. UtilMod.ShortName(request.rider) .. "|r  to " ..
            (portal and portal.name or request.portalCode) .. "  " ..
            priceText .. muberEatsNote .. totalText .. paymentText
    end

    -- Section headers pool (two groups at most), like the Find tab's
    -- zone headers: a gold label consuming one row pitch above each
    -- non-empty group, so the accepted and pending blocks read as
    -- groups instead of one run distinguished only by button shape.
    local function sectionHeader(index)
        local header = self.requestSectionHeaders[index]
        if not header then
            header = CreateLabel(self.requestScrollChild, "", 0, 0, PORTAL_LIST_WIDTH, "GameFontNormal")
            local gold = ThemeMod.Gold()
            header:SetTextColor(gold[1], gold[2], gold[3])
            self.requestSectionHeaders[index] = header
        end
        return header
    end
    local acceptedCount = 0
    for _, entry in ipairs(entries) do if entry.accepted then acceptedCount = acceptedCount + 1 end end
    local rowIndex, yOffset, headerIndex, currentAccepted = 0, 0, 0, nil
    for _, entry in ipairs(entries) do
        if entry.accepted ~= currentAccepted then
            currentAccepted = entry.accepted
            headerIndex = headerIndex + 1
            local header = sectionHeader(headerIndex)
            header:ClearAllPoints()
            header:SetPoint("TOPLEFT", self.requestScrollChild, "TOPLEFT", 0, -yOffset)
            header:SetText((entry.accepted and "Accepted (" or "Pending (") ..
                tostring(entry.accepted and acceptedCount or pendingCount) .. ")")
            header:Show()
            yOffset = yOffset + REQUEST_ROW_PITCH
        end
        rowIndex = rowIndex + 1
        local index = rowIndex
        local row = self.requestRows[index]
        if not row then
            row = CreateRequestRow(self.requestScrollChild, index)
            self.requestRows[index] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self.requestScrollChild, "TOPLEFT", 0, -yOffset)
        yOffset = yOffset + REQUEST_ROW_PITCH
        local request, item = entry.request, entry.request
        row.label:SetText(RequestLineText(request, entry.accepted))
        if type(row.label.GetStringWidth) == "function" then
            row.label:SetWidth(math.ceil(row.label:GetStringWidth()))
        end
        -- The name button hugs the name glyphs only, sized to the
        -- measured display name, so clicks on the destination, price
        -- or answer buttons never whisper. The rider is the packet
        -- sender, so it is the trusted whisper address.
        row.nameButton.whisperName = request.rider
        row.nameButton:ClearAllPoints()
        row.nameButton:SetPoint("LEFT", row.label, "LEFT", 0, 0)
        row.nameButton:SetSize(MeasureTextWidth(row.nameMeasure, UtilMod.ShortName(request.rider)), 22)
        if entry.accepted then
            row.accept:Hide()
            row.decline:Hide()
            row.cancel:SetScript("OnClick", SafeClick(function() ServicesMod.CancelIncomingRide(item) end))
            SetControlTooltip(row.cancel, "Cancel this accepted ride.")
            ShowWhenFree(row.cancel)
            row.complete:SetScript("OnClick", SafeClick(function() ServicesMod.CompleteIncomingRide(item) end))
            SetControlTooltip(row.complete, "Mark this accepted ride complete.")
            ShowWhenFree(row.complete)
        else
            row.cancel:Hide()
            row.complete:Hide()
            row.accept:SetScript("OnClick", SafeClick(function() ServicesMod.ReplyToRequest(item, true) end))
            row.decline:SetScript("OnClick", SafeClick(function() OpenDeclineMenu(row, item) end))
            SetControlTooltip(row.accept, "Accept this portal request and invite the requester to your party. Casting remains manual.")
            SetControlTooltip(row.decline, "Decline this portal request.")
            ShowWhenFree(row.accept)
            ShowWhenFree(row.decline)
        end
        ShowWhenFree(row)
    end
    for index = rowIndex + 1, #self.requestRows do
        self.requestRows[index].nameButton.whisperName = nil
        self.requestRows[index]:Hide()
    end
    for index = headerIndex + 1, #self.requestSectionHeaders do
        self.requestSectionHeaders[index]:Hide()
    end
    -- Size the scroll child to the used extent (headers plus rows) and
    -- clamp the offset so a shrunken list cannot leave the view
    -- scrolled past the last row.
    self.requestScrollChild:SetSize(PORTAL_LIST_WIDTH, math.max(yOffset, REQUEST_ROW_PITCH))
    local scrollRange = self.requestScroll:GetVerticalScrollRange()
    if self.requestScroll:GetVerticalScroll() > scrollRange then
        self.requestScroll:SetVerticalScroll(scrollRange)
    end
end
