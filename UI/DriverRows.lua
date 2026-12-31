-- Request a Ride tab driver rows: the row factory, selection and the
-- right-click context menu. The rows are children of the Request a Ride tab
-- scroll child and are created on demand by UI:RefreshRequestRide, so the
-- pool always covers the full listing count. Row geometry comes
-- from LayoutMod.CurrentGeometry() at creation time, the same
-- source UI:BuildRequestRideTab reads at build time.
local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

local DriverRows = NS.Module("UI.DriverRows", { "Core.Constants", "Core.Layout", "Core.Util", "UI.Widgets", "UI.MainFrame" })
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local LayoutMod = NS.Mod("Core.Layout")
local ServicesMod = NS.Mod("Services.PortalServices")
local WidgetsMod = NS.Mod("UI.Widgets")
local UI = NS.UI
local SafeClick = WidgetsMod.SafeClick
local AddRowHover = WidgetsMod.AddRowHover
local AddSelectionBorder = WidgetsMod.AddSelectionBorder

-- Column geometry (load-time constants, never reassigned).
local NAME_COL_X, NAME_COL_WIDTH = LayoutMod.FindNameColX, LayoutMod.FindNameColWidth
local ZONE_COL_X, ZONE_COL_WIDTH = LayoutMod.FindZoneColX, LayoutMod.FindZoneColWidth
local PORTAL_COL_X, PORTAL_ICON_SIZE, CELL_PITCH = LayoutMod.FindPortalColX, LayoutMod.FindPortalIconSize, LayoutMod.FindCellPitch
local NOTE_COL_X, NOTE_COL_WIDTH = LayoutMod.FindNoteColX, LayoutMod.FindNoteColWidth
local NOTE_COL_MAX_CHARS = ConstantsMod.NoteMaxChars
local RATING_COL_X, RATING_ICON_SIZE = 1088, 16
local FAV_COL_X = 1180
local CELL_MAX = 5

-- Driver rows are children of the Request a Ride tab scroll child and are created on
-- demand by RefreshRequestRide(), so the pool always covers the full listing
-- count. Plain buttons (no Blizzard template) with name, zone and one icon
-- plus price per offered portal; hover highlight and a gold selection
-- border, no text prefix.
-- The Note column never truncates a real note: the cap is the wire cap
-- (NoteMaxChars, 48), which every writer enforces, and the column is wide
-- enough to carry it. The truncation remains only as a guard against
-- over-cap data that no writer produces; character-count truncation is
-- font-width independent enough for a single-line table column.
function DriverRows.TruncateNote(note)
    if #note <= NOTE_COL_MAX_CHARS then return note end
    return note:sub(1, NOTE_COL_MAX_CHARS - 3) .. "..."
end

-- Select a driver: a fresh selection starts with no portal and no MuberX
-- Eats checked, except that an active destination filter preselects its
-- city when the listing offers it (the filter is an explicit choice,
-- however the driver was picked).
function DriverRows.SelectDriver(name)
    if not name then return end
    UI.selectedDriver = name
    UI.selectedPortal, UI.findFood, UI.findWater = nil, nil, nil
    local key = UtilMod.NameKey(name)
    local listing = NS.State.listings[key]
    if listing and UI.findFilter and listing.prices and listing.prices[UI.findFilter] ~= nil then
        UI.selectedPortal = UI.findFilter
    end
    UI:Refresh()
end

-- The name button's right-click context menu: a Whisper entry
-- prepping a chat whisper to the listing's address (the display name
-- when the listing carries none) and an Invite entry for the display
-- name, via the shared Widgets menu. The owner is the name button
-- (the menu's anchor); the row carries the names.
function DriverRows.OpenRowContextMenu(owner, row)
    WidgetsMod.OpenWhisperContextMenu(owner, row.whisperName or row.driverName, row.driverName)
end

function DriverRows.CreateDriverRow(scrollChild, index)
    local geo = LayoutMod.CurrentGeometry()
    local row = CreateFrame("Button", nil, scrollChild)
    row:SetSize(geo.FindListWidth, geo.FindRowHeight)
    row:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, 0)
    -- Left clicks only: selection anywhere on the row. Right-click
    -- belongs to the name button below, like the other tabs.
    row:RegisterForClicks("LeftButtonUp")

    AddRowHover(row)

    -- The texts anchor LEFT-to-ROW so they center vertically on the 26px
    -- row at any font height; a TOPLEFT y-offset would assume a taller
    -- line than GameFontHighlight has and read low in game.
    row.nameText = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.nameText:SetPoint("LEFT", row, "LEFT", NAME_COL_X, 0)
    row.nameText:SetWidth(NAME_COL_WIDTH)
    row.nameText:SetJustifyH("LEFT")
    -- Wrap off: the column is sized for the 25-char cap, but a FontString
    -- wraps at its width by default and a wide font metric would fold the
    -- max-length name onto a second line inside the 26px row.
    row.nameText:SetWordWrap(false)

    -- The name doubles as the context-menu hit area: a transparent
    -- child button over the name column only. Its worst case is the
    -- full name-column width (232px at x=0, ending 8px before the
    -- zone column at 240) and the full row height, so it stays
    -- inside the row and clear of the portal cells and the favorite
    -- toggle. Left click selects the driver, like the rest of the
    -- row; right click opens the context menu (OpenRowContextMenu).
    -- RefreshRequestRide loads the whisper address onto the row.
    row.nameButton = CreateFrame("Button", nil, row)
    row.nameButton:SetSize(NAME_COL_WIDTH, geo.FindRowHeight)
    row.nameButton:SetPoint("LEFT", row, "LEFT", NAME_COL_X, 0)
    row.nameButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    row.nameButton:SetScript("OnClick", SafeClick(function(self, button)
        if button == "RightButton" then
            DriverRows.OpenRowContextMenu(self, row)
        else
            DriverRows.SelectDriver(row.driverName)
        end
    end))
    row.zoneText = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.zoneText:SetPoint("LEFT", row, "LEFT", ZONE_COL_X, 0)
    row.zoneText:SetWidth(ZONE_COL_WIDTH)
    row.zoneText:SetJustifyH("LEFT")

    row.cells = {}
    for slot = 1, CELL_MAX do
        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(PORTAL_ICON_SIZE, PORTAL_ICON_SIZE)
        icon:SetPoint("TOPLEFT", row, "TOPLEFT", PORTAL_COL_X + (slot - 1) * CELL_PITCH, -3)
        icon:Hide()
        -- The cell-name tooltip rides on a transparent hover button over
        -- the icon, not on the icon texture itself: a Texture is a
        -- visual-only region with no mouse or script support, so
        -- EnableMouse/OnEnter on it would error in the live client. The
        -- button is the script region that takes the mouse, carries the
        -- tooltip, and selects the driver on click like the rest of the
        -- row (the request box's destination buttons split icon and
        -- button the same way).
        local hover = CreateFrame("Button", nil, row)
        hover:SetSize(PORTAL_ICON_SIZE, PORTAL_ICON_SIZE)
        hover:SetPoint("TOPLEFT", row, "TOPLEFT", PORTAL_COL_X + (slot - 1) * CELL_PITCH, -3)
        hover:RegisterForClicks("LeftButtonUp")
        hover:SetScript("OnClick", SafeClick(function()
            DriverRows.SelectDriver(row.driverName)
        end))
        hover:Hide()
        local price = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        price:SetPoint("LEFT", icon, "RIGHT", 2, 0)
        price:SetJustifyH("LEFT")
        price:Hide()
        row.cells[#row.cells + 1] = { icon = icon, hover = hover, price = price }
    end

    -- The driver's beacon note: single line, truncated to the
    -- column; RefreshRequestRide hides it when the listing carries no note.
    row.noteText = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.noteText:SetPoint("LEFT", row, "LEFT", NOTE_COL_X, 0)
    row.noteText:SetWidth(NOTE_COL_WIDTH)
    row.noteText:SetWordWrap(false)
    row.noteText:SetJustifyH("LEFT")
    row.noteText:Hide()

    -- The driver's average rating: the Auction House star beside the
    -- score, the same pair the Favorites rows draw. Every listing row
    -- carries the pair - a rated driver gets the lit star beside the
    -- average, an unrated one the off cell beside a "No rating"
    -- label; RefreshRequestRide fills the atlas and the text. The icon
    -- centers on the 26px row and the text centers on the icon, one
    -- vertical line.
    row.ratingIcon = row:CreateTexture(nil, "ARTWORK")
    row.ratingIcon:SetSize(RATING_ICON_SIZE, RATING_ICON_SIZE)
    row.ratingIcon:SetPoint("TOPLEFT", row, "TOPLEFT", RATING_COL_X, -(geo.FindRowHeight - RATING_ICON_SIZE) / 2)
    row.ratingIcon:Hide()
    row.ratingText = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.ratingText:SetPoint("LEFT", row.ratingIcon, "RIGHT", 4, 0)
    row.ratingText:SetJustifyH("LEFT")
    row.ratingText:Hide()

    -- Favorite toggle: the chocolate-box icon left-aligned on the Favorite
    -- column, past the last portal cell, so the icon sits under its header
    -- like every other cell. Natural tint when the driver is a favorite,
    -- dim grey when not; RefreshRequestRide re-syncs the tint and the tooltip,
    -- and the click writes Services.ToggleFavorite. The child button
    -- consumes the click, so toggling a favorite does not also select the
    -- driver.
    row.favButton = CreateFrame("Button", nil, row)
    row.favButton:SetSize(20, 20)
    row.favButton:SetPoint("TOPLEFT", row, "TOPLEFT", FAV_COL_X, -(geo.FindRowHeight - 20) / 2)
    row.favButton:RegisterForClicks("LeftButtonUp")
    row.favIcon = row.favButton:CreateTexture(nil, "ARTWORK")
    row.favIcon:SetSize(20, 20)
    row.favIcon:SetPoint("CENTER", row.favButton, "CENTER")
    row.favIcon:SetTexture(ConstantsMod.FavoriteIcon)
    row.favButton:SetScript("OnClick", SafeClick(function(self)
        if self.driverName then ServicesMod.ToggleFavorite(self.driverName) end
    end))

    row.border = AddSelectionBorder(row, geo.FindListWidth, geo.FindRowHeight)
    -- Left click anywhere on the row selects the driver; the name
    -- button above owns right clicks. A click with no button
    -- argument (the harness drives bare OnClick calls) reads as a
    -- left click.
    row:SetScript("OnClick", SafeClick(function(self)
        DriverRows.SelectDriver(self.driverName)
    end))
    return row
end
