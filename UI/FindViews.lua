-- Find tab layout views: the Cards grid and Split master-detail
-- builders, split out of UI/FindTab.lua so that file stays under the
-- size gate. RefreshFind dispatches here when Layout is Cards or
-- Split; the Standard table rows stay in FindTab. State lives on the
-- UI table (NS.UI), like every other tab builder.

local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local Views = NS.Module("UI.FindViews", { "Core.Constants", "Core.Theme", "Core.Layout", "Core.Appearance", "Core.Util", "Services.PortalServices", "UI.Widgets", "UI.MainFrame" })
NS.FindViews = Views
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local ThemeMod = NS.Mod("Core.Theme")
local LayoutMod = NS.Mod("Core.Layout")
local AppearanceMod = NS.Mod("Core.Appearance")
local ServicesMod = NS.Mod("Services.PortalServices")
local WidgetsMod = NS.Mod("UI.Widgets")
local UI = NS.UI
local SafeClick = WidgetsMod.SafeClick
local SetControlTooltip = WidgetsMod.SetControlTooltip
local CreateLabel = WidgetsMod.CreateLabel
local CreateButton = WidgetsMod.CreateButton
local AddSelectionBorder = WidgetsMod.AddSelectionBorder
local AddRowHover = WidgetsMod.AddRowHover
local PORTAL_MAX = 3

local function TruncateNote(note)
    if #note <= ConstantsMod.NoteMaxChars then return note end
    return note:sub(1, ConstantsMod.NoteMaxChars - 3) .. "..."
end

local function SelectMage(name)
    if not name then return end
    UI.selectedMage = name
    UI.selectedPortal, UI.findFood, UI.findWater = nil, nil, nil
    local key = UtilMod.NameKey(name)
    local listing = NS.State.listings[key]
    if listing and UI.findFilter and listing.prices and listing.prices[UI.findFilter] ~= nil then
        UI.selectedPortal = UI.findFilter
    end
    UI:Refresh()
end

-- Cards layout (MUB-134 Phase 4): one 388x144 card per listing in a
-- two-column grid inside the same scroll frame. Built on demand like
-- the table rows; RefreshFind renders them and hides the table rows.
-- Internals per spec 6.5, card-relative TOPLEFT.
local function CreateFindCard(scrollChild)
    local geo = LayoutMod.Geometry(AppearanceMod.CurrentName(), "Cards")
    local card = CreateFrame("Button", nil, scrollChild)
    card:SetSize(geo.CardWidth, geo.CardHeight)
    card:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    AddRowHover(card)
    card.border = AddSelectionBorder(card, geo.CardWidth, geo.CardHeight)
    card.icon = card:CreateTexture(nil, "ARTWORK")
    card.icon:SetSize(32, 32)
    card.icon:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -12)
    card.icon:SetTexture(ConstantsMod.MinimapIcons[UtilMod.Faction()] or ConstantsMod.MinimapIcons.Alliance)
    card.nameText = CreateLabel(card, "", 56, -12, 320, "GameFontHighlight")
    card.zoneText = CreateLabel(card, "", 56, -36, 320, "GameFontHighlight")
    card.noteText = CreateLabel(card, "", 56, -58, 320, "GameFontDisable")
    card.noteText:SetWordWrap(false)
    card.chips = {}
    for slot = 1, 5 do
        local icon = card:CreateTexture(nil, "ARTWORK")
        icon:SetSize(20, 20)
        icon:SetPoint("TOPLEFT", card, "TOPLEFT", 12 + (slot - 1) * 28, -96)
        icon:Hide()
        local price = card:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        price:SetPoint("LEFT", icon, "RIGHT", 2, 0)
        price:SetJustifyH("LEFT")
        price:Hide()
        card.chips[slot] = { icon = icon, price = price }
    end
    card.ratingIcon = card:CreateTexture(nil, "ARTWORK")
    card.ratingIcon:SetSize(16, 16)
    card.ratingIcon:SetPoint("TOPLEFT", card, "TOPLEFT", 300, -96)
    card.ratingIcon:SetTexture(ConstantsMod.StarIcon)
    card.ratingText = CreateLabel(card, "", 320, -96, 20, "GameFontHighlight")
    card.ratingText:SetJustifyH("LEFT")
    card.favButton = CreateFrame("Button", nil, card)
    card.favButton:SetSize(20, 20)
    card.favButton:SetPoint("TOPLEFT", card, "TOPLEFT", 344, -96)
    card.favButton:RegisterForClicks("LeftButtonUp")
    card.favIcon = card.favButton:CreateTexture(nil, "ARTWORK")
    card.favIcon:SetSize(20, 20)
    card.favIcon:SetPoint("CENTER", card.favButton, "CENTER")
    card.favIcon:SetTexture(ConstantsMod.FavoriteIcon)
    card.favButton:SetScript("OnClick", SafeClick(function(self)
        if self.mageName then ServicesMod.ToggleFavorite(self.mageName) end
    end))
    card:SetScript("OnClick", SafeClick(function(self, button)
        if button ~= "RightButton" then SelectMage(self.mageName) end
    end))
    return card
end

function NS.FindViews.RenderCards(self, mages)
    local geo = LayoutMod.Geometry(AppearanceMod.CurrentName(), "Cards")
    self.findCards = self.findCards or {}
    for index, listing in ipairs(mages) do
        local card = self.findCards[index]
        if not card then
            card = CreateFindCard(self.mageScrollChild)
            self.findCards[index] = card
        end
        local col, row = (index - 1) % 2, math.floor((index - 1) / 2)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", self.mageScrollChild, "TOPLEFT", col * geo.CardPitchX, -row * geo.CardPitchY)
        card.mageName = listing.name
        card:Show()
        card.nameText:SetText(ThemeMod.MageCode() .. UtilMod.ShortName(listing.name) .. "|r")
        card.zoneText:SetText(listing.zone or "Unknown")
        if type(listing.note) == "string" and listing.note ~= "" then
            card.noteText:SetText(TruncateNote(listing.note))
            card.noteText:Show()
        else
            card.noteText:Hide()
        end
        local slot = 0
        local function FillChip(icon, price)
            slot = slot + 1
            local chip = card.chips[slot]
            if not chip then return end
            chip.icon:SetTexture(icon)
            chip.icon:Show()
            if UtilMod.MuberEatsIsFree(price) then
                chip.price:SetText(ThemeMod.PositiveCode() .. "FREE|r")
            else
                chip.price:SetText(ConstantsMod.GoldCode .. UtilMod.FormatGold(price) .. "g|r")
            end
            chip.price:Show()
        end
        for _, portal in ipairs(ConstantsMod.Portals) do
            local price = listing.prices and listing.prices[portal.code]
            if price ~= nil and portal.faction == UtilMod.Faction() then
                FillChip(portal.icon, price)
            end
        end
        if listing.food ~= nil then FillChip(ConstantsMod.MuberEatsIcons.Food, listing.food) end
        if listing.water ~= nil then FillChip(ConstantsMod.MuberEatsIcons.Water, listing.water) end
        for i = slot + 1, #card.chips do
            card.chips[i].icon:Hide()
            card.chips[i].price:Hide()
        end
        if listing.rating then
            card.ratingIcon:SetVertexColor(1, 1, 1)
            local ratingColor = AppearanceMod.IsModern() and ThemeMod.TextPrimary() or { 1, 1, 1 }
            card.ratingText:SetTextColor(ratingColor[1], ratingColor[2], ratingColor[3])
            card.ratingText:SetText(string.format("%.1f", listing.rating))
        else
            card.ratingIcon:SetVertexColor(0.4, 0.4, 0.4)
            card.ratingText:SetTextColor(ThemeMod.DimRGB()[1], ThemeMod.DimRGB()[2], ThemeMod.DimRGB()[3])
            card.ratingText:SetText("No rating")
        end
        card.ratingIcon:Show()
        card.ratingText:Show()
        local favorite = ServicesMod.IsFavorite(listing.name)
        card.favButton.mageName = listing.name
        local tint = favorite and 1 or 0.4
        card.favIcon:SetVertexColor(tint, tint, tint)
        SetControlTooltip(card.favButton, favorite
            and ("Remove " .. listing.name .. " from your favorites.")
            or ("Add " .. listing.name .. " to your favorites."))
        if self.selectedMage == listing.name then card.border:Show() else card.border:Hide() end
    end
    for index = #mages + 1, #(self.findCards or {}) do
        self.findCards[index].mageName = nil
        self.findCards[index].favButton.mageName = nil
        self.findCards[index]:Hide()
    end
    return math.ceil(#mages / 2) * geo.CardPitchY
end

-- Split layout (MUB-134 Phase 5): master rows in the scroll frame and a
-- detail pane with parallel request controls sharing UI.selected* state.
-- The Standard request box is hidden in Split; these widgets replace it.
local function CreateSplitMasterRow(scrollChild)
    local row = CreateFrame("Button", nil, scrollChild)
    row:SetSize(444, 48)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    AddRowHover(row)
    row.nameText = CreateLabel(row, "", 12, -8, 420, "GameFontHighlight")
    row.subText = CreateLabel(row, "", 12, -28, 420, "GameFontHighlight")
    row:SetScript("OnClick", SafeClick(function(self, button)
        if button ~= "RightButton" then SelectMage(self.mageName) end
    end))
    return row
end

function NS.FindViews.RenderSplit(self, mages)
    local geo = LayoutMod.Geometry(AppearanceMod.CurrentName(), "Split")
    self.splitRows = self.splitRows or {}
    for index, listing in ipairs(mages) do
        local row = self.splitRows[index]
        if not row then
            row = CreateSplitMasterRow(self.mageScrollChild)
            self.splitRows[index] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self.mageScrollChild, "TOPLEFT", 0, -(index - 1) * geo.SplitRowPitch)
        row.mageName = listing.name
        row:Show()
        row.nameText:SetText(ThemeMod.MageCode() .. UtilMod.ShortName(listing.name) .. "|r")
        local best
        for _, portal in ipairs(ConstantsMod.Portals) do
            local price = listing.prices and listing.prices[portal.code]
            if price ~= nil and portal.faction == UtilMod.Faction() and (best == nil or price < best) then
                best = price
            end
        end
        if best ~= nil then
            row.subText:SetText((listing.zone or "Unknown") .. " - " ..
                (UtilMod.MuberEatsIsFree(best) and ThemeMod.PositiveCode() .. "FREE|r"
                    or ConstantsMod.GoldCode .. UtilMod.FormatGold(best) .. "g|r"))
        else
            row.subText:SetText(listing.zone or "Unknown")
        end
    end
    for index = #mages + 1, #(self.splitRows or {}) do
        self.splitRows[index].mageName = nil
        self.splitRows[index]:Hide()
    end
    -- Detail pane: the selected listing from the live state, else a hint.
    local masterHeight = #mages * geo.SplitRowPitch
    local d = self.splitDetail
    if not d then return masterHeight end
    local selectedKey = self.selectedMage and UtilMod.NameKey(self.selectedMage)
    local selected = selectedKey and NS.State.listings[selectedKey]
    local visible = false
    for _, listing in ipairs(mages) do
        if listing.name == self.selectedMage then visible = true break end
    end
    if not (selected and visible) then
        d.nameText:SetText("Select a driver")
        d.subText:SetText("")
        d.ratingIcon:Hide()
        d.ratingText:Hide()
        d.hairline:Hide()
        d.requestButton:Hide()
        for _, entry in ipairs(d.portalRows) do
            entry.check:Hide(); entry.icon:Hide(); entry.label:Hide()
        end
        d.foodCheck:Hide(); d.findFoodIcon:Hide(); d.findFoodLabel:Hide()
        d.waterCheck:Hide(); d.findWaterIcon:Hide(); d.findWaterLabel:Hide()
        return masterHeight
    end
    d.nameText:SetText(ThemeMod.MageCode() .. UtilMod.ShortName(selected.name) .. "|r")
    d.subText:SetText((selected.zone or "Unknown") ..
        (type(selected.note) == "string" and selected.note ~= "" and "  " .. TruncateNote(selected.note) or ""))
    if selected.rating then
        d.ratingIcon:SetVertexColor(1, 1, 1)
        local ratingColor = AppearanceMod.IsModern() and ThemeMod.TextPrimary() or { 1, 1, 1 }
        d.ratingText:SetTextColor(ratingColor[1], ratingColor[2], ratingColor[3])
        d.ratingText:SetText(string.format("%.1f", selected.rating))
    else
        d.ratingIcon:SetVertexColor(0.4, 0.4, 0.4)
        d.ratingText:SetTextColor(ThemeMod.DimRGB()[1], ThemeMod.DimRGB()[2], ThemeMod.DimRGB()[3])
        d.ratingText:SetText("No rating")
    end
    d.ratingIcon:Show()
    d.ratingText:Show()
    d.hairline:Show()
    local slot = 0
    for _, portal in ipairs(ConstantsMod.Portals) do
        local price = selected.prices and selected.prices[portal.code]
        if price ~= nil and portal.faction == UtilMod.Faction() then
            slot = slot + 1
            local entry = d.portalRows[slot]
            if entry then
                entry.portalCode = portal.code
                entry.icon:SetTexture(portal.icon)
                entry.label:SetText(portal.name .. " - " ..
                    (UtilMod.MuberEatsIsFree(price) and ThemeMod.PositiveCode() .. "FREE|r"
                        or ConstantsMod.GoldCode .. UtilMod.FormatGold(price) .. "g|r"))
                entry.check:SetChecked(UI.selectedPortal == portal.code)
                entry.check:Show(); entry.icon:Show(); entry.label:Show()
            end
        end
    end
    for i = slot + 1, #d.portalRows do
        local entry = d.portalRows[i]
        entry.portalCode = nil
        entry.check:Hide(); entry.icon:Hide(); entry.label:Hide()
    end
    if selected.food ~= nil then
        d.findFoodLabel:SetText("Food - " ..
            (UtilMod.MuberEatsIsFree(selected.food) and ThemeMod.PositiveCode() .. "FREE|r"
                or ConstantsMod.GoldCode .. UtilMod.FormatGold(selected.food) .. "g|r"))
        d.foodCheck:SetChecked(not not UI.findFood)
        d.foodCheck:Show(); d.findFoodIcon:Show(); d.findFoodLabel:Show()
    else
        d.foodCheck:Hide(); d.findFoodIcon:Hide(); d.findFoodLabel:Hide()
    end
    if selected.water ~= nil then
        d.findWaterLabel:SetText("Water - " ..
            (UtilMod.MuberEatsIsFree(selected.water) and ThemeMod.PositiveCode() .. "FREE|r"
                or ConstantsMod.GoldCode .. UtilMod.FormatGold(selected.water) .. "g|r"))
        d.waterCheck:SetChecked(not not UI.findWater)
        d.waterCheck:Show(); d.findWaterIcon:Show(); d.findWaterLabel:Show()
    else
        d.waterCheck:Hide(); d.findWaterIcon:Hide(); d.findWaterLabel:Hide()
    end
    d.requestButton:Show()
    if UtilMod.CanMutateUI() then d.requestButton:SetEnabled(UI.selectedPortal ~= nil) end
    return masterHeight
end

