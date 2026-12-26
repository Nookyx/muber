-- Favorites tab (MUB-45): the locally saved list of favorite drivers with
-- a private note per driver. Split out of UI/MainFrame.lua so the main
-- frame file stays under its size budget as tabs grow; the methods live
-- on the UI table (NS.UI) so the Refresh dispatch and the tests see them
-- like every other tab's methods.
--
-- Favorites are local-only: the list, its order and its notes never ride
-- the wire. Services.PortalServices owns the writes (ToggleFavorite,
-- SetFavoriteNote) and this file owns the presentation.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

NS.Module("UI.FavoritesTab", { "Core.Constants", "Core.Theme", "Core.Layout", "Core.Appearance", "Core.Util", "Services.PortalServices", "UI.Widgets", "UI.MainFrame" })
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local ThemeMod = NS.Mod("Core.Theme")
local LayoutMod = NS.Mod("Core.Layout")
local AppearanceMod = NS.Mod("Core.Appearance")
local ServicesMod = NS.Mod("Services.PortalServices")
local WidgetsMod = NS.Mod("UI.Widgets")
local AddHeader = WidgetsMod.AddHeader
local SafeClick = WidgetsMod.SafeClick
local SetControlTooltip = WidgetsMod.SetControlTooltip
local AddRowHover = WidgetsMod.AddRowHover
local CreateLabel = WidgetsMod.CreateLabel
local UI = NS.UI

-- Row geometry (MUB-55 v2): every row carries two text lines, so the pitch
-- grew from the Find tab's single-line 30px to 46px. The header band moved
-- the viewport top down; the height still shows a full block of rows. Kept
-- local on purpose: each tab file owns its own layout, and the Favorites
-- tab has no note line or request panel pinning it to the Find tab's
-- viewport math.
local FAV_LIST_WIDTH = 1228
local FAV_VIEWPORT = 573
local FAV_ROW_PITCH, FAV_ROW_HEIGHT = 46, 42

-- Column layout: the name column carries the two-line driver block (name
-- row over location row) plus the presence dot; the Rating/Status column
-- carries the rating (line 1) and the offering status (line 2); the note
-- box sits right past those columns, sized to the 48-char wire cap with
-- buffer, and the remove icon column follows the shortened field. The
-- headers anchor at the content frame's 12px margin plus the column x, so
-- header and cell share one absolute x: the scroll frame places the rows
-- 12px right of the content frame, and the cells sit at the bare column x.
local FAV_NAME_X, FAV_NAME_WIDTH = 12, 236
local FAV_NOTE_X = 380
local FAV_NOTE_WIDTH = 360
local FAV_REMOVE_X = 758

-- Two-line row internals. MUB-83 restructures the status block: line 1 is
-- the identity plus the rating (dot, name, star + number), line 2 the live
-- state (location, offering status). The online/offline label is gone - the
-- presence dot carries presence - and the offering status reads "Offering"
-- or an explicit "Not Offering". The Rating/Status column (FAV_RS_X) fronts
-- both the rating (line 1) and the offering status (line 2), left-aligned.
-- The presence dot is the native 19px circle and carries no hand-computed
-- offset: it anchors RIGHT-to-LEFT on the name and centers on the name
-- line at any font height (the Find status circle's pattern), starting
-- the block at the column's left edge. The sub-positions are local so the
-- row reads on its own.
local FAV_DOT_SIZE = 19
local FAV_LINE1_Y = -3
-- The name text takes Find's name-column width (232) so a 25-char Forever
-- display name fits whole; it starts at x=25, past the 19px presence dot.
local FAV_NAME_TEXT_X, FAV_NAME_TEXT_WIDTH = 25, 232
local FAV_LINE2_Y = -21
-- The zone line takes the name column's width so the longest zone
-- names (20 chars) sit on one line instead of wrapping onto a
-- second line inside the two-line block.
local FAV_ZONE_X, FAV_ZONE_WIDTH = 25, 232
-- The Rating/Status column: the rating star and text on line 1, the offering
-- status on line 2, all left-aligned at FAV_RS_X. The rating text sits 14px
-- past the star's left edge (the star is 12px, leaving a 2px gap).
local FAV_RS_X = 263
local FAV_RATING_ICON_SIZE = 12
-- "No rating" is the widest placeholder: 26px wrapped it into the
-- line below, so the column carries 90px (clear of the note box at 380)
-- and word wrap off.
local FAV_RATING_TEXT_WIDTH = 90
local FAV_OFFERING_WIDTH = 90

-- Favorite rows are children of the Favorites tab's scroll child, created
-- on demand by RefreshFavorites() so the pool covers any favorite count.
-- Each row: a two-line driver block - line 1 the presence dot, the
-- mage-blue name and the online/offline label; line 2 the current
-- location, the rating and the offering indicator - then the private note
-- box with the same commit discipline as the driver note (Enter or focus
-- loss commits, Escape restores, SanitizeNote is the writer of record), and
-- an icon button for removal in its own column past the note field.
-- RefreshFavorites drives every block field from Services.FavoriteState and
-- hides what it cannot ground. The Find row's favorite toggle keeps the
-- chocolate box icon.
local function CreateFavoriteRow(scrollChild, index)
    local row = CreateFrame("Frame", nil, scrollChild)
    row:SetSize(FAV_LIST_WIDTH, FAV_ROW_HEIGHT)
    row:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, -((index - 1) * FAV_ROW_PITCH))
    -- The favorites rows are data rows like the Find listing and the request
    -- rows: they take the mouse and carry the shared hover highlight (the
    -- note box and the remove button still own their own interaction).
    row:EnableMouse(true)
    AddRowHover(row)

    -- Line 1: the name in mage blue, the presence circle (the same
    -- friends-status atlas the Find status line uses) centered on the name
    -- line through its anchor, and the rating. MUB-83 moved the rating up
    -- from line 2 and dropped the online/offline label: the dot carries
    -- presence, so the rating now shares line 1 with the name.
    row.nameText = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.nameText:SetPoint("TOPLEFT", row, "TOPLEFT", FAV_NAME_TEXT_X, FAV_LINE1_Y)
    row.nameText:SetWidth(FAV_NAME_TEXT_WIDTH)
    row.nameText:SetJustifyH("LEFT")

    row.presenceDot = row:CreateTexture(nil, "ARTWORK")
    row.presenceDot:SetSize(FAV_DOT_SIZE, FAV_DOT_SIZE)
    row.presenceDot:SetPoint("RIGHT", row.nameText, "LEFT", -6, 0)

    -- The name doubles as the whisper target: a transparent child button over
    -- the line-1 name whose click opens a whisper. RefreshFavorites loads the
    -- whisper address (the live listing's, else the stored name).
    row.nameButton = CreateFrame("Button", nil, row)
    row.nameButton:SetSize(FAV_NAME_TEXT_WIDTH, 19)
    row.nameButton:SetPoint("TOPLEFT", row, "TOPLEFT", FAV_NAME_TEXT_X, 0)
    row.nameButton:RegisterForClicks("LeftButtonUp")
    row.nameButton:SetScript("OnClick", SafeClick(function(self)
        WidgetsMod.OpenWhisper(self.whisperName)
    end))

    -- The rating (bundled star plus the number) on line 1, left-aligned at the
    -- Rating/Status column. It always shows: the star dims beside a
    -- placeholder when the state cannot ground a rating.
    row.ratingIcon = row:CreateTexture(nil, "ARTWORK")
    row.ratingIcon:SetSize(FAV_RATING_ICON_SIZE, FAV_RATING_ICON_SIZE)
    row.ratingIcon:SetPoint("TOPLEFT", row, "TOPLEFT", FAV_RS_X, FAV_LINE1_Y - 1)
    row.ratingIcon:SetTexture(ConstantsMod.StarIcon)

    row.ratingText = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.ratingText:SetPoint("TOPLEFT", row, "TOPLEFT", FAV_RS_X + 14, FAV_LINE1_Y)
    row.ratingText:SetWidth(FAV_RATING_TEXT_WIDTH)
    row.ratingText:SetJustifyH("LEFT")
    row.ratingText:SetWordWrap(false)

    -- Line 2: the location and the offering status, the latter left-aligned
    -- under the rating at the Rating/Status column. The zone line always
    -- shows (the grounded zone, else the muted "Unknown"); the offering
    -- status always shows ("Offering" / "Not Offering").
    row.zoneText = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.zoneText:SetPoint("TOPLEFT", row, "TOPLEFT", FAV_ZONE_X, FAV_LINE2_Y)
    row.zoneText:SetWidth(FAV_ZONE_WIDTH)
    row.zoneText:SetJustifyH("LEFT")

    row.offeringText = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.offeringText:SetPoint("TOPLEFT", row, "TOPLEFT", FAV_RS_X, FAV_LINE2_Y)
    row.offeringText:SetWidth(FAV_OFFERING_WIDTH)
    row.offeringText:SetJustifyH("LEFT")

    row.noteEdit = WidgetsMod.CreateTextEditBox(row, FAV_NOTE_WIDTH, "",
        "Your private note about this driver (max 48 characters). Enter or click away saves, Escape restores.",
        function(self, text)
            if self.driverName and ServicesMod.SetFavoriteNote(self.driverName, text) then
                self.lastText = text
            end
        end)
    -- Centered on the two-line content block: the lines span -3..-31, so
    -- the 24px box centers on their midpoint rather than hanging low in
    -- the taller row.
    row.noteEdit:SetPoint("TOPLEFT", row, "TOPLEFT", FAV_NOTE_X, -5)

    -- The remove icon: a 20x20 button in the remove column, 18px past the
    -- shortened note box, centered in the taller row. The child button
    -- consumes the click, so removing never touches the row itself.
    if AppearanceMod.IsModern() then
        row.removeButton = WidgetsMod.CreateButton(row, "Remove", FAV_REMOVE_X, -10, 84, 28, function(self)
            if self.driverName then ServicesMod.ToggleFavorite(self.driverName) end
        end, "Remove this driver from favorites.")
    else
        row.removeButton = CreateFrame("Button", nil, row)
        row.removeButton:SetSize(20, 20)
        row.removeButton:SetPoint("TOPLEFT", row, "TOPLEFT", FAV_REMOVE_X, -11)
        row.removeButton:RegisterForClicks("LeftButtonUp")
        row.removeIcon = row.removeButton:CreateTexture(nil, "ARTWORK")
        row.removeIcon:SetSize(20, 20)
        row.removeIcon:SetPoint("CENTER", row.removeButton, "CENTER")
        row.removeIcon:SetTexture(ConstantsMod.RemoveIcon)
        row.removeButton:SetScript("OnClick", SafeClick(function(self)
            if self.driverName then ServicesMod.ToggleFavorite(self.driverName) end
        end))
    end

    -- The hairline that divides this block from the block below it, at the
    -- block's bottom edge; the last block's divider hides in
    -- RefreshFavorites. It hides with the row when the row is spare.
    row.divider = row:CreateTexture(nil, "ARTWORK")
    row.divider:SetSize(FAV_LIST_WIDTH, 1)
    row.divider:SetPoint("TOPLEFT", row, "TOPLEFT", 0, -FAV_ROW_HEIGHT)
    local hairline = ThemeMod.Hairline()
    row.divider:SetColorTexture(hairline[1], hairline[2], hairline[3], hairline[4])
    return row
end

-- Cards layout (MUB-134 Phase 4): one 388x144 card per favorite in a
-- two-column grid inside the same scroll frame. Internals per spec 6.5.
local function CreateFavoriteCard(scrollChild)
    local geo = LayoutMod.Geometry(AppearanceMod.CurrentName(), "Cards")
    local card = CreateFrame("Frame", nil, scrollChild)
    card:SetSize(geo.CardWidth, geo.CardHeight)
    card:EnableMouse(true)
    AddRowHover(card)
    card.nameText = card:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    card.nameText:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -12)
    card.nameText:SetWidth(320)
    card.nameText:SetJustifyH("LEFT")
    card.presenceDot = card:CreateTexture(nil, "ARTWORK")
    card.presenceDot:SetSize(19, 19)
    card.presenceDot:SetPoint("RIGHT", card.nameText, "LEFT", -6, 0)
    card.nameButton = CreateFrame("Button", nil, card)
    card.nameButton:SetSize(320, 19)
    card.nameButton:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -12)
    card.nameButton:RegisterForClicks("LeftButtonUp")
    card.nameButton:SetScript("OnClick", SafeClick(function(self)
        WidgetsMod.OpenWhisper(self.whisperName)
    end))
    card.zoneText = card:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    card.zoneText:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -36)
    card.zoneText:SetWidth(320)
    card.zoneText:SetJustifyH("LEFT")
    card.ratingIcon = card:CreateTexture(nil, "ARTWORK")
    card.ratingIcon:SetSize(16, 16)
    card.ratingIcon:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -58)
    card.ratingIcon:SetTexture(ConstantsMod.StarIcon)
    card.ratingText = card:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    card.ratingText:SetPoint("TOPLEFT", card, "TOPLEFT", 32, -58)
    card.ratingText:SetWidth(80)
    card.ratingText:SetJustifyH("LEFT")
    card.offeringText = card:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    card.offeringText:SetPoint("TOPLEFT", card, "TOPLEFT", 120, -58)
    card.offeringText:SetWidth(140)
    card.offeringText:SetJustifyH("LEFT")
    card.noteEdit = WidgetsMod.CreateTextEditBox(card, 332, "",
        "Your private note about this driver (max 48 characters). Enter or click away saves, Escape restores.",
        function(self, text)
            if self.driverName and ServicesMod.SetFavoriteNote(self.driverName, text) then
                self.lastText = text
            end
        end)
    card.noteEdit:SetPoint("TOPLEFT", card, "TOPLEFT", 12, -86)
    card.whisperButton = WidgetsMod.CreateButton(card, "Whisper", 12, -122, 120, 28, function(self)
        WidgetsMod.OpenWhisper(self.whisperName)
    end, "Open a whisper to this driver.")
    card.removeButton = WidgetsMod.CreateButton(card, "Remove", 256, -122, 120, 28, function(self)
        if self.driverName then ServicesMod.ToggleFavorite(self.driverName) end
    end, "Remove this driver from favorites.")
    return card
end

local function RenderFavoriteCards(self, list)
    local geo = LayoutMod.Geometry(AppearanceMod.CurrentName(), "Cards")
    self.favCards = self.favCards or {}
    for index, record in ipairs(list) do
        local card = self.favCards[index]
        if not card then
            card = CreateFavoriteCard(self.favScrollChild)
            self.favCards[index] = card
        end
        local col, row = (index - 1) % 2, math.floor((index - 1) / 2)
        card:ClearAllPoints()
        card:SetPoint("TOPLEFT", self.favScrollChild, "TOPLEFT", col * geo.CardPitchX, -row * geo.CardPitchY)
        card.driverName = record.name
        card:Show()
        local state = ServicesMod.FavoriteState(record.name)
        card.presenceDot:SetAtlas(state.online and ConstantsMod.PresenceDots.Online
            or ConstantsMod.PresenceDots.Offline)
        card.nameText:SetText(ThemeMod.MageCode() .. UtilMod.ShortName(record.name) .. "|r")
        card.nameButton.whisperName = state.whisperAddress or record.name
        card.whisperButton.whisperName = state.whisperAddress or record.name
        card.removeButton.driverName = record.name
        card.noteEdit.driverName = record.name
        if state.zone then
            card.zoneText:SetText(state.zone)
            local zoneColor = AppearanceMod.IsModern() and ThemeMod.TextPrimary() or { 1, 1, 1 }
            card.zoneText:SetTextColor(zoneColor[1], zoneColor[2], zoneColor[3])
        else
            card.zoneText:SetText("Unknown")
            card.zoneText:SetTextColor(unpack(ThemeMod.DimRGB()))
        end
        if state.rating then
            card.ratingIcon:SetVertexColor(1, 1, 1)
            local ratingColor = AppearanceMod.IsModern() and ThemeMod.TextPrimary() or { 1, 1, 1 }
            card.ratingText:SetTextColor(ratingColor[1], ratingColor[2], ratingColor[3])
            card.ratingText:SetText(string.format("%.1f", state.rating))
        elseif state.online then
            card.ratingIcon:SetVertexColor(0.4, 0.4, 0.4)
            card.ratingText:SetTextColor(unpack(ThemeMod.DimRGB()))
            card.ratingText:SetText("No rating")
        else
            card.ratingIcon:SetVertexColor(0.4, 0.4, 0.4)
            card.ratingText:SetTextColor(unpack(ThemeMod.DimRGB()))
            card.ratingText:SetText("Unknown")
        end
        if state.offering then
            card.offeringText:SetText(ThemeMod.PositiveCode() .. "Offering|r")
        else
            card.offeringText:SetText(ThemeMod.DimCode() .. "Not Offering|r")
        end
        WidgetsMod.SetControlTooltip(card.removeButton, "Remove " .. record.name .. " from your favorites.")
        if card.noteEdit.lastText == nil or card.noteEdit:GetText() == card.noteEdit.lastText then
            card.noteEdit:SetText(record.note or "")
            card.noteEdit.lastText = record.note or ""
        end
    end
    for index = #list + 1, #(self.favCards or {}) do
        self.favCards[index].driverName = nil
        self.favCards[index].removeButton.driverName = nil
        self.favCards[index].noteEdit.driverName = nil
        self.favCards[index]:Hide()
    end
    return math.ceil(#list / 2) * geo.CardPitchY
end

-- Split layout (MUB-134 Phase 5): master rows in the scroll frame and a
-- detail pane rebuilt from Services.FavoriteState. Selection is the new
-- runtime-only UI.favSelected; RefreshFavorites defaults it to the first
-- visible favorite when unset or stale.
local function CreateSplitFavRow(scrollChild)
    local row = CreateFrame("Button", nil, scrollChild)
    row:SetSize(444, 48)
    row:RegisterForClicks("LeftButtonUp")
    AddRowHover(row)
    row.nameText = CreateLabel(row, "", 12, -8, 420, "GameFontHighlight")
    row.subText = CreateLabel(row, "", 12, -28, 420, "GameFontHighlight")
    row:SetScript("OnClick", SafeClick(function(self)
        UI.favSelected = self.driverName
        UI:Refresh()
    end))
    return row
end

local function RenderSplitFavorites(self, list)
    local geo = LayoutMod.Geometry(AppearanceMod.CurrentName(), "Split")
    self.splitFavRows = self.splitFavRows or {}
    for index, record in ipairs(list) do
        local row = self.splitFavRows[index]
        if not row then
            row = CreateSplitFavRow(self.favScrollChild)
            self.splitFavRows[index] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self.favScrollChild, "TOPLEFT", 0, -(index - 1) * geo.SplitRowPitch)
        row.driverName = record.name
        row:Show()
        local state = ServicesMod.FavoriteState(record.name)
        row.nameText:SetText(ThemeMod.MageCode() .. UtilMod.ShortName(record.name) .. "|r")
        row.subText:SetText((state.zone or "Unknown") .. " - " ..
            (state.offering and ThemeMod.PositiveCode() .. "Offering|r" or ThemeMod.DimCode() .. "Not Offering|r"))
    end
    for index = #list + 1, #(self.splitFavRows or {}) do
        self.splitFavRows[index].driverName = nil
        self.splitFavRows[index]:Hide()
    end
    local d = self.splitFavDetail
    if not d then return #list * geo.SplitRowPitch end
    local selected
    for _, record in ipairs(list) do
        if record.name == UI.favSelected then selected = record break end
    end
    if not selected and #list > 0 then
        selected = list[1]
        UI.favSelected = selected.name
    end
    if not selected then
        d.nameText:SetText("No favorites yet")
        d.subText:SetText("")
        d.ratingIcon:Hide(); d.ratingText:Hide()
        d.noteEdit:Hide()
        d.whisperButton:Hide(); d.removeButton:Hide()
        return #list * geo.SplitRowPitch
    end
    local state = ServicesMod.FavoriteState(selected.name)
    d.presenceDot:SetAtlas(state.online and ConstantsMod.PresenceDots.Online
        or ConstantsMod.PresenceDots.Offline)
    d.nameText:SetText(ThemeMod.MageCode() .. UtilMod.ShortName(selected.name) .. "|r")
    d.subText:SetText((state.zone or "Unknown") .. " - " ..
        (state.offering and ThemeMod.PositiveCode() .. "Offering|r" or ThemeMod.DimCode() .. "Not Offering|r"))
    if state.rating then
        d.ratingIcon:SetVertexColor(1, 1, 1)
        local ratingColor = AppearanceMod.IsModern() and ThemeMod.TextPrimary() or { 1, 1, 1 }
        d.ratingText:SetTextColor(ratingColor[1], ratingColor[2], ratingColor[3])
        d.ratingText:SetText(string.format("%.1f", state.rating))
    elseif state.online then
        d.ratingIcon:SetVertexColor(0.4, 0.4, 0.4)
        d.ratingText:SetTextColor(unpack(ThemeMod.DimRGB()))
        d.ratingText:SetText("No rating")
    else
        d.ratingIcon:SetVertexColor(0.4, 0.4, 0.4)
        d.ratingText:SetTextColor(unpack(ThemeMod.DimRGB()))
        d.ratingText:SetText("Unknown")
    end
    d.ratingIcon:Show(); d.ratingText:Show()
    d.noteEdit.driverName = selected.name
    d.noteEdit:Show()
    if d.noteEdit.lastText == nil or d.noteEdit:GetText() == d.noteEdit.lastText then
        d.noteEdit:SetText(selected.note or "")
        d.noteEdit.lastText = selected.note or ""
    end
    d.whisperButton.whisperName = state.whisperAddress or selected.name
    d.removeButton.driverName = selected.name
    d.whisperButton:Show(); d.removeButton:Show()
    return #list * geo.SplitRowPitch
end

-- Built once from UI:Show() after the My Portals tab, so the strip order
-- stays find, portals, favorites, stats, network (MUB-57). addTab is the
-- Show() closure that registers the tab and returns its content frame; the
-- icon resolves through ConstantsMod.TabIcons.Favorites like the other tabs'.
function UI:BuildFavoritesTab(addTab)
    local tabIcons = ConstantsMod.TabIcons
    local favorites = addTab("favorites", "Favorites", tabIcons.Favorites)
    -- Geometry for this appearance, read once at build time.
    local modern = AppearanceMod.IsModern()
    local geo = LayoutMod.CurrentGeometry()
    FAV_ROW_PITCH, FAV_ROW_HEIGHT = geo.FavoritesRowPitch, geo.FavoritesRowHeight
    FAV_VIEWPORT = modern and 531 or 573
    -- Sidebar narrows the content: the list and divider track it. The
    -- columns (name, rating/status, note, remove) already fit 1032.
    if LayoutMod.CurrentName() == "Sidebar" then
        FAV_LIST_WIDTH = 1032
    end

    -- Filter row, chained right of the "Filters:" label on one 24px line
    -- like the Find tab's: search by character name, Online only,
    -- Offering only, and the rating select. All state is runtime-only
    -- (UI.fav*), so the window always opens unfiltered.
    self.favSearchQuery = nil
    self.favOnlineOnly = false
    self.favOfferingOnly = false
    self.favRatingFilter = nil
    self.favFilterLabel = AddHeader(favorites, "Filters:", 12, -12, nil)
    self.favSearchLabel = AddHeader(favorites, "Search", 0, 0, nil)
    self.favSearchLabel:ClearAllPoints()
    self.favSearchLabel:SetPoint("LEFT", self.favFilterLabel, "RIGHT", 6, 0)
    self.favSearchLabel:SetPoint("TOP", favorites, "TOP", 0, -12)
    self.favSearchEdit = CreateFrame("EditBox", nil, favorites, "InputBoxTemplate")
    self.favSearchEdit:SetSize(modern and 284 or 200, modern and 40 or 24)
    self.favSearchEdit:ClearAllPoints()
    self.favSearchEdit:SetPoint("LEFT", self.favSearchLabel, "RIGHT", 6, 0)
    self.favSearchEdit:SetPoint("TOP", favorites, "TOP", 0, modern and -6 or -6)
    self.favSearchEdit:SetAutoFocus(false)
    self.favSearchEdit:SetMaxLetters(48)
    self.favSearchEdit:SetScript("OnEditFocusLost", SafeClick(function(self)
        UI.favSearchQuery = self:GetText()
        UI:Refresh()
    end))
    self.favSearchEdit:SetScript("OnTextChanged", SafeClick(function(self)
        UI.favSearchQuery = self:GetText()
        UI:Refresh()
    end))
    self.favSearchEdit:SetScript("OnEnterPressed", SafeClick(function(self)
        UI.favSearchQuery = self:GetText()
        UI:Refresh()
        self:ClearFocus()
    end))
    SetControlTooltip(self.favSearchEdit, "Search favorites by character name.")

    self.favOnlineCheck = CreateFrame("CheckButton", nil, favorites, "UICheckButtonTemplate")
    self.favOnlineCheck:SetSize(24, 24)
    self.favOnlineCheck:ClearAllPoints()
    self.favOnlineCheck:SetPoint("LEFT", self.favSearchEdit, "RIGHT", 12, 0)
    self.favOnlineCheck:SetPoint("TOP", favorites, "TOP", 0, modern and -14 or -6)
    self.favOnlineCheck:SetScript("OnClick", SafeClick(function()
        UI.favOnlineOnly = not UI.favOnlineOnly
        UI:Refresh()
    end))
    SetControlTooltip(self.favOnlineCheck, "Show only favorites currently online.")
    self.favOnlineLabel = WidgetsMod.CreateLabel(favorites, "Online only", 0, 0, 90, "GameFontHighlight")
    self.favOnlineLabel:ClearAllPoints()
    self.favOnlineLabel:SetPoint("LEFT", self.favOnlineCheck, "RIGHT", 4, 0)

    self.favOfferingCheck = CreateFrame("CheckButton", nil, favorites, "UICheckButtonTemplate")
    self.favOfferingCheck:SetSize(24, 24)
    self.favOfferingCheck:ClearAllPoints()
    self.favOfferingCheck:SetPoint("LEFT", self.favOnlineLabel, "RIGHT", 12, 0)
    self.favOfferingCheck:SetPoint("TOP", favorites, "TOP", 0, modern and -14 or -6)
    self.favOfferingCheck:SetScript("OnClick", SafeClick(function()
        UI.favOfferingOnly = not UI.favOfferingOnly
        UI:Refresh()
    end))
    SetControlTooltip(self.favOfferingCheck, "Show only favorites currently offering portals.")
    self.favOfferingLabel = WidgetsMod.CreateLabel(favorites, "Offering only", 0, 0, 100, "GameFontHighlight")
    self.favOfferingLabel:ClearAllPoints()
    self.favOfferingLabel:SetPoint("LEFT", self.favOfferingCheck, "RIGHT", 4, 0)

    self.favRatingLabel = AddHeader(favorites, "Rating", 0, 0, nil)
    self.favRatingLabel:ClearAllPoints()
    self.favRatingLabel:SetPoint("LEFT", self.favOfferingLabel, "RIGHT", 12, 0)
    self.favRatingLabel:SetPoint("TOP", favorites, "TOP", 0, -12)
    self.favRatingDropdown = WidgetsMod.CreateDropdown(favorites, self.favRatingLabel, 6, modern and -14 or -6, modern and 120 or 90,
        { { key = "Any", label = "Any" }, { key = "4", label = "4+" }, { key = "3", label = "3+" } },
        function() return UI.favRatingFilter or "Any" end,
        function(key) UI.favRatingFilter = key; UI:Refresh() end,
        "Filter favorites by average rating.")

    -- Table headers: gold column headers over a hairline divider, the same
    -- treatment the Find and My Portals tables use. The Mage/Zone header
    -- fronts the two-line driver block (the name over the location; the
    -- presence dot starts the block at row-local x=0, so its header sits on
    -- the 12px margin); the Rating/Status header (MUB-83) the rating +
    -- offering column; the Note header the note
    -- column; the Remove header (MUB-70) the remove-icon column.
    -- Each header anchors at the content frame's 12px margin plus the
    -- column's row-local x, so the header text starts at the same absolute x
    -- as the cell below it: the scroll frame places the rows 12px right of
    -- the content frame, and a header drawn on the content frame at the bare
    -- column x would sit 12px left of its cell.
    self.favHeaders = {
        AddHeader(favorites, "Mage/Zone", FAV_NAME_X, modern and -54 or -48, FAV_NAME_WIDTH),
        AddHeader(favorites, "Rating/Status", 12 + FAV_RS_X, modern and -54 or -48, 90),
        AddHeader(favorites, "Note", 12 + FAV_NOTE_X, modern and -54 or -48, 400),
        AddHeader(favorites, "Remove", 12 + FAV_REMOVE_X, modern and -54 or -48, 60),
    }
    local favHeaderDivider = favorites:CreateTexture(nil, "ARTWORK")
    favHeaderDivider:SetSize(FAV_LIST_WIDTH, 1)
    -- The divider sits 16px below the header top edge (4px of clearance
    -- under the taller GameFontNormal header box), and the list starts 6px
    -- below the divider: the standard table gap.
    favHeaderDivider:SetPoint("TOPLEFT", favorites, "TOPLEFT", 12, modern and -70 or -64)
    local hairline = ThemeMod.Hairline()
    favHeaderDivider:SetColorTexture(hairline[1], hairline[2], hairline[3], hairline[4])
    self.favHeaderDivider = favHeaderDivider

    local favScroll = CreateFrame("ScrollFrame", nil, favorites, "UIPanelScrollFrameTemplate")
    favScroll:SetSize(FAV_LIST_WIDTH, FAV_VIEWPORT)
    favScroll:SetPoint("TOPLEFT", favorites, "TOPLEFT", 12, modern and -77 or -71)
    if LayoutMod.CurrentName() == "Cards" then
        -- Grid window 162-700 (window-absolute): tab -62 in Modern
        -- (content top 100), -98 in Default (content top 64).
        favScroll:SetSize(FAV_LIST_WIDTH, 538)
        favScroll:ClearAllPoints()
        favScroll:SetPoint("TOPLEFT", favorites, "TOPLEFT", 12, modern and -62 or -98)
        for _, header in ipairs(self.favHeaders) do header:Hide() end
        favHeaderDivider:Hide()
    end
    if LayoutMod.CurrentName() == "Split" then
        local paneTop, paneHeight = modern and -62 or -80
        paneHeight = modern and 538 or 552
        favScroll:SetSize(444, paneHeight)
        favScroll:ClearAllPoints()
        favScroll:SetPoint("TOPLEFT", favorites, "TOPLEFT", 12, paneTop)
        for _, header in ipairs(self.favHeaders) do header:Hide() end
        favHeaderDivider:Hide()
        self.splitPaneTop, self.splitPaneHeight = paneTop, paneHeight
    end
    favScroll:EnableMouseWheel(true)
    local favScrollChild = CreateFrame("Frame", nil, favScroll)
    favScroll:SetScrollChild(favScrollChild)
    favScrollChild:SetSize(FAV_LIST_WIDTH, FAV_ROW_PITCH)
    self.favScroll = favScroll
    self.favScrollChild = favScrollChild
    self.favRows = {}
    self.favEmpty = WidgetsMod.CreateLabel(favorites,
        "No favorite drivers yet. Use the chocolate box icon on a Find a Portal row.",
        12, modern and -342 or -165, FAV_LIST_WIDTH, "GameFontHighlight")
    self.favEmpty:SetJustifyH("CENTER")
    self.favEmpty:SetShown(false)
    if LayoutMod.CurrentName() == "Split" then
        -- Detail pane at x 460 (Geometry SplitDetailX), pane-relative
        -- TOPLEFT internals per spec 6.6.
        local d = CreateFrame("Frame", nil, favorites)
        d:SetSize(772, self.splitPaneHeight)
        d:SetPoint("TOPLEFT", favorites, "TOPLEFT", 460, self.splitPaneTop)
        d.presenceDot = d:CreateTexture(nil, "ARTWORK")
        d.presenceDot:SetSize(19, 19)
        d.nameText = d:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        d.nameText:SetPoint("TOPLEFT", d, "TOPLEFT", 12, -12)
        d.nameText:SetWidth(748)
        d.nameText:SetJustifyH("LEFT")
        d.presenceDot:SetPoint("RIGHT", d.nameText, "LEFT", -6, 0)
        d.subText = d:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        d.subText:SetPoint("TOPLEFT", d, "TOPLEFT", 12, -36)
        d.subText:SetWidth(748)
        d.subText:SetJustifyH("LEFT")
        d.ratingIcon = d:CreateTexture(nil, "ARTWORK")
        d.ratingIcon:SetSize(16, 16)
        d.ratingIcon:SetPoint("TOPLEFT", d, "TOPLEFT", 12, -58)
        d.ratingIcon:SetTexture(ConstantsMod.StarIcon)
        d.ratingText = d:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        d.ratingText:SetPoint("TOPLEFT", d, "TOPLEFT", 32, -58)
        d.ratingText:SetWidth(100)
        d.ratingText:SetJustifyH("LEFT")
        d.noteEdit = WidgetsMod.CreateTextEditBox(d, 480, "",
            "Your private note about this driver (max 48 characters). Enter or click away saves, Escape restores.",
            function(self, text)
                if self.driverName and ServicesMod.SetFavoriteNote(self.driverName, text) then
                    self.lastText = text
                end
            end)
        d.noteEdit:SetPoint("TOPLEFT", d, "TOPLEFT", 12, -86)
        d.whisperButton = WidgetsMod.CreateButton(d, "Whisper", 12, -122, 120, 28, function(self)
            WidgetsMod.OpenWhisper(self.whisperName)
        end, "Open a whisper to this driver.")
        d.removeButton = WidgetsMod.CreateButton(d, "Remove", 256, -122, 120, 28, function(self)
            if self.driverName then ServicesMod.ToggleFavorite(self.driverName) end
        end, "Remove this driver from favorites.")
        self.splitFavDetail = d
        self.favEmpty:Hide()
    end
end

function UI:RefreshFavorites()
    local rows = self.favRows
    -- Alphabetical by display name: pairs() order is not stable, and the
    -- list must not reshuffle under the user between refreshes.
    local list = {}
    for _, record in pairs(MuberDB.favorites or {}) do
        list[#list + 1] = record
    end
    table.sort(list, function(a, b) return (a.name or "") < (b.name or "") end)

    -- Filters read the same FavoriteState the rows display: search matches
    -- the character name only; online/offering use the live state; a
    -- rating threshold drops unrated drivers, like the Find tab.
    local query = self.favSearchQuery
    if query and query ~= "" then
        local needle = UtilMod.ShortName(query):lower()
        local kept = {}
        for _, record in ipairs(list) do
            if (record.name or ""):lower():find(needle, 1, true) then kept[#kept + 1] = record end
        end
        list = kept
    end
    if self.favOnlineOnly or self.favOfferingOnly
        or (self.favRatingFilter and self.favRatingFilter ~= "Any") then
        local threshold = self.favRatingFilter and tonumber(self.favRatingFilter) or nil
        local kept = {}
        for _, record in ipairs(list) do
            local state = ServicesMod.FavoriteState(record.name)
            if (not self.favOnlineOnly or state.online)
                and (not self.favOfferingOnly or state.offering)
                and (not threshold or (state.rating and state.rating >= threshold)) then
                kept[#kept + 1] = record
            end
        end
        list = kept
    end

    local cardsMode = LayoutMod.CurrentName() == "Cards"
    local splitMode = LayoutMod.CurrentName() == "Split"
    local cardsHeight = 0
    if cardsMode then
        cardsHeight = RenderFavoriteCards(self, list)
    elseif splitMode then
        cardsHeight = RenderSplitFavorites(self, list)
    end
    if not cardsMode and not splitMode then
    for index, record in ipairs(list) do
        local row = rows[index]
        if not row then
            -- Rows are created on demand so any favorite count is reachable.
            row = CreateFavoriteRow(self.favScrollChild, index)
            rows[index] = row
        end
        row:Show()
        -- The remove button and the note box each capture their own control
        -- as `self` in the handler, so the driver name has to ride on the
        -- controls, not just the row. row.driverName is kept for the tests
        -- that read the row directly.
        row.driverName = record.name
        row.removeButton.driverName = record.name
        row.noteEdit.driverName = record.name

        -- The two-line driver block, driven entirely by the live state: the
        -- presence circle always shows (it carries presence now that the
        -- online/offline label is gone); the name and rating blocks never
        -- render blank (they fall back to muted placeholders when the state
        -- cannot ground a value); the offering status always shows.
        local state = ServicesMod.FavoriteState(record.name)
        row.presenceDot:SetAtlas(state.online and ConstantsMod.PresenceDots.Online
            or ConstantsMod.PresenceDots.Offline)
        row.nameText:SetText(ThemeMod.MageCode() .. UtilMod.ShortName(record.name) .. "|r")
        -- The name button whispers to the live listing's address, else the name.
        row.nameButton.whisperName = state.whisperAddress or record.name
        -- The zone line: a grounded zone in white, else the muted "Unknown"
        -- placeholder (an offline driver has no fresh zone to show).
        if state.zone then
            row.zoneText:SetText(state.zone)
            local zoneColor = AppearanceMod.IsModern() and ThemeMod.TextPrimary() or { 1, 1, 1 }
            row.zoneText:SetTextColor(zoneColor[1], zoneColor[2], zoneColor[3])
        else
            row.zoneText:SetText("Unknown")
            row.zoneText:SetTextColor(unpack(ThemeMod.DimRGB()))
        end
        row.zoneText:Show()
        -- The rating line: a grounded rating with the natural-tint star; an
        -- online driver without a rating gets the dimmed star beside
        -- "No rating" (the Find table's treatment); an offline driver gets
        -- the dimmed star beside "Unknown". The star and text always show, so
        -- the column never renders a blank cell.
        if state.rating then
            row.ratingIcon:SetVertexColor(1, 1, 1)
            local ratingColor = AppearanceMod.IsModern() and ThemeMod.TextPrimary() or { 1, 1, 1 }
            row.ratingText:SetTextColor(ratingColor[1], ratingColor[2], ratingColor[3])
            row.ratingText:SetText(string.format("%.1f", state.rating))
        elseif state.online then
            row.ratingIcon:SetVertexColor(0.4, 0.4, 0.4)
            row.ratingText:SetTextColor(unpack(ThemeMod.DimRGB()))
            row.ratingText:SetText("No rating")
        else
            row.ratingIcon:SetVertexColor(0.4, 0.4, 0.4)
            row.ratingText:SetTextColor(unpack(ThemeMod.DimRGB()))
            row.ratingText:SetText("Unknown")
        end
        row.ratingIcon:Show()
        row.ratingText:Show()
        -- The offering status is explicit: green "Offering" with a fresh
        -- listing, grey "Not Offering" otherwise. The dot already reads
        -- presence, so this line only carries the offering state.
        if state.offering then
            row.offeringText:SetText(ThemeMod.PositiveCode() .. "Offering|r")
        else
            row.offeringText:SetText(ThemeMod.DimCode() .. "Not Offering|r")
        end
        row.offeringText:Show()

        WidgetsMod.SetControlTooltip(row.removeButton, "Remove " .. record.name .. " from your favorites.")
        -- The hairline divides this block from the block below it; the last
        -- block carries none.
        if row.divider then
            row.divider:SetShown(index < #list)
        end
        -- Typing guard, the same one the portal and note boxes use: a
        -- network or service refresh must never eat an in-progress edit, so
        -- resync only when the box still holds the last synced text.
        if row.noteEdit.lastText == nil or row.noteEdit:GetText() == row.noteEdit.lastText then
            row.noteEdit:SetText(record.note or "")
            row.noteEdit.lastText = record.note or ""
        end
    end
    end -- not cardsMode or splitMode
    for index = #list + 1, #rows do
        rows[index].driverName = nil
        rows[index].removeButton.driverName = nil
        rows[index].noteEdit.driverName = nil
        rows[index]:Hide()
    end

    self.favOnlineCheck:SetChecked(not not self.favOnlineOnly)
    self.favOfferingCheck:SetChecked(not not self.favOfferingOnly)
    self.favEmpty:SetShown(#list == 0 and not splitMode)
    if cardsMode or splitMode then
        self.favScrollChild:SetSize(splitMode and 444 or FAV_LIST_WIDTH, math.max(cardsHeight, FAV_ROW_PITCH))
    else
        self.favScrollChild:SetSize(FAV_LIST_WIDTH, math.max(#list * FAV_ROW_PITCH, FAV_ROW_PITCH))
    end
    local scrollRange = self.favScroll:GetVerticalScrollRange()
    if self.favScroll:GetVerticalScroll() > scrollRange then
        self.favScroll:SetVerticalScroll(scrollRange)
    end
end