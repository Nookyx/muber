-- Find a Portal tab: the driver listing with the destination filter, the
-- request panel and the rate row. Split out of UI/MainFrame.lua so each
-- tab owns its build and refresh in one file; the methods live on the UI
-- table (NS.UI) so the Refresh dispatch and the tests see them like every
-- other tab's methods.

local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

NS.Module("UI.FindTab", { "Core.Constants", "Core.Theme", "Core.Layout", "Core.Appearance", "Core.Util", "Services.PortalServices", "Core.Net.Transport", "UI.Widgets", "UI.MainFrame", "UI.FindViews" })
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local ThemeMod = NS.Mod("Core.Theme")
local LayoutMod = NS.Mod("Core.Layout")
local AppearanceMod = NS.Mod("Core.Appearance")
local ServicesMod = NS.Mod("Services.PortalServices")
local TransportMod = NS.Mod("Core.Net.Transport")
local WidgetsMod = NS.Mod("UI.Widgets")
local ViewsMod = NS.Mod("UI.FindViews")
local UI = NS.UI
local SafeClick = WidgetsMod.SafeClick
local SetControlTooltip = WidgetsMod.SetControlTooltip
local CreateLabel = WidgetsMod.CreateLabel
local CreateButton = WidgetsMod.CreateButton
local AddHeader = WidgetsMod.AddHeader
local AddSelectionBorder = WidgetsMod.AddSelectionBorder
local AddRowHover = WidgetsMod.AddRowHover

-- Find tab list: row pitch/height, column offsets and the scroll viewport.
-- The content spans the full width: lists and rows run x=12..1240, the same
-- 12px margins as the rest of the content frame, and the columns spread with
-- them.
local LIST_WIDTH = LayoutMod.FindListWidth
-- The viewport still scrolls; a 340px viewport shows 11 rows of the 30px
-- pitch. The band between the list and the request box keeps its spacing
-- after the note line moved into the Note column (MUB-36).
local LIST_VIEWPORT = LayoutMod.FindViewport
local ROW_PITCH, ROW_HEIGHT = LayoutMod.FindRowPitch, LayoutMod.FindRowHeight
local ROW_WIDTH = LIST_WIDTH
-- The name column fits the 25-char Forever name cap (character creation
-- caps each name field at 12 letters - letters="12" in the client's own
-- CharacterCreate XML - so the longest display name is 12 + 1 space +
-- 12 = 25 chars) at ~9.2px per char, with word wrap off so the line stays
-- one line even where the font metrics run wide. The zone column is sized
-- for the longest zone names (20 chars), the portal cell pitch is the tightest that keeps
-- the three cells disjoint when every price reads "FREE" (the widest price,
-- ~38px: a 20px icon, a 2px gap and ~38px of price), the note column keeps
-- the 48-char wire cap on one line, and the rating column keeps its place.
-- The
-- cells sit at the bare column x because the scroll frame places the rows
-- 12px right of the tab frame: the headers anchor at the list margin plus
-- the same x, so header and cell share one absolute x per column.
local NAME_COL_X, NAME_COL_WIDTH = LayoutMod.FindNameColX, LayoutMod.FindNameColWidth
local ZONE_COL_X, ZONE_COL_WIDTH = LayoutMod.FindZoneColX, LayoutMod.FindZoneColWidth
local PORTAL_COL_X, PORTAL_ICON_SIZE, CELL_PITCH = LayoutMod.FindPortalColX, LayoutMod.FindPortalIconSize, LayoutMod.FindCellPitch
-- The Note column (MUB-36) carries the driver's beacon note (field 10).
-- The line that used to carry the selected driver's note above the
-- request box is gone; every row shows its own note here instead.
local NOTE_COL_X, NOTE_COL_WIDTH = LayoutMod.FindNoteColX, LayoutMod.FindNoteColWidth
-- The note cap is the wire cap (NoteMaxChars): every writer sanitizes to
-- it, so TruncateNote never fires on a real note; it remains only as a
-- guard against over-cap data.
local NOTE_COL_MAX_CHARS = ConstantsMod.NoteMaxChars
-- The rating column sits between the note column and the Favorite toggle:
-- the driver's average rating, so every user sees every driver's score
-- while browsing, not only the favorites they track.
-- The rating column tightens right of the note column (the Portals
-- column carries up to five cells: three portals, food, water); the
-- unrated placeholder shortens to "No rating" so it clears the
-- favorite toggle.
-- The rating column sits right of the note column with room for the
-- "No rating" placeholder between the star and the favorite toggle.
local RATING_COL_X, RATING_ICON_SIZE = 1088, 16
-- The Favorite toggle left-aligns on its column like every other cell;
-- its header (x=1192, width 60) ends exactly on the content edge.
local FAV_COL_X = 1180
-- Row cells: three portal slots plus food and water, packed in offer
-- order into one shared pool.
local CELL_MAX = 5
-- The status value reserves the width of the longest connected string
-- ("Connected NNN drivers") so the chain pinned to the right margin
-- never moves between states, even while the value reads the shorter
-- "Disconnected" (MUB-63).
local STATUS_VALUE_WIDTH = 230

-- Find tab request panel: portal check rows (left column) and Muber
-- Eats checks (right column), split by a vertical hairline. Rows run
-- top to down at one pitch under their gold headings; each row is a
-- check, an icon and a label naming the city in full with its price.
local PORTAL_ROW_TOP, PORTAL_ROW_PITCH, PORTAL_MAX = -498, 28, 3
local EATS_COLUMN_X = 346

-- The request box (MUB-51/MUB-54): the border outline behind the request
-- section, from the header through the rate row (the rate row sits inside
-- the box; the box grew to contain it). MUB-54 took the dark fill off and
-- moved the border to the divider hairline color (white @ 0.25) used across
-- the tabs.
local REQUEST_BOX_TOP, REQUEST_BOX_HEIGHT = LayoutMod.FindRequestBoxTop, LayoutMod.FindRequestBoxHeight

-- The shell's content width (1280 - 2 * 14 side margins); kept local like
-- the other tab geometry so this file reads on its own. The Scan button
-- pins to its right edge.
local CONTENT_WIDTH = 1252

local function DestinationsForListing(listing)
    local result = {}
    if not listing then return result end
    for _, portal in ipairs(ConstantsMod.Portals) do
        if listing.prices and listing.prices[portal.code] ~= nil then
            result[#result + 1] = portal
        end
    end
    return result
end

-- A filter dropdown: the native WowStyle1 dropdown in
-- UI/Widgets.lua (MenuUtil radio menu; the Menu manager closes it
-- on re-click, click-away and ESC). setKey writes the choice and
-- refreshes; RefreshFind re-syncs the button text through the
-- returned refresh.
local function BuildFilterDropdown(parent, anchor, gap, y, width, options, getKey, setKey, tooltip)
    return WidgetsMod.CreateDropdown(parent, anchor, gap, y, width, options, getKey, setKey, tooltip)
end

-- Mage rows are children of the Find-tab scroll child and are created on
-- demand by RefreshFind(), so the pool always covers the full listing
-- count. Plain buttons (no Blizzard template) with name, zone and one icon
-- plus price per offered portal; hover highlight and a gold selection
-- border, no text prefix.
-- The Note column never truncates a real note: the cap is the wire cap
-- (NoteMaxChars, 48), which every writer enforces, and the column is wide
-- enough to carry it. The truncation remains only as a guard against
-- over-cap data that no writer produces; character-count truncation is
-- font-width independent enough for a single-line table column.
local function TruncateNote(note)
    if #note <= NOTE_COL_MAX_CHARS then return note end
    return note:sub(1, NOTE_COL_MAX_CHARS - 3) .. "..."
end

-- Select a driver: a fresh selection starts with no portal and no Muber
-- Eats checked, except that an active destination filter preselects its
-- city when the listing offers it (the filter is an explicit choice,
-- however the driver was picked).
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

-- The row's right-click context menu: the native MenuUtil menu, one
-- Whisper entry prepping a chat whisper to the listing's address (the
-- display name when the listing carries none). Guarded like every
-- optional modern API; without MenuUtil a right click is a no-op.
local function OpenRowContextMenu(row)
    if type(MenuUtil) ~= "table" or type(MenuUtil.CreateContextMenu) ~= "function" then return end
    MenuUtil.CreateContextMenu(row, function(_, rootDescription)
        rootDescription:CreateButton("Whisper", function()
            WidgetsMod.OpenWhisper(row.whisperName or row.mageName)
        end)
    end)
end

local function CreateMageRow(scrollChild, index)
    local row = CreateFrame("Button", nil, scrollChild)
    row:SetSize(ROW_WIDTH, ROW_HEIGHT)
    row:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, 0)
    row:RegisterForClicks("LeftButtonUp", "RightButtonUp")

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

    -- The name is plain text: left click anywhere on the row selects
    -- the driver, and right click opens the Whisper context menu
    -- (OpenRowContextMenu). RefreshFind loads the whisper address
    -- onto the row.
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
            SelectMage(row.mageName)
        end))
        hover:Hide()
        local price = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
        price:SetPoint("LEFT", icon, "RIGHT", 2, 0)
        price:SetJustifyH("LEFT")
        price:Hide()
        row.cells[#row.cells + 1] = { icon = icon, hover = hover, price = price }
    end

    -- The driver's beacon note (MUB-36): single line, truncated to the
    -- column; RefreshFind hides it when the listing carries no note.
    row.noteText = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.noteText:SetPoint("LEFT", row, "LEFT", NOTE_COL_X, 0)
    row.noteText:SetWidth(NOTE_COL_WIDTH)
    row.noteText:SetWordWrap(false)
    row.noteText:SetJustifyH("LEFT")
    row.noteText:Hide()

    -- The driver's average rating: the bundled star beside the score, the
    -- same pair the Favorites rows draw. Every listing row carries the
    -- pair - a rated driver's star goes gold beside the average, an
    -- unrated one dims the star grey beside a "No rating" label;
    -- RefreshFind fills the tint and the text. The icon centers on the
    -- 26px row and the text centers on the icon, one vertical line.
    row.ratingIcon = row:CreateTexture(nil, "ARTWORK")
    row.ratingIcon:SetSize(RATING_ICON_SIZE, RATING_ICON_SIZE)
    row.ratingIcon:SetPoint("TOPLEFT", row, "TOPLEFT", RATING_COL_X, -(ROW_HEIGHT - RATING_ICON_SIZE) / 2)
    row.ratingIcon:SetTexture(ConstantsMod.StarIcon)
    row.ratingIcon:Hide()
    row.ratingText = row:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    row.ratingText:SetPoint("LEFT", row.ratingIcon, "RIGHT", 4, 0)
    row.ratingText:SetJustifyH("LEFT")
    row.ratingText:Hide()

    -- Favorite toggle: the chocolate-box icon left-aligned on the Favorite
    -- column, past the last portal cell, so the icon sits under its header
    -- like every other cell. Natural tint when the driver is a favorite,
    -- dim grey when not; RefreshFind re-syncs the tint and the tooltip,
    -- and the click writes Services.ToggleFavorite. The child button
    -- consumes the click, so toggling a favorite does not also select the
    -- driver.
    row.favButton = CreateFrame("Button", nil, row)
    row.favButton:SetSize(20, 20)
    row.favButton:SetPoint("TOPLEFT", row, "TOPLEFT", FAV_COL_X, -(ROW_HEIGHT - 20) / 2)
    row.favButton:RegisterForClicks("LeftButtonUp")
    row.favIcon = row.favButton:CreateTexture(nil, "ARTWORK")
    row.favIcon:SetSize(20, 20)
    row.favIcon:SetPoint("CENTER", row.favButton, "CENTER")
    row.favIcon:SetTexture(ConstantsMod.FavoriteIcon)
    row.favButton:SetScript("OnClick", SafeClick(function(self)
        if self.mageName then ServicesMod.ToggleFavorite(self.mageName) end
    end))

    row.border = AddSelectionBorder(row, ROW_WIDTH, ROW_HEIGHT)
    row:SetScript("OnClick", SafeClick(function(self, button)
        -- A click with no button argument (the harness drives bare
        -- OnClick calls) reads as a left click.
        if button == "RightButton" then
            OpenRowContextMenu(self)
        else
            SelectMage(self.mageName)
        end
    end))
    return row
end

-- Built once from UI:Show() through the addTab closure, which registers
-- the tab and returns its content frame.
function UI:BuildFindTab(addTab)
    local tabIcons = ConstantsMod.TabIcons
    local find = addTab("find", "Find a Portal", tabIcons.Find)
    self.findFrame = find
    -- Geometry for this appearance, read once at build time. Modern
    -- widens the list, grows the rows and moves the request card to a
    -- window-absolute top; Default keeps the file-local defaults.
    local modern = AppearanceMod.IsModern()
    local geo = LayoutMod.CurrentGeometry()
    LIST_WIDTH, LIST_VIEWPORT, ROW_PITCH, ROW_HEIGHT = geo.FindListWidth, geo.FindViewport, geo.FindRowPitch, geo.FindRowHeight
    ROW_WIDTH = LIST_WIDTH
    -- Sidebar narrows the list to 1032: compress the note column and
    -- pull Rating/Favorite in so every column stays on the row.
    if LIST_WIDTH < 1150 then
        NOTE_COL_X, NOTE_COL_WIDTH = 730, 150
        RATING_COL_X, FAV_COL_X = 880, 972
    end
    -- Modern geometry reports the request card window-absolute; the tab
    -- frame starts at window y 100, so convert to tab-relative.
    REQUEST_BOX_TOP, REQUEST_BOX_HEIGHT = (modern and -(geo.FindRequestCardTop - 100) or geo.FindRequestCardTop), geo.FindRequestCardHeight

    -- The status row reads as one labelled line (MUB-63) on the left:
    -- the golden "MuberNet Status:" label at the status font size, the
    -- state value right of it, and the Connect/Disconnect toggle right
    -- of the value. The presence circle anchors RIGHT-to-LEFT on the
    -- label: the label's LEFT edge midpoint is its vertical centre, so
    -- the circle stays centred at any font height. The label
    -- auto-sizes to its text; the value reserves the longest connected
    -- string's width (STATUS_VALUE_WIDTH) instead, so the toggle right
    -- of it never moves between states.
    self.muberNetLabel = AddHeader(find, "MuberNet Status:", 37, -6, nil)
    self.statusDot = find:CreateTexture(nil, "ARTWORK")
    self.statusDot:SetSize(19, 19)
    self.statusDot:SetPoint("RIGHT", self.muberNetLabel, "LEFT", -6, 0)
    self.statusText = CreateLabel(find, "Not connected to MuberNet", 0, 0, STATUS_VALUE_WIDTH, "GameFontNormal")
    self.statusText:ClearAllPoints()
    self.statusText:SetPoint("LEFT", self.muberNetLabel, "RIGHT", 6, 0)
    self.connectButton = CreateButton(find, "Disconnect", 0, 0, 110, 24, function()
        if TransportMod.OnNetwork() then
            NS.Mod("Core.Commands").Disconnect()
        else
            NS.Mod("Core.Commands").Connect()
        end
    end, "Disconnect from MuberNet: stop all Muber traffic and stop offering portals. Reconnect here; offering restarts only from My Portals.")
    self.connectButton:ClearAllPoints()
    self.connectButton:SetPoint("LEFT", self.statusText, "RIGHT", 10, 0)
    if modern then
        -- Three bands (Appendix A.2): the status row above, row 1 with
        -- the search field, destination chips and Scan on one 40px
        -- line, row 2 with Price, the two checks and Rating chained
        -- from the left margin. Same controls and state as Default.
        self.scanButton = CreateButton(find, "Scan", geo.ContentWidth - 88, -42, 76, 40, function() ServicesMod.ScanForMages() end,
            "Ask the network for Drivers offering portals.")
        self.findFilter = nil
        self.filterButtons = {}
        self.findSearchEdit = CreateFrame("EditBox", nil, find, "InputBoxTemplate")
        self.findSearchEdit:SetSize(494, 40)
        self.findSearchEdit:SetPoint("TOPLEFT", find, "TOPLEFT", 12, -42)
        self.findSearchEdit:SetAutoFocus(false)
        self.findSearchEdit:SetMaxLetters(48)
        self.findSearchEdit:SetScript("OnEditFocusLost", SafeClick(function(self)
            UI.findSearchQuery = self:GetText()
            UI:Refresh()
        end))
        self.findSearchEdit:SetScript("OnTextChanged", SafeClick(function(self)
            UI.findSearchQuery = self:GetText()
            UI:Refresh()
        end))
        self.findSearchEdit:SetScript("OnEnterPressed", SafeClick(function(self)
            UI.findSearchQuery = self:GetText()
            UI:Refresh()
            self:ClearFocus()
        end))
        SetControlTooltip(self.findSearchEdit, "Search drivers by name or zone.")
        local chipX = 612
        local allButton = CreateButton(find, "All", chipX, -42, 40, 40, function()
            UI.findFilter = nil
            UI:Refresh()
        end, "Show every Driver, regardless of destination.")
        chipX = chipX + 46
        self.filterButtons[#self.filterButtons + 1] = {
            code = nil, button = allButton, border = AddSelectionBorder(allButton, 40, 40),
        }
        for _, portal in ipairs(ConstantsMod.Portals) do
            if portal.faction == UtilMod.Faction() then
                local button = CreateFrame("Button", nil, find)
                button:SetSize(40, 40)
                button:SetPoint("TOPLEFT", find, "TOPLEFT", chipX, -42)
                button:RegisterForClicks("LeftButtonUp")
                local icon = button:CreateTexture(nil, "ARTWORK")
                icon:SetSize(24, 24)
                icon:SetPoint("CENTER", button, "CENTER")
                icon:SetTexture(portal.icon)
                local code = portal.code
                button:SetScript("OnClick", SafeClick(function()
                    UI.findFilter = code
                    local key = UI.selectedMage and UtilMod.NameKey(UI.selectedMage)
                    local listing = key and NS.State.listings[key]
                    if listing and listing.prices and listing.prices[code] ~= nil then
                        UI.selectedPortal = code
                    end
                    UI:Refresh()
                end))
                SetControlTooltip(button, "Show only Drivers offering a portal to " .. portal.name .. ".")
                self.filterButtons[#self.filterButtons + 1] = {
                    code = code, button = button, border = AddSelectionBorder(button, 40, 40),
                    icon = icon,
                }
                chipX = chipX + 46
            end
        end
        -- Row 2, chained from the left margin on one 24px line.
        local priceLabel = AddHeader(find, "Price", 12, -88, nil)
        self.priceLabel = priceLabel
        self.priceDropdown = BuildFilterDropdown(find, priceLabel, 6, -88, 110,
            { { key = "Any", label = "Any" }, { key = "Free", label = "Free" }, { key = "1", label = "<=1g" }, { key = "2", label = "<=2g" } },
            function() return (MuberDB and MuberDB.settings and MuberDB.settings.findPriceFilter) or "Any" end,
            function(key) MuberDB.settings.findPriceFilter = key; UI:Refresh() end,
            "Filter drivers by price: Any, Free, or at most 1g / 2g.")
        self.findHereOnlyCheck = CreateFrame("CheckButton", nil, find, "UICheckButtonTemplate")
        self.findHereOnlyCheck:SetSize(24, 24)
        self.findHereOnlyCheck:ClearAllPoints()
        self.findHereOnlyCheck:SetPoint("LEFT", self.priceDropdown.button, "RIGHT", 12, 0)
        self.findHereOnlyCheck:SetPoint("TOP", find, "TOP", 0, -88)
        self.findHereOnlyCheck:SetScript("OnClick", SafeClick(function()
            UI.findHereOnly = not UI.findHereOnly
            UI:Refresh()
        end))
        SetControlTooltip(self.findHereOnlyCheck, "Show only Drivers in your current zone.")
        self.findHereOnlyLabel = CreateLabel(find, "In your zone only", 0, 0, 110, "GameFontHighlight")
        self.findHereOnlyLabel:ClearAllPoints()
        self.findHereOnlyLabel:SetPoint("LEFT", self.findHereOnlyCheck, "RIGHT", 4, 0)
        self.findFavFirstCheck = CreateFrame("CheckButton", nil, find, "UICheckButtonTemplate")
        self.findFavFirstCheck:SetSize(24, 24)
        self.findFavFirstCheck:ClearAllPoints()
        self.findFavFirstCheck:SetPoint("LEFT", self.findHereOnlyLabel, "RIGHT", 6, 0)
        self.findFavFirstCheck:SetPoint("TOP", find, "TOP", 0, -88)
        self.findFavFirstCheck:SetScript("OnClick", SafeClick(function()
            UI.findFavoritesFirst = not UI.findFavoritesFirst
            UI:Refresh()
        end))
        SetControlTooltip(self.findFavFirstCheck, "List favorite drivers before everyone else.")
        self.findFavFirstLabel = CreateLabel(find, "Favorites first", 0, 0, 120, "GameFontHighlight")
        self.findFavFirstLabel:ClearAllPoints()
        self.findFavFirstLabel:SetPoint("LEFT", self.findFavFirstCheck, "RIGHT", 4, 0)
        self.ratingLabel = AddHeader(find, "Rating", 0, 0, nil)
        self.ratingLabel:ClearAllPoints()
        -- LEFT only: the label's midpoint rides the 24px check row
        -- beside it (a second TOP anchor would lift it off the row).
        self.ratingLabel:SetPoint("LEFT", self.findFavFirstLabel, "RIGHT", 12, 0)
        self.ratingDropdown = BuildFilterDropdown(find, self.ratingLabel, 6, -88, 90,
            { { key = "Any", label = "Any" }, { key = "4", label = "4+" }, { key = "3", label = "3+" } },
            function() return UI.findRatingFilter or "Any" end,
            function(key) UI.findRatingFilter = key; UI:Refresh() end,
            "Filter drivers by average rating.")
    else
        self.scanButton = CreateButton(find, "Scan", CONTENT_WIDTH - 88, -36, 76, 24, function() ServicesMod.ScanForMages() end,
            "Ask the network for Drivers offering portals.")

        -- Destination filter: "All" plus one city icon button per own-faction
        -- portal. Exactly one is selected (gold border); the choice is not
        -- saved and the window always opens on "All". The gold "Filters:" label
        -- names the row and left-aligns with the table headers at x=12 (the
        -- Mage column), so the row starts at the header margin with no indent
        -- (MUB-8). The label text centres on the 24px button row (its top edge
        -- sits 6px above the row centre for the GameFontNormal height), and the
        -- buttons chain right of it: All 6px off the label, every city 6px off
        -- the previous button, so the row keeps its pitch at any label width.
        -- The separate TOP anchor holds every button on the row's top edge.
        self.findFilter = nil
        self.filterButtons = {}
        self.filterLabel = AddHeader(find, "Filters:", 12, -42, nil)
        local allButton = CreateButton(find, "All", 0, 0, 40, 24, function()
            UI.findFilter = nil
            UI:Refresh()
        end, "Show every Driver, regardless of destination.")
        allButton:ClearAllPoints()
        allButton:SetPoint("LEFT", self.filterLabel, "RIGHT", 6, 0)
        allButton:SetPoint("TOP", find, "TOP", 0, -36)
        self.filterButtons[#self.filterButtons + 1] = {
            code = nil, button = allButton, border = AddSelectionBorder(allButton, 40, 24),
        }
        for _, portal in ipairs(ConstantsMod.Portals) do
            if portal.faction == UtilMod.Faction() then
                -- The city button carries its portal code beside the icon
                -- (MUB-84): the beta.5 playtest asked the filters to read their
                -- destination without hovering for the tooltip. The button widens
                -- to fit the 16px icon, a gap and the code; the icon sits left and
                -- the label right of it, both centred on the 24px row, so nothing
                -- overlaps or cramps and the chain keeps its 6px pitch.
                local button = CreateFrame("Button", nil, find)
                button:SetSize(50, 24)
                local prev = self.filterButtons[#self.filterButtons].button
                button:SetPoint("LEFT", prev, "RIGHT", 6, 0)
                button:SetPoint("TOP", find, "TOP", 0, -36)
                button:RegisterForClicks("LeftButtonUp")
                local icon = button:CreateTexture(nil, "ARTWORK")
                icon:SetSize(16, 16)
                icon:SetPoint("LEFT", button, "LEFT", 3, 0)
                icon:SetTexture(portal.icon)
                local label = button:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
                label:SetPoint("LEFT", icon, "RIGHT", 3, 0)
                label:SetJustifyH("LEFT")
                label:SetText(portal.code)
                local code = portal.code
                button:SetScript("OnClick", SafeClick(function()
                    -- Selecting a city filters the list and preselects the
                    -- city in the request panel for the current selection.
                    UI.findFilter = code
                    local key = UI.selectedMage and UtilMod.NameKey(UI.selectedMage)
                    local listing = key and NS.State.listings[key]
                    if listing and listing.prices and listing.prices[code] ~= nil then
                        UI.selectedPortal = code
                    end
                    UI:Refresh()
                end))
                SetControlTooltip(button, "Show only Drivers offering a portal to " .. portal.name .. ".")
                self.filterButtons[#self.filterButtons + 1] = {
                    code = code, button = button, border = AddSelectionBorder(button, 50, 24),
                    icon = icon, label = label,
                }
            end
        end

        -- Single filter row, chained right of the city buttons on one 24px
        -- line: the search field with its label, the price dropdown, the
        -- two checkboxes and the rating dropdown. One row means nothing
        -- overlaps or clips. The price filter persists in MuberDB.settings
        -- (findPriceFilter); the search text and the checkboxes and rating
        -- are runtime-only, so the window always opens with a clear search.
        self.searchLabel = AddHeader(find, "Search", 0, 0, nil)
        self.searchLabel:ClearAllPoints()
        self.searchLabel:SetPoint("LEFT", self.filterButtons[#self.filterButtons].button, "RIGHT", 14, 0)
        self.searchLabel:SetPoint("TOP", find, "TOP", 0, -42)
        self.findSearchEdit = CreateFrame("EditBox", nil, find, "InputBoxTemplate")
        self.findSearchEdit:SetSize(200, 24)
        self.findSearchEdit:ClearAllPoints()
        self.findSearchEdit:SetPoint("LEFT", self.searchLabel, "RIGHT", 6, 0)
        self.findSearchEdit:SetPoint("TOP", find, "TOP", 0, -36)
        self.findSearchEdit:SetAutoFocus(false)
        self.findSearchEdit:SetMaxLetters(48)
        self.findSearchEdit:SetScript("OnEditFocusLost", SafeClick(function(self)
            UI.findSearchQuery = self:GetText()
            UI:Refresh()
        end))
        self.findSearchEdit:SetScript("OnTextChanged", SafeClick(function(self)
            UI.findSearchQuery = self:GetText()
            UI:Refresh()
        end))
        self.findSearchEdit:SetScript("OnEnterPressed", SafeClick(function(self)
            UI.findSearchQuery = self:GetText()
            UI:Refresh()
            self:ClearFocus()
        end))
        SetControlTooltip(self.findSearchEdit, "Search drivers by name or zone.")

        local priceLabel = AddHeader(find, "Price", 0, 0, nil)
        priceLabel:ClearAllPoints()
        priceLabel:SetPoint("LEFT", self.findSearchEdit, "RIGHT", 12, 0)
        priceLabel:SetPoint("TOP", find, "TOP", 0, -42)
        self.priceDropdown = BuildFilterDropdown(find, priceLabel, 6, -36, 110,
            { { key = "Any", label = "Any" }, { key = "Free", label = "Free" }, { key = "1", label = "<=1g" }, { key = "2", label = "<=2g" } },
            function() return (MuberDB and MuberDB.settings and MuberDB.settings.findPriceFilter) or "Any" end,
            function(key) MuberDB.settings.findPriceFilter = key; UI:Refresh() end,
            "Filter drivers by price: Any, Free, or at most 1g / 2g.")

        -- In-your-zone-only toggle: hides the Elsewhere group entirely.
        self.findHereOnlyCheck = CreateFrame("CheckButton", nil, find, "UICheckButtonTemplate")
        self.findHereOnlyCheck:SetSize(24, 24)
        self.findHereOnlyCheck:ClearAllPoints()
        self.findHereOnlyCheck:SetPoint("LEFT", self.priceDropdown.button, "RIGHT", 12, 0)
        self.findHereOnlyCheck:SetPoint("TOP", find, "TOP", 0, -36)
        self.findHereOnlyCheck:SetScript("OnClick", SafeClick(function()
            UI.findHereOnly = not UI.findHereOnly
            UI:Refresh()
        end))
        SetControlTooltip(self.findHereOnlyCheck, "Show only Drivers in your current zone.")
        local hereOnlyLabel = CreateLabel(find, "In your zone only", 0, 0, 110, "GameFontHighlight")
        hereOnlyLabel:ClearAllPoints()
        hereOnlyLabel:SetPoint("LEFT", self.findHereOnlyCheck, "RIGHT", 4, 0)
        self.findHereOnlyLabel = hereOnlyLabel

        self.findFavFirstCheck = CreateFrame("CheckButton", nil, find, "UICheckButtonTemplate")
        self.findFavFirstCheck:SetSize(24, 24)
        self.findFavFirstCheck:ClearAllPoints()
        self.findFavFirstCheck:SetPoint("LEFT", hereOnlyLabel, "RIGHT", 6, 0)
        self.findFavFirstCheck:SetPoint("TOP", find, "TOP", 0, -36)
        self.findFavFirstCheck:SetScript("OnClick", SafeClick(function()
            UI.findFavoritesFirst = not UI.findFavoritesFirst
            UI:Refresh()
        end))
        SetControlTooltip(self.findFavFirstCheck, "List favorite drivers before everyone else.")
        local favFirstLabel = CreateLabel(find, "Favorites first", 0, 0, 120, "GameFontHighlight")
        favFirstLabel:ClearAllPoints()
        favFirstLabel:SetPoint("LEFT", self.findFavFirstCheck, "RIGHT", 4, 0)
        self.findFavFirstLabel = favFirstLabel

        self.ratingLabel = AddHeader(find, "Rating", 0, 0, nil)
        self.ratingLabel:ClearAllPoints()
        self.ratingLabel:SetPoint("LEFT", favFirstLabel, "RIGHT", 12, 0)
        self.ratingLabel:SetPoint("TOP", find, "TOP", 0, -42)
        self.ratingDropdown = BuildFilterDropdown(find, self.ratingLabel, 6, -36, 90,
            { { key = "Any", label = "Any" }, { key = "4", label = "4+" }, { key = "3", label = "3+" } },
            function() return UI.findRatingFilter or "Any" end,
            function(key) UI.findRatingFilter = key; UI:Refresh() end,
            "Filter drivers by average rating.")
    end

    -- Column headers over the list, yellow, with a hairline divider
    -- between the header row and the first listing. Each header anchors
    -- at the list margin (12, the scroll frame's x) plus its column x, so
    -- the header text starts at the same absolute x as the cells below.
    -- The section headers ("In your zone" / "Elsewhere") render inside
    -- the scroll child above each group, below these.
    local headerY = modern and -124 or -66
    self.findHeaders = {
        AddHeader(find, "Mage", 12 + NAME_COL_X, headerY, NAME_COL_WIDTH),
        AddHeader(find, "Zone", 12 + ZONE_COL_X, headerY, ZONE_COL_WIDTH),
        AddHeader(find, "Portals", 12 + PORTAL_COL_X, headerY, 200),
        AddHeader(find, "Note", 12 + NOTE_COL_X, headerY, NOTE_COL_WIDTH),
        AddHeader(find, "Rating", 12 + RATING_COL_X, headerY, 80),
        -- Favorite over the toggle column: the header reaches the x=1240
        -- right margin.
        AddHeader(find, "Favorite", 12 + FAV_COL_X, headerY, 60),
    }
    local findHeaderDivider = find:CreateTexture(nil, "ARTWORK")
    findHeaderDivider:SetSize(LIST_WIDTH, 1)
    -- The divider sits 16px below the header top edge (4px of clearance
    -- under the taller GameFontNormal header box), and the first data row
    -- starts 6px below the divider: the standard table gap.
    findHeaderDivider:SetPoint("TOPLEFT", find, "TOPLEFT", 12, modern and -132 or -82)
    local hairline = ThemeMod.Hairline()
    findHeaderDivider:SetColorTexture(hairline[1], hairline[2], hairline[3], hairline[4])
    self.findHeaderDivider = findHeaderDivider

    -- The driver list lives in a scroll frame so any listing count is
    -- reachable. The template ships wheel handlers but the client only
    -- dispatches wheel events to frames that opt in, so enable it once
    -- here, at creation time.
    local mageScroll = CreateFrame("ScrollFrame", nil, find, "UIPanelScrollFrameTemplate")
    mageScroll:SetSize(LIST_WIDTH, LIST_VIEWPORT)
    mageScroll:SetPoint("TOPLEFT", find, "TOPLEFT", 12, modern and -138 or -89)
    mageScroll:EnableMouseWheel(true)
    local mageScrollChild = CreateFrame("Frame", nil, mageScroll)
    mageScroll:SetScrollChild(mageScrollChild)
    mageScrollChild:SetSize(LIST_WIDTH, ROW_PITCH)
    self.mageScroll = mageScroll
    self.mageScrollChild = mageScrollChild
    self.findSectionHeaders = {}
    if LayoutMod.CurrentName() == "Cards" then
        -- The grid starts below the filter rows and stops above the
        -- fixed request card (window 492 in Modern, REQUEST_BOX_TOP
        -- in Default), so the request card never scrolls away.
        if modern then
            mageScroll:SetSize(LIST_WIDTH, 262)
            mageScroll:ClearAllPoints()
            mageScroll:SetPoint("TOPLEFT", find, "TOPLEFT", 12, -118)
        else
            mageScroll:SetSize(LIST_WIDTH, -REQUEST_BOX_TOP - 98 - 12)
            mageScroll:ClearAllPoints()
            mageScroll:SetPoint("TOPLEFT", find, "TOPLEFT", 12, -98)
        end
        for _, header in ipairs(self.findHeaders) do header:Hide() end
        self.findHeaderDivider:Hide()
    end
    if LayoutMod.CurrentName() == "Split" then
        -- Master pane 444 wide below the filter rows; the detail pane
        -- (built below, after the request box) takes x 460 onward.
        local paneTop, paneHeight = modern and -156 or -80
        paneHeight = modern and 444 or 552
        mageScroll:SetSize(444, paneHeight)
        mageScroll:ClearAllPoints()
        mageScroll:SetPoint("TOPLEFT", find, "TOPLEFT", 12, paneTop)
        for _, header in ipairs(self.findHeaders) do header:Hide() end
        self.findHeaderDivider:Hide()
        if modern then
            -- Destination chips move into a 32px row at the top of the
            -- master pane; row 2 shifts below them, still full width.
            for index, entry in ipairs(self.filterButtons) do
                entry.button:ClearAllPoints()
                entry.button:SetPoint("TOPLEFT", find, "TOPLEFT", 12 + (index - 1) * 46, -88)
                entry.button:SetSize(40, 32)
            end
            if self.priceLabel then
                self.priceLabel:ClearAllPoints()
                self.priceLabel:SetPoint("TOPLEFT", find, "TOPLEFT", 12, -126)
            end
            if self.priceDropdown and self.priceDropdown.button then
                self.priceDropdown.button:ClearAllPoints()
                self.priceDropdown.button:SetPoint("LEFT", self.priceLabel, "RIGHT", 6, 0)
                self.priceDropdown.button:SetPoint("TOP", find, "TOP", 0, -126)
            end
            if self.findHereOnlyCheck and self.priceDropdown then
                self.findHereOnlyCheck:ClearAllPoints()
                self.findHereOnlyCheck:SetPoint("LEFT", self.priceDropdown.button, "RIGHT", 12, 0)
                self.findHereOnlyCheck:SetPoint("TOP", find, "TOP", 0, -126)
            end
            if self.findFavFirstCheck and self.findHereOnlyLabel then
                self.findFavFirstCheck:ClearAllPoints()
                self.findFavFirstCheck:SetPoint("LEFT", self.findHereOnlyLabel, "RIGHT", 6, 0)
                self.findFavFirstCheck:SetPoint("TOP", find, "TOP", 0, -126)
            end
        end
        self.splitPaneTop, self.splitPaneHeight = paneTop, paneHeight
    end

    -- Rows are children of the scroll child and are created on demand by
    -- RefreshFind() (CreateMageRow above), so the pool covers any count.
    self.mageRows = {}
    self.findVisible = {}

    -- Re-centered on the 340px viewport ((89 + 429) / 2 = 259):
    -- the empty message reads in the larger highlight font; the rest of the
    -- tab keeps the small font.
    self.emptyState = CreateLabel(find,
        "No Drivers are offering portals right now. Click Scan to ask the network.",
        12, -259, LIST_WIDTH, "GameFontHighlight")
    self.emptyState:SetJustifyH("CENTER")
    self.emptyState:SetShown(false)

    -- The request box (MUB-51/MUB-54): the hairline border around the whole
    -- request section. It spans the header through the rate row, which sits
    -- inside the box. Always shown: the section always carries the
    -- no-selection hint, so there is no state where the box would be empty.
    -- MUB-54 insets everything inside the box by 12px so the content clears
    -- the border.
    -- Modern request card internals shift +62 with the box top.
    if modern then PORTAL_ROW_TOP = -436 end
    -- The border reads the theme panel-border token at build time, so
    -- a theme rebuild (UI:Rebuild) repaints it like every other panel;
    -- the fill follows Theme.PanelFill the same way.
    self.requestBox = WidgetsMod.CreateBoxedPanel(find, 12, REQUEST_BOX_TOP,
        LIST_WIDTH, REQUEST_BOX_HEIGHT, ThemeMod.PanelBorder())

    -- Request panel inside the box, inset 12px from the border.
    -- The driver line is the card's first inner row, 12px below the
    -- card top (Modern -392, Default -462): same offset in both.
    self.selectedInfo = CreateLabel(find, "Select a Driver above to request a portal.", 24, REQUEST_BOX_TOP - 12, 430, "GameFontHighlight")
    -- Two gold column headings under the driver line, one per request
    -- column (the same AddHeader gold as the Filter and column labels).
    -- They only make sense once a driver is selected, so they start
    -- hidden and RefreshFind toggles them with the selection.
    self.portalHeading = AddHeader(find, "Portal", 24, modern and -416 or -478, 120)
    self.portalHeading:Hide()
    self.eatsHeading = AddHeader(find, "Muber Eats", EATS_COLUMN_X, modern and -416 or -478, 120)
    self.eatsHeading:Hide()
    -- The vertical hairline between the portal rows and the Muber Eats
    -- column, spanning the rows like the My Portals divider.
    local requestColumnDivider = find:CreateTexture(nil, "ARTWORK")
    requestColumnDivider:SetSize(1, PORTAL_ROW_PITCH * 2 + 24)
    requestColumnDivider:SetPoint("TOPLEFT", find, "TOPLEFT", EATS_COLUMN_X - 14, PORTAL_ROW_TOP)
    local dividerHairline = ThemeMod.Hairline()
    requestColumnDivider:SetColorTexture(dividerHairline[1], dividerHairline[2], dividerHairline[3], dividerHairline[4])
    requestColumnDivider:Hide()
    self.requestColumnDivider = requestColumnDivider

    -- Portal check rows, one per portal the selected listing offers
    -- (max 3), top to down. Checking one deselects the others; the
    -- tooltip rides on the check itself.
    self.requestPortalRows = {}
    for index = 1, PORTAL_MAX do
        local check = CreateFrame("CheckButton", nil, find, "UICheckButtonTemplate")
        check:SetSize(24, 24)
        check:SetPoint("TOPLEFT", find, "TOPLEFT", 24, PORTAL_ROW_TOP - (index - 1) * PORTAL_ROW_PITCH)
        check:SetScript("OnClick", SafeClick(function(self)
            if not self.portalCode then return end
            UI.selectedPortal = (UI.selectedPortal == self.portalCode) and nil or self.portalCode
            UI:Refresh()
        end))
        local icon = find:CreateTexture(nil, "ARTWORK")
        icon:SetSize(24, 24)
        icon:SetPoint("LEFT", check, "RIGHT", 8, 0)
        local label = CreateLabel(find, "", 0, 0, 230, "GameFontHighlight")
        label:ClearAllPoints()
        label:SetPoint("LEFT", icon, "RIGHT", 8, 0)
        check:Hide()
        icon:Hide()
        label:Hide()
        self.requestPortalRows[#self.requestPortalRows + 1] = {
            check = check, icon = icon, label = label, portalCode = nil,
        }
    end

    -- The requester pays the listing's advertised price, so the
    -- request button carries the destination alone, riding the driver
    -- line at the top of the box right of the driver name. It stays
    -- hidden with no driver selected and disabled until a portal check
    -- is ticked: food and
    -- water alone never enable it. The OnClick guard below stays as
    -- defense for every path a disabled button could still take.
    self.requestButton = CreateButton(find, "Request Portal", 470, REQUEST_BOX_TOP - 12, 140, 26, function()
        if UI.selectedMage and UI.selectedPortal then
            -- The ticked muberEats ride as the request flag.
            -- Only shown checks contribute (RefreshFind clears a hidden
            -- check's flag), so a stale tick can never ride.
            local muberEats
            if UI.findFood and UI.findWater then muberEats = "FW"
            elseif UI.findFood then muberEats = "F"
            elseif UI.findWater then muberEats = "W" end
            ServicesMod.RequestPortal(UI.selectedMage, UI.selectedPortal, muberEats)
        end
    end, nil, true)
    self.requestButton:SetEnabled(false)
    -- Hidden until a driver is selected (RefreshFind shows it, disabled,
    -- for a selection with no portal checked yet).
    self.requestButton:Hide()

    -- The Muber Eats request row. Each check shows only when the
    -- selected Driver offers that Muber Eats (RefreshFind gates on the
    -- listing) and the label carries the offered price. Built hidden so a
    -- client with no selection never shows a stale row; the click toggles
    -- the rider-side flag and re-syncs through RefreshFind.
    -- The Muber Eats checks live in the right column, same row shape as
    -- the portal rows: check, icon, label. RefreshFind packs the offered
    -- checks from the first row, so a lone water takes the top row.
    self.foodCheck = CreateFrame("CheckButton", nil, find, "UICheckButtonTemplate")
    self.foodCheck:SetSize(24, 24)
    self.foodCheck:SetPoint("TOPLEFT", find, "TOPLEFT", EATS_COLUMN_X, PORTAL_ROW_TOP)
    self.foodCheck:SetScript("OnClick", SafeClick(function()
        UI.findFood = not UI.findFood
        UI:Refresh()
    end))
    SetControlTooltip(self.foodCheck, "Request conjured food with the portal.")
    -- The find* prefix keeps these handles distinct from the My
    -- Portals offer row's foodIcon/foodLabel/waterIcon/waterLabel. Both
    -- tabs once wrote the same four names, so the My Portals build (last)
    -- left the handles pointing at its own widgets and RefreshFind's hide
    -- branch hid the My Portals offer icons whenever no listing was
    -- selected - the missing-icons bug this naming prevents.
    self.findFoodIcon = find:CreateTexture(nil, "ARTWORK")
    self.findFoodIcon:SetSize(24, 24)
    self.findFoodIcon:SetPoint("LEFT", self.foodCheck, "RIGHT", 8, 0)
    self.findFoodIcon:SetTexture(ConstantsMod.MuberEatsIcons.Food)
    self.findFoodLabel = CreateLabel(find, "", 0, 0, 140, "GameFontHighlight")
    self.findFoodLabel:ClearAllPoints()
    self.findFoodLabel:SetPoint("LEFT", self.findFoodIcon, "RIGHT", 8, 0)
    self.waterCheck = CreateFrame("CheckButton", nil, find, "UICheckButtonTemplate")
    self.waterCheck:SetSize(24, 24)
    self.waterCheck:SetPoint("TOPLEFT", find, "TOPLEFT", EATS_COLUMN_X, PORTAL_ROW_TOP - PORTAL_ROW_PITCH)
    self.waterCheck:SetScript("OnClick", SafeClick(function()
        UI.findWater = not UI.findWater
        UI:Refresh()
    end))
    SetControlTooltip(self.waterCheck, "Request conjured water with the portal.")
    self.findWaterIcon = find:CreateTexture(nil, "ARTWORK")
    self.findWaterIcon:SetSize(24, 24)
    self.findWaterIcon:SetPoint("LEFT", self.waterCheck, "RIGHT", 8, 0)
    self.findWaterIcon:SetTexture(ConstantsMod.MuberEatsIcons.Water)
    self.findWaterLabel = CreateLabel(find, "", 0, 0, 140, "GameFontHighlight")
    self.findWaterLabel:ClearAllPoints()
    self.findWaterLabel:SetPoint("LEFT", self.findWaterIcon, "RIGHT", 8, 0)
    self.foodCheck:Hide()
    self.findFoodIcon:Hide()
    self.findFoodLabel:Hide()
    self.waterCheck:Hide()
    self.findWaterIcon:Hide()
    self.findWaterLabel:Hide()
    -- The no-offer note fills the Muber Eats column's first row when the
    -- selected driver offers neither Food nor Water, so the column
    -- never reads as an empty gap.
    self.noEatsLabel = CreateLabel(find, "No Food/Water offered", EATS_COLUMN_X, PORTAL_ROW_TOP - 6, 200, "GameFontDisable")
    self.noEatsLabel:Hide()

    self.outgoingInfo = CreateLabel(find, "No portal requests sent.", 24, modern and -532 or -594, LIST_WIDTH, "GameFontHighlight")
    self.requestAgainButton = CreateButton(find, "Request again", 1100, modern and -528 or -590, 116, 22, function()
        local latest = MuberDB and MuberDB.outgoing and MuberDB.outgoing[1]
        -- Re-sends the latest request, but only while its driver is the
        -- one selected: the button is hidden otherwise, and this guard
        -- keeps a stale click from re-sending to the wrong mage.
        if latest and latest.mage and latest.portalCode and UI.selectedMage and
            UtilMod.NameKey(latest.mage) == UtilMod.NameKey(UI.selectedMage) then
            ServicesMod.RequestPortal(latest.mage, latest.portalCode, latest.muberEats)
        end
    end, "Send the same portal request again.")
    self.requestAgainButton:Hide()

    -- The rate-driver row. Five star buttons appear while any
    -- outgoing ride is Accepted and unreviewed (the same predicate
    -- Services.SendReview scans with); "Rated N/5" replaces them once the
    -- newest ride is rated. Built hidden so a fresh client never shows a
    -- stale row. The rate row sits inside the request box (box bottom
    -- -629), inset 12px from the border like every other control in the
    -- box; the stars at y=-605 end well above the content bottom.
    self.rateLabel = CreateLabel(find, "Rate the ride:", 24, modern and -554 or -616, 104, "GameFontHighlight")
    self.rateStars = {}
    -- MUB-47: the stars start dim and hovering star N colors stars
    -- 1..N back to natural. The dim is a vertex color, not alpha: the
    -- star silhouette stays fully opaque. The art is a texture child
    -- rather than the button's normal texture because SetVertexColor
    -- lives on textures, not on Buttons.
    local STAR_DIM = 0.4
    local function PaintStars(hovered)
        for index, star in ipairs(self.rateStars) do
            if index <= hovered then
                star.starTex:SetVertexColor(1, 1, 1)
            else
                star.starTex:SetVertexColor(STAR_DIM, STAR_DIM, STAR_DIM)
            end
        end
    end
    for rating = 1, 5 do
        local star = CreateFrame("Button", nil, find, nil)
        star:SetSize(20, 20)
        star:SetPoint("TOPLEFT", find, "TOPLEFT", 132 + (rating - 1) * 24, modern and -551 or -613)
        local starTex = star:CreateTexture(nil, "ARTWORK")
        starTex:SetSize(20, 20)
        starTex:SetPoint("TOPLEFT", star, "TOPLEFT")
        starTex:SetTexture(ConstantsMod.StarIcon)
        starTex:SetVertexColor(STAR_DIM, STAR_DIM, STAR_DIM)
        star.starTex = starTex
        star:RegisterForClicks("LeftButtonUp")
        star:SetScript("OnClick", SafeClick(function()
            -- SendReview refreshes the window itself on success.
            ServicesMod.SendReview(rating)
        end))
        -- The tooltip pair goes on first, then the hover paint wraps
        -- it: SetControlTooltip assigns OnEnter/OnLeave outright, so
        -- setting the paint handlers before it would lose them.
        SetControlTooltip(star, "Rate this driver " .. rating .. "/5.")
        local tooltipEnter, tooltipLeave = star:GetScript("OnEnter"), star:GetScript("OnLeave")
        star:SetScript("OnEnter", function(self, ...)
            tooltipEnter(self, ...)
            PaintStars(rating)
        end)
        star:SetScript("OnLeave", function(self, ...)
            tooltipLeave(self, ...)
            PaintStars(0)
        end)
        self.rateStars[rating] = star
        star:Hide()
    end
    self.rateRatedLabel = CreateLabel(find, "", 132, modern and -554 or -616, 300, "GameFontHighlight")
    self.rateLabel:Hide()
    self.rateRatedLabel:Hide()

    -- The manual-portal caveat (MUB-54): moved from the Network footer to
    -- the bottom of the Find tab, where a rider reads it right after the
    -- request and rate flow. Below the request box (bottom -634), on the
    -- content's left margin, inside the content bottom (-644).
    self.manualNote = CreateLabel(find,
        "Portal casting, grouping, and payment remain manual.",
        12, modern and -612 or -638, LIST_WIDTH, "GameFontDisable")
    if LayoutMod.CurrentName() == "Split" then
        -- Detail pane at x 460 (Geometry SplitDetailX), pane-relative
        -- TOPLEFT internals per spec 6.6. The Standard request box
        -- widgets hide: this pane owns the request controls in Split.
        local d = CreateFrame("Frame", nil, find)
        d:SetSize(772, self.splitPaneHeight)
        d:SetPoint("TOPLEFT", find, "TOPLEFT", 460, self.splitPaneTop)
        d.nameText = CreateLabel(d, "", 12, -12, 748, "GameFontHighlight")
        d.subText = CreateLabel(d, "", 12, -36, 748, "GameFontHighlight")
        d.ratingIcon = d:CreateTexture(nil, "ARTWORK")
        d.ratingIcon:SetSize(16, 16)
        d.ratingIcon:SetPoint("TOPLEFT", d, "TOPLEFT", 12, -58)
        d.ratingIcon:SetTexture(ConstantsMod.StarIcon)
        d.ratingText = CreateLabel(d, "", 32, -58, 100, "GameFontHighlight")
        d.hairline = d:CreateTexture(nil, "ARTWORK")
        d.hairline:SetSize(748, 1)
        d.hairline:SetPoint("TOPLEFT", d, "TOPLEFT", 12, -82)
        local hairline = ThemeMod.Hairline()
        d.hairline:SetColorTexture(hairline[1], hairline[2], hairline[3], hairline[4])
        d.portalRows = {}
        for index = 1, PORTAL_MAX do
            local check = CreateFrame("CheckButton", nil, d, "UICheckButtonTemplate")
            check:SetSize(24, 24)
            check:SetPoint("TOPLEFT", d, "TOPLEFT", 12, -110 - (index - 1) * 28)
            check:SetScript("OnClick", SafeClick(function(self)
                if not self.portalCode then return end
                UI.selectedPortal = (UI.selectedPortal == self.portalCode) and nil or self.portalCode
                UI:Refresh()
            end))
            local icon = d:CreateTexture(nil, "ARTWORK")
            icon:SetSize(24, 24)
            icon:SetPoint("LEFT", check, "RIGHT", 8, 0)
            local label = CreateLabel(d, "", 0, 0, 300, "GameFontHighlight")
            label:ClearAllPoints()
            label:SetPoint("LEFT", icon, "RIGHT", 8, 0)
            check:Hide(); icon:Hide(); label:Hide()
            d.portalRows[#d.portalRows + 1] = { check = check, icon = icon, label = label, portalCode = nil }
        end
        d.foodCheck = CreateFrame("CheckButton", nil, d, "UICheckButtonTemplate")
        d.foodCheck:SetSize(24, 24)
        d.foodCheck:SetPoint("TOPLEFT", d, "TOPLEFT", 460, -110)
        d.foodCheck:SetScript("OnClick", SafeClick(function()
            UI.findFood = not UI.findFood
            UI:Refresh()
        end))
        d.findFoodIcon = d:CreateTexture(nil, "ARTWORK")
        d.findFoodIcon:SetSize(24, 24)
        d.findFoodIcon:SetPoint("LEFT", d.foodCheck, "RIGHT", 8, 0)
        d.findFoodIcon:SetTexture(ConstantsMod.MuberEatsIcons.Food)
        d.findFoodLabel = CreateLabel(d, "", 0, 0, 200, "GameFontHighlight")
        d.findFoodLabel:ClearAllPoints()
        d.findFoodLabel:SetPoint("LEFT", d.findFoodIcon, "RIGHT", 8, 0)
        d.waterCheck = CreateFrame("CheckButton", nil, d, "UICheckButtonTemplate")
        d.waterCheck:SetSize(24, 24)
        d.waterCheck:SetPoint("TOPLEFT", d, "TOPLEFT", 460, -138)
        d.waterCheck:SetScript("OnClick", SafeClick(function()
            UI.findWater = not UI.findWater
            UI:Refresh()
        end))
        d.findWaterIcon = d:CreateTexture(nil, "ARTWORK")
        d.findWaterIcon:SetSize(24, 24)
        d.findWaterIcon:SetPoint("LEFT", d.waterCheck, "RIGHT", 8, 0)
        d.findWaterIcon:SetTexture(ConstantsMod.MuberEatsIcons.Water)
        d.findWaterLabel = CreateLabel(d, "", 0, 0, 200, "GameFontHighlight")
        d.findWaterLabel:ClearAllPoints()
        d.findWaterLabel:SetPoint("LEFT", d.findWaterIcon, "RIGHT", 8, 0)
        d.foodCheck:Hide(); d.findFoodIcon:Hide(); d.findFoodLabel:Hide()
        d.waterCheck:Hide(); d.findWaterIcon:Hide(); d.findWaterLabel:Hide()
        d.requestButton = CreateButton(d, "Request Portal", 12, -438, 188, 40, function()
            if UI.selectedMage and UI.selectedPortal then
                local muberEats
                if UI.findFood and UI.findWater then muberEats = "FW"
                elseif UI.findFood then muberEats = "F"
                elseif UI.findWater then muberEats = "W" end
                ServicesMod.RequestPortal(UI.selectedMage, UI.selectedPortal, muberEats)
            end
        end, nil, true)
        d.requestButton:SetEnabled(false)
        d.requestButton:Hide()
        self.splitDetail = d
        if self.requestBox then
            if self.requestBox.fill then self.requestBox.fill:Hide() end
            for _, border in ipairs(self.requestBox.borders or {}) do border:Hide() end
        end
        self.selectedInfo:Hide()
        self.portalHeading:Hide()
        self.eatsHeading:Hide()
        self.requestColumnDivider:Hide()
        for _, entry in ipairs(self.requestPortalRows) do
            entry.check:Hide(); entry.icon:Hide(); entry.label:Hide()
        end
        self.requestButton:Hide()
        self.foodCheck:Hide(); self.findFoodIcon:Hide(); self.findFoodLabel:Hide()
        self.waterCheck:Hide(); self.findWaterIcon:Hide(); self.findWaterLabel:Hide()
        self.rateLabel:Hide()
        for _, star in ipairs(self.rateStars or {}) do star:Hide() end
        self.rateRatedLabel:Hide()
        self.manualNote:Hide()
        self.emptyState:Hide()
    end
end

function UI:RefreshFind()
    -- Status line: the Blizzard presence circle plus the connection text.
    -- Untinted atlases (colors baked into the art) instead of the
    -- old neon SetColorTexture square; same mapping as Blizzard's
    -- SocialUIUtil presence icons. N counts every current listing and
    -- ignores the destination filter. The Connect/Disconnect toggle right
    -- of the value mirrors the channel state (MUB-63): the label and the
    -- tooltip flip with it, and the tooltip keeps explaining why network
    -- presence and portal offering are separate controls. The instance
    -- pause takes precedence over both readings: while paused
    -- inside a dungeon, raid or battleground the yellow away dot reads
    -- "temporarily off", never the red offline one, and the toggle keeps
    -- mirroring the channel, because the client stays joined while paused.
    local allListings = ServicesMod.ListingsSorted()
    if TransportMod.instancePaused then
        self.statusDot:SetAtlas(ConstantsMod.PresenceDots.Paused)
        -- Yellow, the same colour the booking rows use for Pending and
        -- Queued: the pause is a waiting state, not a failure.
        self.statusText:SetText("|cffffff00Paused - Disabled in Instances|r")
    elseif TransportMod.OnNetwork() then
        self.statusDot:SetAtlas(ConstantsMod.PresenceDots.Online)
        -- Green, the same colour the My Portals offering-state label uses
        -- for OFFERING, so both tabs read the same state the same way.
        self.statusText:SetText(ThemeMod.PositiveCode() .. "Connected " .. #allListings .. " drivers|r")
    else
        self.statusDot:SetAtlas(ConstantsMod.PresenceDots.Offline)
        self.statusText:SetText(ThemeMod.NegativeCode() .. "Disconnected|r")
    end
    -- The Modern shell pill mirrors this same reading, plain text only.
    if self.statusPillText then
        if TransportMod.instancePaused then
            self.statusPillText:SetText("Paused")
        elseif TransportMod.OnNetwork() then
            self.statusPillText:SetText("Connected " .. #allListings .. " drivers")
        else
            self.statusPillText:SetText("Disconnected")
        end
    end
    -- The Sidebar rail status line mirrors the same reading.
    if self.railStatusText then
        if TransportMod.instancePaused then
            self.railStatusText:SetText("Paused")
        elseif TransportMod.OnNetwork() then
            self.railStatusText:SetText("Connected " .. #allListings .. " drivers")
        else
            self.railStatusText:SetText("Disconnected")
        end
    end
    -- The toggle mirrors the channel state (MUB-63), including while
    -- paused: the client is still joined, so the button stays "Disconnect".
    if TransportMod.OnNetwork() then
        self.connectButton:SetText("Disconnect")
        SetControlTooltip(self.connectButton,
            "Disconnect from MuberNet: stop all Muber traffic and stop offering portals. Reconnect here; offering restarts only from My Portals.")
    else
        self.connectButton:SetText("Connect")
        SetControlTooltip(self.connectButton,
            "Connect to MuberNet: resume presence and discovery traffic. Offering stays off until you restart it on My Portals.")
    end

    -- Filter buttons: exactly one selected (gold border). The window always
    -- opens on "All" and the choice is not saved.
    for _, entry in ipairs(self.filterButtons) do
        local selected = (entry.code == self.findFilter)
        if selected then entry.border:Show() else entry.border:Hide() end
    end

    -- The list itself comes from the service so the UI never sorts or
    -- compares zones itself. The search and price filters then apply
    -- locally, and the sorted result renders as two sections:
    -- "In your zone" (the player's zone) then "Elsewhere".
    local mages = ServicesMod.ListingsForFinder(self.findFilter)
    local playerZone = UtilMod.ZoneName()
    if self.findHereOnly then
        local kept = {}
        for _, listing in ipairs(mages) do
            if listing.zone == playerZone then kept[#kept + 1] = listing end
        end
        mages = kept
    end
    -- Rating filter: a minimum average; unrated drivers drop out.
    if UI.findRatingFilter and UI.findRatingFilter ~= "Any" then
        local threshold = tonumber(UI.findRatingFilter)
        local kept = {}
        for _, listing in ipairs(mages) do
            if listing.rating and listing.rating >= threshold then kept[#kept + 1] = listing end
        end
        mages = kept
    end
    -- Favorites first: stable partition, preserving the zone/price order
    -- inside each group.
    if self.findFavoritesFirst then
        local favs, others = {}, {}
        for _, listing in ipairs(mages) do
            if ServicesMod.IsFavorite(listing.name) then favs[#favs + 1] = listing else others[#others + 1] = listing end
        end
        mages = favs
        for _, listing in ipairs(others) do mages[#mages + 1] = listing end
    end
    -- Price filter: Any / Free / at most 1g / at most 2g. Against the
    -- filtered city when one is selected, else the cheapest offer.
    local priceFilter = (MuberDB and MuberDB.settings and MuberDB.settings.findPriceFilter) or "Any"
    if priceFilter ~= "Any" then
        local limit = priceFilter == "Free" and 0 or tonumber(priceFilter)
        local kept = {}
        for _, listing in ipairs(mages) do
            local price
            if self.findFilter then price = (listing.prices or {})[self.findFilter]
            else
                for _, candidate in pairs(listing.prices or {}) do
                    if price == nil or candidate < price then price = candidate end
                end
            end
            if price ~= nil and price <= limit then kept[#kept + 1] = listing end
        end
        mages = kept
    end
    -- Search: case-insensitive, NameKey-style (spaces and dashes
    -- collapse), against name and zone.
    local query = UtilMod.NameKey(self.findSearchQuery)
    if query then
        local kept = {}
        for _, listing in ipairs(mages) do
            if (UtilMod.NameKey(listing.name) or ""):find(query, 1, true)
                or (UtilMod.NameKey(listing.zone) or ""):find(query, 1, true) then
                kept[#kept + 1] = listing
            end
        end
        mages = kept
    end
    self.findVisible = {}
    for _, listing in ipairs(mages) do self.findVisible[#self.findVisible + 1] = listing.name end

    -- The filter controls re-sync from their stored values: dropdowns
    -- show the current choice, the checkboxes show the runtime toggles.
    if self.priceDropdown then self.priceDropdown:refresh() end
    if self.ratingDropdown then self.ratingDropdown:refresh() end
    if self.findHereOnlyCheck then self.findHereOnlyCheck:SetChecked(not not self.findHereOnly) end
    if self.findFavFirstCheck then self.findFavFirstCheck:SetChecked(not not self.findFavoritesFirst) end

    -- Section headers pool (two groups at most).
    local function sectionHeader(index)
        local header = self.findSectionHeaders[index]
        if not header then
            header = CreateLabel(self.mageScrollChild, "", 0, 0, LIST_WIDTH, "GameFontNormal")
            header:SetTextColor(unpack(ThemeMod.Gold()))
            self.findSectionHeaders[index] = header
        end
        return header
    end
    local hereCount, awayCount = 0, 0
    for _, listing in ipairs(mages) do
        if listing.zone == playerZone then hereCount = hereCount + 1 else awayCount = awayCount + 1 end
    end

    local cardsMode = LayoutMod.CurrentName() == "Cards"
    local splitMode = LayoutMod.CurrentName() == "Split"
    local rowIndex, yOffset, headerIndex = 0, 0, 0
    if cardsMode then
        -- Cards grid renders instead of the table rows; the shared
        -- tail (hide unused rows/headers, size the child, selection
        -- and request box) runs below on the zeroed counters.
        yOffset = ViewsMod.RenderCards(self, mages)
    elseif splitMode then
        yOffset = ViewsMod.RenderSplit(self, mages)
    end
    local rows = self.mageRows
    local currentGroup
    if not cardsMode and not splitMode then
    for _, listing in ipairs(mages) do
        local group = listing.zone == playerZone and "here" or "away"
        if group ~= currentGroup then
            currentGroup = group
            headerIndex = headerIndex + 1
            local header = sectionHeader(headerIndex)
            header:ClearAllPoints()
            header:SetPoint("TOPLEFT", self.mageScrollChild, "TOPLEFT", 0, -yOffset)
            header:SetText((group == "here" and "In your zone (" or "Elsewhere (") .. tostring(group == "here" and hereCount or awayCount) .. ")")
            header:Show()
            yOffset = yOffset + LayoutMod.FindSectionPitch
        end
        rowIndex = rowIndex + 1
        local row = rows[rowIndex]
        if not row then
            -- Cards are created on demand so any listing count is reachable.
            row = CreateMageRow(self.mageScrollChild, rowIndex)
            rows[rowIndex] = row
        end
        row:ClearAllPoints()
        row:SetPoint("TOPLEFT", self.mageScrollChild, "TOPLEFT", 0, -yOffset)
        yOffset = yOffset + ROW_PITCH
        row.mageName = listing.name
        row:Show()
        -- Mage blue on every driver name (MUB-60): the class color marks a
        -- person wherever a list identifies one.
        row.nameText:SetText(ThemeMod.MageCode() .. UtilMod.ShortName(listing.name) .. "|r")
        -- The row's context menu whispers to the listing's address, else
        -- the display name.
        row.whisperName = listing.whisperAddress or listing.name
        row.zoneText:SetText(listing.zone or "Unknown")
        local selected = (self.selectedMage == listing.name)
        if selected then row.border:Show() else row.border:Hide() end

        -- One icon plus price per offered portal, own faction only
        -- (beacons are same-faction anyway; the check keeps injected
        -- listings honest), then Food and Water as extra cells in the
        -- same shape, packed into the first free slots.
        local slot = 0
        local function FillCell(icon, tooltip, price)
            slot = slot + 1
            local cell = row.cells[slot]
            if not cell then return end
            cell.icon:SetTexture(icon)
            cell.icon:Show()
            cell.hover:Show()
            SetControlTooltip(cell.hover, tooltip)
            if UtilMod.MuberEatsIsFree(price) then
                cell.price:SetText(ThemeMod.PositiveCode() .. "FREE|r")
            else
                cell.price:SetText(ConstantsMod.GoldCode .. UtilMod.FormatGold(price) .. "g|r")
            end
            cell.price:Show()
        end
        for _, portal in ipairs(ConstantsMod.Portals) do
            local price = listing.prices[portal.code]
            if price ~= nil and portal.faction == UtilMod.Faction() then
                FillCell(portal.icon, portal.name, price)
            end
        end
        if listing.food ~= nil then
            FillCell(ConstantsMod.MuberEatsIcons.Food, "Food", listing.food)
        end
        if listing.water ~= nil then
            FillCell(ConstantsMod.MuberEatsIcons.Water, "Water", listing.water)
        end
        for index = slot + 1, #row.cells do
            row.cells[index].icon:Hide()
            row.cells[index].hover:Hide()
            row.cells[index].price:Hide()
        end

        -- The driver's beacon note (MUB-36), truncated and hidden
        -- when the listing carries none.
        if type(listing.note) == "string" and listing.note ~= "" then
            row.noteText:SetText(TruncateNote(listing.note))
            row.noteText:Show()
        else
            row.noteText:Hide()
        end

        -- The driver's average rating (beacon field 11), shown for every
        -- listing. A driver with no reviews yet gets the star dimmed
        -- beside a "No rating" label, so a card never renders a
        -- blank rating cell.
        local rating = listing.rating
        if rating then
            row.ratingIcon:SetVertexColor(1, 1, 1)
            -- A grounded rating reads in the primary text color (white
            -- in Default, TextPrimary on Modern surfaces).
            local ratingColor = AppearanceMod.IsModern() and ThemeMod.TextPrimary() or { 1, 1, 1 }
            row.ratingText:SetTextColor(ratingColor[1], ratingColor[2], ratingColor[3])
            -- The average only: the ride count stays on the wire and in
            -- the beacon, but the row shows the score alone.
            row.ratingText:SetText(string.format("%.1f", rating))
        else
            row.ratingIcon:SetVertexColor(0.4, 0.4, 0.4)
            row.ratingText:SetTextColor(ThemeMod.DimRGB()[1], ThemeMod.DimRGB()[2], ThemeMod.DimRGB()[3])
            row.ratingText:SetText("No rating")
        end
        row.ratingIcon:Show()
        row.ratingText:Show()

        -- Favorite toggle state: natural tint when favorited, dim grey
        -- when not. The button carries the driver name for its click, and
        -- the tooltip names the action on the current state.
        local favorite = ServicesMod.IsFavorite(listing.name)
        row.favButton.mageName = listing.name
        local tint = favorite and 1 or 0.4
        row.favIcon:SetVertexColor(tint, tint, tint)
        SetControlTooltip(row.favButton, favorite
            and ("Remove " .. listing.name .. " from your favorites.")
            or ("Add " .. listing.name .. " to your favorites."))
    end
    end -- not cardsMode: the table-row pass above
    for index = rowIndex + 1, #rows do
        rows[index].mageName = nil
        rows[index].favButton.mageName = nil
        rows[index]:Hide()
    end
    for index = headerIndex + 1, #self.findSectionHeaders do
        self.findSectionHeaders[index]:Hide()
    end

    -- Size the scroll child to the used extent and clamp the offset so a
    -- shrunken list cannot leave the view scrolled past the last row.
    self.mageScrollChild:SetSize(splitMode and 444 or LIST_WIDTH, yOffset)
    self.emptyState:SetShown(#mages == 0)

    -- Clamp the offset so a shrunken list cannot leave the view
    -- scrolled past the last row.
    local scrollRange = self.mageScroll:GetVerticalScrollRange()
    if self.mageScroll:GetVerticalScroll() > scrollRange then
        self.mageScroll:SetVerticalScroll(scrollRange)
    end

    -- Selection rules: a selection whose listing expired (ListingTTL) or is
    -- hidden by the destination filter is cleared; a selected portal the
    -- listing no longer offers clears instead of falling back.
    local selectedKey = self.selectedMage and UtilMod.NameKey(self.selectedMage)
    local selected = selectedKey and NS.State.listings[selectedKey]
    -- A listing that has left the state entirely (not-found drop,
    -- goodbye, prune) clears the selection with it; only checking the
    -- present-but-expired or filter-hidden case left a stale selection
    -- behind, which kept the Request again gate matching a driver who
    -- was no longer in the list.
    if not selected and self.selectedMage then
        self.selectedMage, self.selectedPortal, self.findFood, self.findWater = nil, nil, nil, nil
    end
    if selected then
        local expired = UtilMod.Now() - (selected.seen or 0) > ConstantsMod.ListingTTLFor(selected)
        local hidden = self.findFilter and (selected.prices or {})[self.findFilter] == nil
        if expired or hidden then
            self.selectedMage, self.selectedPortal, self.findFood, self.findWater = nil, nil, nil, nil
            selected = nil
        end
    end

    if selected then
        -- One SetText for the whole line: FontStrings have no .text field
        -- (only GetText()), so appending to a previous value must go
        -- through a local, not the frame.
        local info = "Request a portal from " ..
            ThemeMod.MageCode() .. UtilMod.ShortName(self.selectedMage) .. "|r"
        -- Portals start unchecked: a check the listing no longer offers
        -- clears instead of falling back to another portal.
        if self.selectedPortal and selected.prices[self.selectedPortal] == nil then
            self.selectedPortal = nil
        end
        self.selectedInfo:SetText(info)
        -- The column headings head the choices below the driver line;
        -- they only belong there while a driver is actually selected.
        self.portalHeading:Show()
        self.eatsHeading:Show()
        self.requestColumnDivider:Show()
    else
        self.selectedInfo:SetText("Select a Driver above to request a portal.")
        self.portalHeading:Hide()
        self.eatsHeading:Hide()
        self.requestColumnDivider:Hide()
        self.selectedPortal, self.findFood, self.findWater = nil, nil, nil
    end

    -- Portal check rows: one per portal the selected listing offers
    -- (max 3), top to down. The check mirrors UI.selectedPortal and the
    -- tooltip rides on the check itself.
    local choices = selected and DestinationsForListing(selected) or {}
    for index, entry in ipairs(self.requestPortalRows) do
        local portal = choices[index]
        if portal then
            local price = selected.prices[portal.code]
            entry.check:Show()
            entry.check.portalCode = portal.code -- the OnClick reads self.portalCode
            entry.check:SetChecked(self.selectedPortal == portal.code)
            entry.icon:SetTexture(portal.icon)
            entry.icon:Show()
            entry.label:SetText(portal.name .. " (" ..
                (price == 0 and ThemeMod.PositiveCode() .. "FREE|r"
                    or (ConstantsMod.GoldCode .. UtilMod.FormatGold(price) .. "g|r")) .. ")")
            entry.label:Show()
            entry.portalCode = portal.code
            SetControlTooltip(entry.check, "Request a portal to " .. portal.name .. ".")
        else
            entry.check:Hide()
            entry.icon:Hide()
            entry.label:Hide()
            entry.portalCode = nil
            entry.check.portalCode = nil
        end
    end

    -- The Muber Eats request row. Each check shows only when the
    -- selected Driver offers that Muber Eats; a hidden check clears its flag
    -- so a stale tick can never ride a later request. The label carries the
    -- offered price ("free" or "<n>g").
    -- The find* handles are the Find request row's own widgets; the
    -- My Portals offer row's foodIcon/waterIcon are never touched here, so a
    -- Find refresh can no longer hide them.
    -- The Muber Eats column packs top to down in offer order (food,
    -- then water), like the portal rows: a lone water takes the first
    -- eats row instead of leaving the food row empty. The check
    -- re-anchors from the tab frame on every refresh; the icon and
    -- label ride on it with LEFT anchors, so the packing survives a
    -- listing that offers only one of them.
    local eatsRow = 0
    if selected and selected.food ~= nil then
        self.foodCheck:Show()
        self.findFoodIcon:Show()
        -- The offered amount rides in the shared gold; a zero price renders
        -- the soft-green FREE marker the portal prices use, so the free
        -- state never hides behind an unexplained zero.
        self.findFoodLabel:SetText("Food (" ..
            (UtilMod.MuberEatsIsFree(selected.food) and ThemeMod.PositiveCode() .. "FREE|r"
                or (ConstantsMod.GoldCode .. UtilMod.FormatGold(selected.food) .. "g|r")) .. ")")
        self.findFoodLabel:Show()
        self.foodCheck:ClearAllPoints()
        self.foodCheck:SetPoint("TOPLEFT", self.findFrame, "TOPLEFT", EATS_COLUMN_X, PORTAL_ROW_TOP - eatsRow * PORTAL_ROW_PITCH)
        eatsRow = eatsRow + 1
        -- The check mirrors the rider-side flag (the same resync pattern as
        -- the free and destination checks): the harness does not toggle on
        -- click, and a real click toggles the widget itself, so both paths
        -- converge on UI.findFood here.
        self.foodCheck:SetChecked(not not self.findFood)
    else
        self.foodCheck:Hide()
        self.findFoodIcon:Hide()
        self.findFoodLabel:Hide()
        self.findFood = nil
    end
    if selected and selected.water ~= nil then
        self.waterCheck:Show()
        self.findWaterIcon:Show()
        self.findWaterLabel:SetText("Water (" ..
            (UtilMod.MuberEatsIsFree(selected.water) and ThemeMod.PositiveCode() .. "FREE|r"
                or (ConstantsMod.GoldCode .. UtilMod.FormatGold(selected.water) .. "g|r")) .. ")")
        self.findWaterLabel:Show()
        self.waterCheck:ClearAllPoints()
        self.waterCheck:SetPoint("TOPLEFT", self.findFrame, "TOPLEFT", EATS_COLUMN_X, PORTAL_ROW_TOP - eatsRow * PORTAL_ROW_PITCH)
        self.waterCheck:SetChecked(not not self.findWater)
    else
        self.waterCheck:Hide()
        self.findWaterIcon:Hide()
        self.findWaterLabel:Hide()
        self.findWater = nil
    end
    -- A driver offering neither service gets the note in the first
    -- eats row; any offer hides it.
    if selected and selected.food == nil and selected.water == nil then
        self.noEatsLabel:Show()
    else
        self.noEatsLabel:Hide()
    end

    -- Latest outgoing request, colored by status.
    local latest = MuberDB.outgoing[1]
    if latest then
        local portal = ConstantsMod.PortalByCode[latest.portalCode]
        local color = "|cffffffff"
        if latest.status == "Pending" or latest.status == "Queued" then color = "|cffffff00"
        elseif latest.status == "Accepted" then color = ThemeMod.PositiveCode() 
        elseif latest.status == "Declined" then color = ThemeMod.NegativeCode()  end
        self.outgoingInfo:SetText("Latest request: " ..
            ThemeMod.MageCode() .. UtilMod.ShortName(latest.mage) .. "|r - " ..
            (portal and portal.name or latest.portalCode) .. " - " .. color .. tostring(latest.status) .. "|r")
    else
        self.outgoingInfo:SetText("No portal requests sent.")
    end
    if self.requestAgainButton then
        -- The button re-sends the latest outgoing request, so it belongs
        -- to the driver it was sent to: show it only while that driver
        -- is selected and the request is still open (Pending or
        -- Declined). An Accepted request needs no re-send, and the
        -- selection clears when the listing expires, which hides the
        -- button with it.
        self.requestAgainButton:SetShown(latest ~= nil and latest.mage ~= nil and latest.portalCode ~= nil
            and latest.status ~= "Accepted"
            and self.selectedMage ~= nil
            and UtilMod.NameKey(latest.mage) == UtilMod.NameKey(self.selectedMage))
    end

    -- The rate-driver row. Stars while any outgoing ride is
    -- Accepted and unreviewed - the same newest-first predicate
    -- Services.SendReview scans with - otherwise "Rated N/5" for the newest
    -- rated ride, and hidden when nothing is rateable. The rating is read
    -- defensively (validated on read, like paidAt), so a hand-crafted record
    -- can never print "Rated /5".
    local pendingRide
    for _, candidate in ipairs(MuberDB.outgoing) do
        if candidate.status == "Accepted" and not candidate.reviewed then pendingRide = candidate; break end
    end
    local ratedRating = latest and latest.reviewed and tonumber(latest.rating) or nil
    if pendingRide then
        self.rateLabel:Show()
        for _, star in ipairs(self.rateStars) do star:Show() end
        self.rateRatedLabel:Hide()
    elseif ratedRating then
        self.rateLabel:Show()
        for _, star in ipairs(self.rateStars) do star:Hide() end
        self.rateRatedLabel:SetText("Rated " .. tostring(ratedRating) .. "/5")
        self.rateRatedLabel:Show()
    else
        self.rateLabel:Hide()
        for _, star in ipairs(self.rateStars) do star:Hide() end
        self.rateRatedLabel:Hide()
    end

    -- The request button shows only for a selected driver, and disables
    -- until a portal check is ticked; food and water alone never enable
    -- it. Show/Hide and SetEnabled are lockdown-sensitive, so they apply
    -- only outside combat and the next refresh re-applies them. The
    -- OnClick guard stays as defense either way.
    local canRequest = self.selectedMage ~= nil and self.selectedPortal ~= nil
    if UtilMod.CanMutateUI() then
        if self.selectedMage then self.requestButton:Show() else self.requestButton:Hide() end
        self.requestButton:SetEnabled(canRequest)
    end
end
