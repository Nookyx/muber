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

NS.Module("UI.FavoritesTab", { "Core.Constants", "Core.Util", "Services.PortalServices", "UI.Widgets", "UI.MainFrame" })
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local ServicesMod = NS.Mod("Services.PortalServices")
local WidgetsMod = NS.Mod("UI.Widgets")
local AddHeader = WidgetsMod.AddHeader
local SafeClick = WidgetsMod.SafeClick
local UI = NS.UI

-- Row geometry mirrors the Find tab's rows (same width and pitch) so the
-- two lists read alike. The MUB-55 header band moved the viewport top down;
-- the height still shows 20 rows at the 30px pitch. Kept local on purpose:
-- each tab file owns its own layout, and the Favorites tab has no note line
-- or request panel pinning it to the Find tab's viewport math.
local FAV_LIST_WIDTH = 1228
local FAV_VIEWPORT = 604
local FAV_ROW_PITCH, FAV_ROW_HEIGHT = 30, 26

-- Column layout (MUB-55): the name column aligns with the "Mage" header,
-- the note box with the "Note" header, and the remove icon owns the right
-- edge of every row. The note box stops 8px short of the icon.
local FAV_NAME_X, FAV_NAME_WIDTH = 12, 240
local FAV_NOTE_X = 260
local FAV_NOTE_WIDTH = 932

-- Favorite rows are children of the Favorites tab's scroll child, created
-- on demand by RefreshFavorites() so the pool covers any favorite count.
-- Each row: the driver name, the private note box with the same commit
-- discipline as the driver note (Enter or focus loss commits, Escape
-- restores, SanitizeNote is the writer of record), and a right-edge icon
-- button for removal (MUB-55: the MUB-50 plain text button read as odd on
-- the left edge; the icon is the bundled original remove art). The Find
-- row's favorite toggle keeps the chocolate box icon.
local function CreateFavoriteRow(scrollChild, index)
    local row = CreateFrame("Frame", nil, scrollChild)
    row:SetSize(FAV_LIST_WIDTH, FAV_ROW_HEIGHT)
    row:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, -((index - 1) * FAV_ROW_PITCH))

    row.nameText = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    row.nameText:SetPoint("TOPLEFT", row, "TOPLEFT", FAV_NAME_X, -2)
    row.nameText:SetWidth(FAV_NAME_WIDTH)
    row.nameText:SetJustifyH("LEFT")

    row.noteEdit = WidgetsMod.CreateTextEditBox(row, FAV_NOTE_WIDTH, "",
        "Your private note about this driver (max 64 characters). Enter or click away saves, Escape restores.",
        function(self, text)
            if self.driverName and ServicesMod.SetFavoriteNote(self.driverName, text) then
                self.lastText = text
            end
        end)
    row.noteEdit:SetPoint("TOPLEFT", row, "TOPLEFT", FAV_NOTE_X, -1)

    -- The remove icon: a 20x20 button on the row's right edge. The child
    -- button consumes the click, so removing never touches the row itself.
    row.removeButton = CreateFrame("Button", nil, row)
    row.removeButton:SetSize(20, 20)
    row.removeButton:SetPoint("TOPRIGHT", row, "TOPRIGHT", -8, -3)
    row.removeButton:RegisterForClicks("LeftButtonUp")
    row.removeIcon = row.removeButton:CreateTexture(nil, "ARTWORK")
    row.removeIcon:SetSize(20, 20)
    row.removeIcon:SetPoint("CENTER", row.removeButton, "CENTER")
    row.removeIcon:SetTexture(ConstantsMod.RemoveIcon)
    row.removeButton:SetScript("OnClick", SafeClick(function(self)
        if self.driverName then ServicesMod.ToggleFavorite(self.driverName) end
    end))
    return row
end

-- Built once from UI:Show() after the My Portals tab, so the strip order
-- stays find, portals, favorites, stats, network (MUB-57). addTab is the
-- Show() closure that registers the tab and returns its content frame; the
-- icon resolves through ConstantsMod.TabIcons.Favorites like the other tabs'.
function UI:BuildFavoritesTab(addTab)
    local tabIcons = ConstantsMod.TabIcons
    local favorites = addTab("favorites", "Favorites", tabIcons.Favorites)

    -- Table headers (MUB-55): gold column headers over a hairline divider,
    -- the same treatment the Find and My Portals tables use.
    self.favHeaders = {
        AddHeader(favorites, "Mage", FAV_NAME_X, -14, FAV_NAME_WIDTH),
        AddHeader(favorites, "Note", FAV_NOTE_X, -14, 400),
    }
    local favHeaderDivider = favorites:CreateTexture(nil, "ARTWORK")
    favHeaderDivider:SetSize(FAV_LIST_WIDTH, 1)
    favHeaderDivider:SetPoint("TOPLEFT", favorites, "TOPLEFT", 12, -26)
    favHeaderDivider:SetColorTexture(1, 1, 1, 0.25)
    self.favHeaderDivider = favHeaderDivider

    local favScroll = CreateFrame("ScrollFrame", nil, favorites, "UIPanelScrollFrameTemplate")
    favScroll:SetSize(FAV_LIST_WIDTH, FAV_VIEWPORT)
    favScroll:SetPoint("TOPLEFT", favorites, "TOPLEFT", 12, -28)
    favScroll:EnableMouseWheel(true)
    local favScrollChild = CreateFrame("Frame", nil, favScroll)
    favScroll:SetScrollChild(favScrollChild)
    favScrollChild:SetSize(FAV_LIST_WIDTH, FAV_ROW_PITCH)
    self.favScroll = favScroll
    self.favScrollChild = favScrollChild
    self.favRows = {}
    self.favEmpty = WidgetsMod.CreateLabel(favorites,
        "No favorite drivers yet. Use the chocolate box icon on a Find a Portal row.",
        12, -135, FAV_LIST_WIDTH, "GameFontHighlightSmall")
    self.favEmpty:SetJustifyH("CENTER")
    self.favEmpty:SetShown(false)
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
        row.nameText:SetText(UtilMod.ShortName(record.name))
        WidgetsMod.SetControlTooltip(row.removeButton, "Remove " .. record.name .. " from your favorites.")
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
        rows[index]:Hide()
    end

    self.favEmpty:SetShown(#list == 0)
    self.favScrollChild:SetSize(FAV_LIST_WIDTH, math.max(#list * FAV_ROW_PITCH, FAV_ROW_PITCH))
    local scrollRange = self.favScroll:GetVerticalScrollRange()
    if self.favScroll:GetVerticalScroll() > scrollRange then
        self.favScroll:SetVerticalScroll(scrollRange)
    end
end