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

-- Chain the Start offering button to the visible status text: the
-- gap is a fixed 8px from the measured text width, not from the
-- label's fixed 600px box, so a short status line pulls the button
-- in. The y offset of 0 midpoint-anchors the button to the 24px
-- status row, the same centering the other inline button/label
-- pairs in this tab use. plainText is the status line without color
-- codes; the 10px/char fallback prices the font when GetStringWidth
-- is unavailable.
local function AnchorOnlineButton(self, plainText)
    plainText = plainText or ""
    local function doAnchor()
        self.statusMeasure:SetText(plainText)
        local width
        if type(self.statusMeasure.GetStringWidth) == "function" then
            width = math.ceil(self.statusMeasure:GetStringWidth())
        else
            width = math.ceil(10 * #plainText)
        end
        self.onlineButton:ClearAllPoints()
        self.onlineButton:SetPoint("LEFT", self.portalStateLabel, "LEFT", 12 + width + 8, 0)
    end
    -- SetPoint is protected: refreshes that run locked defer the move
    -- to PLAYER_REGEN_ENABLED, the same queue the window uses.
    if UtilMod.CanMutateUI() then doAnchor() else UtilMod.AfterCombat("online-button-anchor", doAnchor) end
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
        -- 24px tall, the button's height, with the text centered
        -- vertically: the row spans -6..-30, the standard control row
        -- top, and the button midpoint-anchors to it, so the header
        -- band is one row, not two.
        self.portalStateLabel = CreateLabel(portals, "Portal Service: NOT OFFERING", 12, -6, 600, "GameFontNormal")
        self.portalStateLabel:SetHeight(24)
        if type(self.portalStateLabel.SetJustifyV) == "function" then self.portalStateLabel:SetJustifyV("MIDDLE") end
        self.portalStateLabel:SetWordWrap(false)
        -- Hidden measure for the plain status text, in the label's
        -- font. The coded label itself is not measured: the harness
        -- GetStringWidth counts color-code characters, the client's
        -- does not, so measuring the coded text would gap wider in
        -- tests than in game.
        self.statusMeasure = portals:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        self.statusMeasure:Hide()
        self.onlineButton = CreateButton(portals, "Start offering", 12, -6, 130, 24, function()
            -- With nothing learned and nothing selected
            -- there is nothing to offer, so starting is refused. Stopping
            -- stays available in every state. RefreshPortals disables and
            -- dims the button in that state; this guard covers a stray
            -- click or a stale enabled state during lockdown.
            if not MuberDB.online and #ServicesMod.EnabledPortals() == 0 then return end
            ServicesMod.SetOnline(not MuberDB.online)
        end, "Offer or stop offering portal services. Network presence is unaffected.", modern and true or nil)
        AnchorOnlineButton(self, "Portal Service: NOT OFFERING")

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
        self.runeCountLabel:SetPoint("TOPRIGHT", portals, "TOPRIGHT", -12, -6)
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
            AddHeader(portals, "Portal", 14, -424, 100),
            AddHeader(portals, "Offer", 244, -424, 44),
            AddHeader(portals, "Price", 288, -424, 52),
        }
        local portalHeaderDivider = portals:CreateTexture(nil, "ARTWORK")
        portalHeaderDivider:SetSize(PORTAL_LIST_WIDTH, 1)
        -- The divider sits 16px below the header top edge (4px of clearance
        -- under the taller GameFontNormal header box), and the first row
        -- starts 6px below the divider: the standard table gap.
        portalHeaderDivider:SetPoint("TOPLEFT", portals, "TOPLEFT", 12, -440)
        local hairline = ThemeMod.Hairline()
        portalHeaderDivider:SetColorTexture(hairline[1], hairline[2], hairline[3], hairline[4])
        self.portalHeaderDivider = portalHeaderDivider

        -- One row per own-faction portal (compacted like the old grid:
        -- no holes for the other faction).
        for _, portal in ipairs(ConstantsMod.Portals) do
            if portal.faction == UtilMod.Faction() then
                local index = #self.portalRows + 1
                local y = -447 - (index - 1) * PORTAL_ROW_PITCH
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

        -- The free/default line (the -555 band), ONE row, entirely in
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
        self.defaultPriceCoin:SetPoint("TOPLEFT", portals, "TOPLEFT", 14, modern and -562 or -555)
        self.defaultPriceCoin:SetTexture(ConstantsMod.CoinIcon)
        -- GameFontHighlight, not GameFontNormal: the Normal font
        -- object's client default color is gold, and this label is
        -- plain body text (Modern recolors it anyway).
        self.defaultPriceLabel = CreateLabel(portals, "Default price", 48, -560, 90, "GameFontHighlight")
        -- Midpoint-centered on the coin icon: a LEFT anchor takes the
        -- label's vertical center from the icon's, no font offset.
        self.defaultPriceLabel:ClearAllPoints()
        self.defaultPriceLabel:SetPoint("LEFT", self.defaultPriceCoin, "RIGHT", 10, 0)
        self.defaultPriceEdit = CreateNumericEditBox(portals, 40, MuberDB.defaultPrice,
            "Enter the default advertised price in gold, up to two decimals. 0 means free. A portal with its own price ignores the default.",
            function(self, text)
                if ServicesMod.SetPrice(nil, text) then self.lastText = text end
            end)
        self.defaultPriceEdit:SetPoint("TOPLEFT", portals, "TOPLEFT", 142, modern and -562 or -555)
        self.defaultPriceGLabel = CreateLabel(portals, "g", 186, -560, 12, "GameFontHighlight")
        self.defaultPriceGLabel:ClearAllPoints()
        self.defaultPriceGLabel:SetPoint("LEFT", self.defaultPriceEdit, "RIGHT", 4, 0)
        self.defaultPriceGLabel:SetTextColor(ThemeMod.Gold()[1], ThemeMod.Gold()[2], ThemeMod.Gold()[3])
        -- A 0 default replaces the "g" with a green FREE, same as the
        -- portal and Muber Eats rows; RefreshPortals swaps the two.
        self.defaultFreeLabel = CreateLabel(portals, ThemeMod.PositiveCode() .. "FREE|r", 186, -560, 50, "GameFontHighlight")
        self.defaultFreeLabel:ClearAllPoints()
        self.defaultFreeLabel:SetPoint("LEFT", self.defaultPriceEdit, "RIGHT", 4, 0)
        self.defaultFreeLabel:Hide()

        self.freeCheck = CreateFrame("CheckButton", nil, portals, "UICheckButtonTemplate")
        self.freeCheck:SetSize(24, 24)
        self.freeCheck:SetPoint("TOPLEFT", portals, "TOPLEFT", 244, modern and -562 or -555)
        self.freeCheck:SetScript("OnClick", SafeClick(function()
            ServicesMod.SetFree(not MuberDB.free)
        end))
        SetControlTooltip(self.freeCheck, "List every enabled portal at 0 gold. Unchecking restores your saved prices.")
        -- Anchor the label LEFT to the checkbox's RIGHT edge so
        -- its vertical center matches the 24px checkbox.
        self.freePortalsLabel = CreateLabel(portals, "Free portals (all prices 0)", 228, -553, 240, "GameFontHighlight")
        self.freePortalsLabel:ClearAllPoints()
        self.freePortalsLabel:SetPoint("LEFT", self.freeCheck, "RIGHT", 4, 0)

        -- The column divider: a vertical hairline between the portal
        -- rows and the Muber Eats column. It spans the portal rows and
        -- stops above the free/default line (-555), so that line and
        -- the note row below run undivided, full width.
        local divider = portals:CreateTexture(nil, "ARTWORK")
        divider:SetSize(1, 104)
        divider:SetPoint("TOPLEFT", portals, "TOPLEFT", 620, -447)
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
        -- first portal row (top -447); the water row sits one 34px pitch
        -- below.
        self.muberEatsLabel = AddHeader(portals, "Muber Eats", 634, -424, 120)
        self.eatsHeaders = {
            AddHeader(portals, "Offer", 716, -424, 44),
            AddHeader(portals, "Price", 762, -424, 52),
        }

        self.foodIcon = portals:CreateTexture(nil, "ARTWORK")
        self.foodIcon:SetSize(24, 24)
        self.foodIcon:SetPoint("TOPLEFT", portals, "TOPLEFT", 634, -447)
        self.foodIcon:SetTexture(ConstantsMod.MuberEatsIcons.Food)
        self.foodLabel = CreateLabel(portals, "Food", 668, -453, 44, "GameFontHighlight")
        self.foodLabel:ClearAllPoints()
        self.foodLabel:SetPoint("LEFT", self.foodIcon, "RIGHT", 10, 0)
        self.offerFoodCheck = CreateFrame("CheckButton", nil, portals, "UICheckButtonTemplate")
        self.offerFoodCheck:SetSize(24, 24)
        self.offerFoodCheck:SetPoint("TOPLEFT", portals, "TOPLEFT", 716, -447)
        self.offerFoodCheck:SetScript("OnClick", SafeClick(function()
            ServicesMod.SetMuberEats("food", not MuberDB.offerFood)
        end))
        SetControlTooltip(self.offerFoodCheck, "Offer conjured food with your portals. 0 means free. An empty price box uses the Muber Eats default price.")
        self.foodEdit = CreateNumericEditBox(portals, 40, MuberDB.foodPrice,
            "Enter the food price in gold, up to two decimals. 0 means free. Leave empty to use the Muber Eats default price.",
            function(self, text)
                if ServicesMod.SetMuberEatsPrice("food", text) then self.lastText = text end
            end)
        self.foodEdit:SetPoint("TOPLEFT", portals, "TOPLEFT", 762, -447)
        self.foodGLabel = CreateLabel(portals, "g", 790, -451, 12, "GameFontHighlight")
        self.foodGLabel:ClearAllPoints()
        self.foodGLabel:SetPoint("LEFT", self.foodEdit, "RIGHT", 4, 0)
        self.foodGLabel:SetTextColor(ThemeMod.Gold()[1], ThemeMod.Gold()[2], ThemeMod.Gold()[3])
        -- The green FREE marker sits in the "g" suffix's place; the
        -- Refresh swaps the two while a free offer stands. Hidden at
        -- build like the portal rows' free labels.
        self.foodFreeLabel = CreateLabel(portals, ThemeMod.PositiveCode() .. "FREE|r", 790, -451, 50, "GameFontHighlight")
        self.foodFreeLabel:ClearAllPoints()
        self.foodFreeLabel:SetPoint("LEFT", self.foodEdit, "RIGHT", 4, 0)
        self.foodFreeLabel:Hide()

        self.waterIcon = portals:CreateTexture(nil, "ARTWORK")
        self.waterIcon:SetSize(24, 24)
        self.waterIcon:SetPoint("TOPLEFT", portals, "TOPLEFT", 634, -481)
        self.waterIcon:SetTexture(ConstantsMod.MuberEatsIcons.Water)
        self.waterLabel = CreateLabel(portals, "Water", 668, -487, 44, "GameFontHighlight")
        self.waterLabel:ClearAllPoints()
        self.waterLabel:SetPoint("LEFT", self.waterIcon, "RIGHT", 10, 0)
        self.offerWaterCheck = CreateFrame("CheckButton", nil, portals, "UICheckButtonTemplate")
        self.offerWaterCheck:SetSize(24, 24)
        self.offerWaterCheck:SetPoint("TOPLEFT", portals, "TOPLEFT", 716, -481)
        self.offerWaterCheck:SetScript("OnClick", SafeClick(function()
            ServicesMod.SetMuberEats("water", not MuberDB.offerWater)
        end))
        SetControlTooltip(self.offerWaterCheck, "Offer conjured water with your portals. 0 means free. An empty price box uses the Muber Eats default price.")
        self.waterEdit = CreateNumericEditBox(portals, 40, MuberDB.waterPrice,
            "Enter the water price in gold, up to two decimals. 0 means free. Leave empty to use the Muber Eats default price.",
            function(self, text)
                if ServicesMod.SetMuberEatsPrice("water", text) then self.lastText = text end
            end)
        self.waterEdit:SetPoint("TOPLEFT", portals, "TOPLEFT", 762, -481)
        self.waterGLabel = CreateLabel(portals, "g", 790, -485, 12, "GameFontHighlight")
        self.waterGLabel:ClearAllPoints()
        self.waterGLabel:SetPoint("LEFT", self.waterEdit, "RIGHT", 4, 0)
        self.waterGLabel:SetTextColor(ThemeMod.Gold()[1], ThemeMod.Gold()[2], ThemeMod.Gold()[3])
        self.waterFreeLabel = CreateLabel(portals, ThemeMod.PositiveCode() .. "FREE|r", 790, -485, 50, "GameFontHighlight")
        self.waterFreeLabel:ClearAllPoints()
        self.waterFreeLabel:SetPoint("LEFT", self.waterEdit, "RIGHT", 4, 0)
        self.waterFreeLabel:Hide()

        -- The Muber Eats default/free line, mirroring the portal
        -- free/default line on the same -509 band but in the right
        -- column: coin + label + box + "g" first, then the free check.
        -- An empty Food/Water box falls back to this default; checking
        -- the free switch sets the field to 0 (and sends it) and
        -- unchecking restores the previous default.
        self.eatsDefaultCoin = portals:CreateTexture(nil, "ARTWORK")
        self.eatsDefaultCoin:SetSize(24, 24)
        self.eatsDefaultCoin:SetPoint("TOPLEFT", portals, "TOPLEFT", 634, -509)
        self.eatsDefaultCoin:SetTexture(ConstantsMod.CoinIcon)
        -- GameFontHighlight, not GameFontNormal (gold by default):
        -- plain body text, like the portal column's label.
        self.eatsDefaultLabel = CreateLabel(portals, "Default price", 668, -560, 90, "GameFontHighlight")
        self.eatsDefaultLabel:ClearAllPoints()
        self.eatsDefaultLabel:SetPoint("LEFT", self.eatsDefaultCoin, "RIGHT", 10, 0)
        self.eatsDefaultEdit = CreateNumericEditBox(portals, 40, MuberDB.eatsDefaultPrice,
            "Enter the default Muber Eats price in gold, up to two decimals. 0 means free. A food or water price box with its own price ignores the default; an empty box uses it.",
            function(self, text)
                if ServicesMod.SetEatsDefaultPrice(text) then self.lastText = text end
            end)
        self.eatsDefaultEdit:SetPoint("TOPLEFT", portals, "TOPLEFT", 762, -509)
        self.eatsDefaultGLabel = CreateLabel(portals, "g", 790, -560, 12, "GameFontHighlight")
        self.eatsDefaultGLabel:ClearAllPoints()
        self.eatsDefaultGLabel:SetPoint("LEFT", self.eatsDefaultEdit, "RIGHT", 4, 0)
        self.eatsDefaultGLabel:SetTextColor(ThemeMod.Gold()[1], ThemeMod.Gold()[2], ThemeMod.Gold()[3])
        self.eatsDefaultFreeLabel = CreateLabel(portals, ThemeMod.PositiveCode() .. "FREE|r", 790, -560, 50, "GameFontHighlight")
        self.eatsDefaultFreeLabel:ClearAllPoints()
        self.eatsDefaultFreeLabel:SetPoint("LEFT", self.eatsDefaultEdit, "RIGHT", 4, 0)
        self.eatsDefaultFreeLabel:Hide()

        self.eatsFreeCheck = CreateFrame("CheckButton", nil, portals, "UICheckButtonTemplate")
        self.eatsFreeCheck:SetSize(24, 24)
        self.eatsFreeCheck:SetPoint("TOPLEFT", portals, "TOPLEFT", 864, -509)
        self.eatsFreeCheck:SetScript("OnClick", SafeClick(function()
            ServicesMod.SetEatsFree(not MuberDB.eatsFree)
        end))
        SetControlTooltip(self.eatsFreeCheck, "List every offered Muber Eats at 0 gold. Unchecking restores your saved default price.")
        self.eatsFreeLabel = CreateLabel(portals, "Free Muber Eats (all prices 0)", 832, -553, 220, "GameFontHighlight")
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
        self.noteIcon:SetPoint("TOPLEFT", portals, "TOPLEFT", 14, modern and -590 or -583)
        self.noteIcon:SetTexture(ConstantsMod.NoteIcon)
        self.noteEdit = CreateTextEditBox(portals, 360, MuberDB.note,
            "A note riders see when they select your listing (max 48 characters). Leave it empty for no note.",
            function(self, text)
                if ServicesMod.SetNote(text) then self.lastText = text end
            end)
        self.noteEdit:SetPoint("TOPLEFT", portals, "TOPLEFT", 132, modern and -590 or -583)
        -- The label sits left of the box on the city-name x (48), vertically
        -- centred on the box: anchored LEFT to the box's left edge (its
        -- midpoint) and offset back by the box x minus 48 (132-48=84).
        -- GameFontHighlight, not GameFontNormal (gold by default):
        -- plain body text beside the note box.
        self.noteLabel = CreateLabel(portals, "Driver note", 0, 0, 80, "GameFontHighlight")
        self.noteLabel:ClearAllPoints()
        self.noteLabel:SetPoint("LEFT", self.noteEdit, "LEFT", -84, 0)

        -- Inbound requests get their own section in the band under
        -- the header band, above the offer form: requests are
        -- time-sensitive, so a driver answers them without scrolling
        -- past the whole form. No title row: the tab counter carries
        -- the total and the Accepted and Pending section headers carry
        -- the breakdown. The scroll viewport is thirteen rows
        -- (13 * REQUEST_ROW_PITCH) starting at -46, 14px below
        -- the separator; the separator sits 2px below the Start offering
        -- button's bottom edge. Rows beyond the viewport scroll into
        -- view (RefreshPortals sizes the scroll child to the entry count).
        local separator = portals:CreateTexture(nil, "ARTWORK")
        separator:SetSize(PORTAL_LIST_WIDTH, 1)
        separator:SetPoint("TOPLEFT", portals, "TOPLEFT", 12, -32)
        local hairline = ThemeMod.Hairline()
        separator:SetColorTexture(hairline[1], hairline[2], hairline[3], hairline[4])
        self.requestSeparator = separator
        local requestScroll, requestScrollChild, requestScrollBar = WidgetsMod.CreateScrollBox(
            portals, PORTAL_LIST_WIDTH, 13 * REQUEST_ROW_PITCH, 12, -46, REQUEST_ROW_PITCH)
        self.requestScroll = requestScroll
        self.requestScrollChild = requestScrollChild
        self.requestScrollBar = requestScrollBar
        -- Rows are children of the scroll child and are created on
        -- demand by RefreshPortals, so the band covers any count.
        self.requestRows = {}
        self.requestSectionHeaders = {}
        if modern then
            -- One raised card covering the whole offer form: 12px
            -- above the header top (-424) so the headings, their
            -- divider (-440) and the first icon row (holder top
            -- -447, icon top -451) sit inside it, and ending at
            -- -610, 4px above the Driver note row (top -590, 24px
            -- tall) and inside the content bottom, so the card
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
            self.offerCard = WidgetsMod.CreateBoxedPanel(portals, 8, -412, 1236, 198, nil)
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
    local plain, coded
    if MuberDB.online and ServicesMod.RunePaused() then
        -- Intent is on but the guard paused at zero; outranks OFFERING.
        plain, coded = "Portal Service: PAUSED - no Rune of Portals",
            "Portal Service: " .. ThemeMod.WarningCode() .. "PAUSED - no Rune of Portals|r"
    elseif MuberDB.online then
        plain, coded = "Portal Service: OFFERING" .. count,
            "Portal Service: " .. ThemeMod.PositiveCode() .. "OFFERING|r" .. count
    elseif learned == 0 then
        plain, coded = "Portal Service: NOT OFFERING (check a learned portal below)",
            "Portal Service: " .. ThemeMod.WarningCode() .. "NOT OFFERING|r (check a learned portal below)"
    else
        plain, coded = "Portal Service: NOT OFFERING" .. count,
            "Portal Service: " .. ThemeMod.NegativeCode() .. "NOT OFFERING|r" .. count
    end
    self.portalStateLabel:SetText(coded)
    AnchorOnlineButton(self, plain)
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

    -- The requests section (grouped Accepted/Pending rows) refreshes in
    -- UI/PortalsRequests.lua; ShowWhenFree defers its shows like the
    -- rest of this refresh.
    self:RefreshPortalsRequests(ShowWhenFree)
end
