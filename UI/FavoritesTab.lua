-- Favorites tab: the locally saved list of favorite drivers with
-- a private note per driver. Split out of UI/MainFrame.lua so the main
-- frame file stays under its size budget as tabs grow; the methods live
-- on the UI table (NS.UI) so the Refresh dispatch and the tests see them
-- like every other tab's methods.
--
-- Favorites are local-only: the list, its order and its notes never ride
-- the wire. Services.PortalServices owns the writes (ToggleFavorite,
-- SetFavoriteNote) and this file owns the presentation.
local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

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
local UI = NS.UI

-- Row geometry: every row carries two text lines, so the pitch
-- grew from the Request a Ride tab's single-line 30px to 46px. The header band moved
-- the viewport top down; the height still shows a full block of rows. Kept
-- local on purpose: each tab file owns its own layout, and the Favorites
-- tab has no note line or request panel pinning it to the Request a Ride tab's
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

-- Two-line row internals. restructures the status block: line 1 is
-- the identity plus the rating (dot, name, star + number), line 2 the live
-- state (location, offering status). The online/offline label is gone - the
-- presence dot carries presence - and the offering status reads "Offering"
-- or an explicit "Not Offering". The Rating/Status column (FAV_RS_X) fronts
-- both the rating (line 1) and the offering status (line 2), left-aligned.
-- The presence dot is the native 19px circle and carries no hand-computed
-- offset: it anchors RIGHT-to-LEFT on the name and centers on the name
-- line at any font height (the Request a Ride status circle's pattern), starting
-- the block at the column's left edge. The sub-positions are local so the
-- row reads on its own.
local FAV_DOT_SIZE = 19
local FAV_LINE1_Y = -3
-- The name text takes the Request a Ride name-column width (232) so a 25-char Forever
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
-- hides what it cannot ground. The Request a Ride row's favorite toggle keeps the
-- chocolate box icon.
local function CreateFavoriteRow(scrollChild, index)
    local row = CreateFrame("Frame", nil, scrollChild)
    row:SetSize(FAV_LIST_WIDTH, FAV_ROW_HEIGHT)
    row:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, -((index - 1) * FAV_ROW_PITCH))
    -- The favorites rows are data rows like the Request a Ride listing and the request
    -- rows: they take the mouse and carry the shared hover highlight (the
    -- note box and the remove button still own their own interaction).
    row:EnableMouse(true)
    AddRowHover(row)

    -- Line 1: the name in mage blue, the presence circle (the same
    -- friends-status atlas the Request a Ride status line uses) centered on the name
    -- line through its anchor, and the rating. moved the rating up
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
    -- the line-1 name. Left click preps a whisper straight away, right
    -- click opens the context menu (Whisper and Invite), the same one
    -- the Request a Ride driver rows open. RefreshFavorites loads the whisper
    -- address (the live listing's, else the stored name).
    row.nameButton = CreateFrame("Button", nil, row)
    row.nameButton:SetSize(FAV_NAME_TEXT_WIDTH, 19)
    row.nameButton:SetPoint("TOPLEFT", row, "TOPLEFT", FAV_NAME_TEXT_X, 0)
    row.nameButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.nameButton:SetScript("OnClick", SafeClick(function(self, button)
        if button == "RightButton" then
            WidgetsMod.OpenWhisperContextMenu(self, self.whisperName, self.inviteName)
        else
            WidgetsMod.OpenWhisper(self.whisperName)
        end
    end))

    -- The rating (Auction House star plus the number) on line 1,
    -- left-aligned at the Rating/Status column. It always shows: the
    -- off cell stands beside a placeholder when the state cannot
    -- ground a rating.
    row.ratingIcon = row:CreateTexture(nil, "ARTWORK")
    row.ratingIcon:SetSize(FAV_RATING_ICON_SIZE, FAV_RATING_ICON_SIZE)
    row.ratingIcon:SetPoint("TOPLEFT", row, "TOPLEFT", FAV_RS_X, FAV_LINE1_Y - 1)

    row.ratingText = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    -- Midpoint anchor to the star: the text centre rides the icon's
    -- centre whatever the font metrics are, instead of a hand offset.
    row.ratingText:SetPoint("LEFT", row.ratingIcon, "RIGHT", 2, 0)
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
    -- Both appearances use the icon button; a plain text "Remove"
    -- button in Modern read as a different control from Classic.
    row.removeButton = CreateFrame("Button", nil, row)
    row.removeButton:SetSize(20, 20)
    row.removeButton:SetPoint("TOPLEFT", row, "TOPLEFT", FAV_REMOVE_X, -11)
    row.removeButton:RegisterForClicks("LeftButtonUp")
    row.removeIcon = row.removeButton:CreateTexture(nil, "ARTWORK")
    row.removeIcon:SetSize(20, 20)
    row.removeIcon:SetPoint("CENTER", row.removeButton, "CENTER")
    -- The shared close X is white art; tint it with the theme's
    -- negative red so the remove reads as a destructive action.
    row.removeIcon:SetAtlas(ConstantsMod.RemoveAtlas)
    local negative = ThemeMod.NegativeRGB()
    row.removeIcon:SetVertexColor(negative[1], negative[2], negative[3], 1)
    row.removeButton:SetScript("OnClick", SafeClick(function(self)
        if self.driverName then ServicesMod.ToggleFavorite(self.driverName) end
    end))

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

-- Built once from UI:Show() after the Offer Rides tab, so the strip order
-- stays find, portals, favorites, stats, network. addTab is the
-- Show() closure that registers the tab and returns its content frame; the
-- icon resolves through ConstantsMod.TabIcons.favorites like the other tabs'.
function UI:BuildFavoritesTab(addTab)
    local tabIcons = ConstantsMod.TabIcons
    local favorites = addTab("favorites", "Favorites", tabIcons.favorites)
    -- Geometry for this appearance, read once at build time.
    local modern = AppearanceMod.IsModern()
    local geo = LayoutMod.CurrentGeometry()
    FAV_ROW_PITCH, FAV_ROW_HEIGHT = geo.FavoritesRowPitch, geo.FavoritesRowHeight
    FAV_VIEWPORT = modern and 531 or 573

    -- Filter row, chained right of the "Filters:" label on one 24px line
    -- like the Request a Ride tab's: search by character name, Online only,
    -- Offering only, and the rating select. All state is runtime-only
    -- (UI.fav*), so the window always opens unfiltered.
    self.favSearchQuery = nil
    self.favOnlineOnly = false
    self.favOfferingOnly = false
    self.favRatingFilter = nil
    self.favFilterLabel = AddHeader(favorites, "Filters:", 12, -12, nil)
    self.favFilterLabel:SetHeight(14) -- same fixed height as the Request a Ride tab's first-row headers, so the text sits identically
    self.favSearchEdit = WidgetsMod.CreateSearchBox(favorites, 200, "Character name", function(self)
        UI.favSearchQuery = self:GetText()
        UI:Refresh()
    end)
    self.favSearchEdit:ClearAllPoints()
    -- 14px clear of the Filters: label (the Request a Ride row's filter gap), so
    -- the box does not clamp onto the label; the chained controls
    -- follow the box right with it.
    self.favSearchEdit:SetPoint("LEFT", self.favFilterLabel, "RIGHT", 14, 0)
    self.favSearchEdit:SetPoint("TOP", favorites, "TOP", 0, -6)

    self.favOnlineCheck = CreateFrame("CheckButton", nil, favorites, "UICheckButtonTemplate")
    self.favOnlineCheck:SetSize(24, 24)
    self.favOnlineCheck:ClearAllPoints()
    self.favOnlineCheck:SetPoint("LEFT", self.favSearchEdit, "RIGHT", 12, 0)
    self.favOnlineCheck:SetPoint("TOP", favorites, "TOP", 0, -6)
    self.favOnlineCheck:SetScript("OnClick", SafeClick(function()
        UI.favOnlineOnly = not UI.favOnlineOnly
        UI:Refresh()
    end))
    SetControlTooltip(self.favOnlineCheck, "Show only favorites currently online")
    self.favOnlineLabel = WidgetsMod.CreateLabel(favorites, "Online only", 0, 0, 90, "GameFontHighlight")
    self.favOnlineLabel:ClearAllPoints()
    self.favOnlineLabel:SetPoint("LEFT", self.favOnlineCheck, "RIGHT", 4, 0)

    self.favOfferingCheck = CreateFrame("CheckButton", nil, favorites, "UICheckButtonTemplate")
    self.favOfferingCheck:SetSize(24, 24)
    self.favOfferingCheck:ClearAllPoints()
    self.favOfferingCheck:SetPoint("LEFT", self.favOnlineLabel, "RIGHT", 12, 0)
    self.favOfferingCheck:SetPoint("TOP", favorites, "TOP", 0, -6)
    self.favOfferingCheck:SetScript("OnClick", SafeClick(function()
        UI.favOfferingOnly = not UI.favOfferingOnly
        UI:Refresh()
    end))
    SetControlTooltip(self.favOfferingCheck, "Show only favorites currently offering portals")
    self.favOfferingLabel = WidgetsMod.CreateLabel(favorites, "Offering only", 0, 0, 100, "GameFontHighlight")
    self.favOfferingLabel:ClearAllPoints()
    self.favOfferingLabel:SetPoint("LEFT", self.favOfferingCheck, "RIGHT", 4, 0)

    self.favRatingLabel = AddHeader(favorites, "Rating", 0, 0, nil)
    self.favRatingLabel:SetHeight(14)
    self.favRatingLabel:ClearAllPoints()
    self.favRatingLabel:SetPoint("LEFT", self.favOfferingLabel, "RIGHT", 12, 0)
    self.favRatingLabel:SetPoint("TOP", favorites, "TOP", 0, -12)
    self.favRatingDropdown = WidgetsMod.CreateDropdown(favorites, self.favRatingLabel, 6, -6, 90,
        { { key = "Any", label = "Any" }, { key = "4", label = "4+" }, { key = "3", label = "3+" } },
        function() return UI.favRatingFilter or "Any" end,
        function(key) UI.favRatingFilter = key; UI:Refresh() end,
        "Filter favorites by average rating")

    -- Table headers: gold column headers over a hairline divider, the same
    -- treatment the Request a Ride and Offer Rides tables use. The Driver/Zone header
    -- fronts the two-line driver block (the name over the location; the
    -- presence dot starts the block at row-local x=0, so its header sits on
    -- the 12px margin); the Rating/Status header the rating +
    -- offering column; the Note header the note
    -- column; the Remove header the remove-icon column.
    -- Each header anchors at the content frame's 12px margin plus the
    -- column's row-local x, so the header text starts at the same absolute x
    -- as the cell below it: the scroll frame places the rows 12px right of
    -- the content frame, and a header drawn on the content frame at the bare
    -- column x would sit 12px left of its cell.
    self.favHeaders = {
        AddHeader(favorites, "Driver/Zone", FAV_NAME_X, -48, FAV_NAME_WIDTH),
        AddHeader(favorites, "Rating/Status", 12 + FAV_RS_X, -48, 120),
        AddHeader(favorites, "Note", 12 + FAV_NOTE_X, -48, 400),
        AddHeader(favorites, "Remove", 12 + FAV_REMOVE_X, -48, 60),
    }
    -- "RATING/STATUS" uppercased is the widest header text; keep it on
    -- one line inside its 120px width instead of folding.
    self.favHeaders[2]:SetWordWrap(false)
    local favHeaderDivider = favorites:CreateTexture(nil, "ARTWORK")
    favHeaderDivider:SetSize(FAV_LIST_WIDTH, 1)
    -- The divider sits 16px below the header top edge (4px of clearance
    -- under the taller GameFontNormal header box), and the list starts 6px
    -- below the divider: the standard table gap.
    favHeaderDivider:SetPoint("TOPLEFT", favorites, "TOPLEFT", 12, -64)
    local hairline = ThemeMod.Hairline()
    favHeaderDivider:SetColorTexture(hairline[1], hairline[2], hairline[3], hairline[4])
    self.favHeaderDivider = favHeaderDivider

    local favScroll, favScrollChild, favScrollBar =
        WidgetsMod.CreateScrollBox(favorites, FAV_LIST_WIDTH, FAV_VIEWPORT, 12, -71, FAV_ROW_PITCH)
    self.favScroll = favScroll
    self.favScrollChild = favScrollChild
    self.favScrollBar = favScrollBar
    self.favRows = {}
    self.favEmpty = WidgetsMod.CreateLabel(favorites,
        "No favorite drivers yet. Click the Favorite icon on a Request a Ride row to save a driver here.",
        12, modern and -342 or -165, FAV_LIST_WIDTH, "GameFontHighlight")
    self.favEmpty:SetJustifyH("CENTER")
    self.favEmpty:SetShown(false)
end

function UI:RefreshFavorites()
    local rows = self.favRows
    -- Alphabetical by display name: pairs() order is not stable, and the
    -- list must not reshuffle under the user between refreshes.
    local list = {}
    for _, record in pairs(MuberXDB.favorites or {}) do
        list[#list + 1] = record
    end
    table.sort(list, function(a, b) return (a.name or "") < (b.name or "") end)
    local hadFavorites = #list > 0

    -- Filters read the same FavoriteState the rows display: search matches
    -- the character name only; online/offering use the live state; a
    -- rating threshold drops unrated drivers, like the Request a Ride tab.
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
        -- The name button whispers to the live listing's address, else
        -- the name; the Invite entry uses the display name only.
        row.nameButton.whisperName = state.whisperAddress or record.name
        row.nameButton.inviteName = record.name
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
        -- The rating line: a grounded rating with the lit star; an
        -- online driver without a rating gets the off cell beside
        -- "No rating" (the Request a Ride table's treatment); an offline driver
        -- gets the off cell beside "Unknown". The star and text always
        -- show, so the column never renders a blank cell.
        WidgetsMod.SetStar(row.ratingIcon, state.rating ~= nil)
        if state.rating then
            local ratingColor = AppearanceMod.IsModern() and ThemeMod.TextPrimary() or { 1, 1, 1 }
            row.ratingText:SetTextColor(ratingColor[1], ratingColor[2], ratingColor[3])
            row.ratingText:SetText(string.format("%.1f", state.rating))
        elseif state.online then
            row.ratingText:SetTextColor(unpack(ThemeMod.DimRGB()))
            row.ratingText:SetText("No rating")
        else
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

        WidgetsMod.SetControlTooltip(row.removeButton, "Remove " .. record.name .. " from your favorites")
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
    for index = #list + 1, #rows do
        rows[index].driverName = nil
        rows[index].removeButton.driverName = nil
        rows[index].noteEdit.driverName = nil
        rows[index].nameButton.whisperName = nil
        rows[index].nameButton.inviteName = nil
        rows[index]:Hide()
    end

    self.favOnlineCheck:SetChecked(not not self.favOnlineOnly)
    self.favOfferingCheck:SetChecked(not not self.favOfferingOnly)
    -- A filtered-out list is not an empty favorites book: say so, so the
    -- "no favorites yet" wording only appears when there really are none.
    if #list == 0 then
        self.favEmpty:SetText(hadFavorites and "No favorite drivers match these filters."
            or "No favorite drivers yet. Click the Favorite icon on a Request a Ride row to save a driver here.")
    end
    self.favEmpty:SetShown(#list == 0)
    self.favScrollChild:SetSize(FAV_LIST_WIDTH, math.max(#list * FAV_ROW_PITCH, FAV_ROW_PITCH))
    WidgetsMod.RefreshScrollBox(self.favScroll)
end