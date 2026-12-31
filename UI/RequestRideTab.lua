-- Request a Ride tab: the driver listing with the destination filter, the
-- request panel and the rate row. Split out of UI/MainFrame.lua so each
-- tab owns its build and refresh in one file; the methods live on the UI
-- table (NS.UI) so the Refresh dispatch and the tests see them like every
-- other tab's methods.

local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

NS.Module("UI.RequestRideTab", { "Core.Constants", "Core.Theme", "Core.Layout", "Core.Appearance", "Core.Util", "Services.PortalServices", "Core.Mesh.Transport", "UI.Widgets", "UI.MainFrame" })
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local ThemeMod = NS.Mod("Core.Theme")
local LayoutMod = NS.Mod("Core.Layout")
local AppearanceMod = NS.Mod("Core.Appearance")
local ServicesMod = NS.Mod("Services.PortalServices")
local TransportMod = NS.Mod("Core.Mesh.Transport")
local ChannelMod = NS.Mod("Core.Mesh.Channel")
local WidgetsMod = NS.Mod("UI.Widgets")
local DriverRowsMod = NS.Mod("UI.DriverRows")
local UI = NS.UI
local SafeClick = WidgetsMod.SafeClick
local SetControlTooltip = WidgetsMod.SetControlTooltip
local CreateLabel = WidgetsMod.CreateLabel
local CreateButton = WidgetsMod.CreateButton
local AddHeader = WidgetsMod.AddHeader
local AddSelectionBorder = WidgetsMod.AddSelectionBorder
local AddRowHover = WidgetsMod.AddRowHover

-- Request a Ride tab list: row pitch/height, column offsets and the scroll viewport.
-- The content spans the full width: lists and rows run x=12..1240, the same
-- 12px margins as the rest of the content frame, and the columns spread with
-- them.
local LIST_WIDTH = LayoutMod.FindListWidth
-- The viewport still scrolls; a 353px viewport shows 11 rows of the 30px
-- pitch. The band between the list and the request box keeps its spacing
-- after the note line moved into the Note column.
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
-- The Note column carries the driver's beacon note (field 10);
-- every row shows its own note here.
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

-- Rate row geometry: the label width is the measured width of the
-- actual text (GetStringWidth, plus 4px of padding), and the stars
-- chain off that width in RefreshRequestRide, so the star block hugs
-- short names and shifts right only as far as the name needs. A
-- flat per-character pitch over-reserves for both ends (mixed case
-- runs narrower than capitals), which is why the width is measured
-- rather than computed. The pitch fallback only fires where the
-- accessor is missing, at 9.5px/char to cover the Forever
-- display-name maximum of 25 chars (12-letter first name + space +
-- 12-letter surname) at 12px FRIZQT capitals
-- (~9.4px advance).
-- The request box: the border outline behind the request
-- section, from the header through the rate row (the rate row sits inside
-- the box; the box grew to contain it). took the dark fill off and
-- moved the border to the divider hairline color (white @ 0.25) used across
-- the tabs.
local REQUEST_BOX_TOP, REQUEST_BOX_HEIGHT = LayoutMod.FindRequestBoxTop, LayoutMod.FindRequestBoxHeight

-- The shell's content width (1280 - 2 * 14 side margins); kept local like
-- the other tab geometry so this file reads on its own. The Scan button
-- pins to its right edge.
local CONTENT_WIDTH = 1252

-- A filter dropdown: the native WowStyle1 dropdown in
-- UI/Widgets.lua (MenuUtil radio menu; the Menu manager closes it
-- on re-click, click-away and ESC). setKey writes the choice and
-- refreshes; RefreshRequestRide re-syncs the button text through the
-- returned refresh.

-- Built once from UI:Show() through the addTab closure, which registers
-- the tab and returns its content frame.
function UI:BuildRequestRideTab(addTab)
    local tabIcons = ConstantsMod.TabIcons
    local requestRide = addTab("requestRide", "Request a Ride", tabIcons.requestRide)
    self.requestRideFrame = requestRide
    -- Geometry for this appearance, read once at build time. Modern
    -- widens the list, grows the rows and moves the request card to a
    -- window-absolute top; Default keeps the file-local defaults.
    local modern = AppearanceMod.IsModern()
    local geo = LayoutMod.CurrentGeometry()
    LIST_WIDTH, LIST_VIEWPORT, ROW_PITCH, ROW_HEIGHT = geo.FindListWidth, geo.FindViewport, geo.FindRowPitch, geo.FindRowHeight
    ROW_WIDTH = LIST_WIDTH
    -- Modern geometry reports the request card window-absolute; the tab
    -- frame starts at window y 100, so convert to tab-relative.
    REQUEST_BOX_TOP, REQUEST_BOX_HEIGHT = (modern and -(geo.FindRequestCardTop - 100) or geo.FindRequestCardTop), geo.FindRequestCardHeight

        self.scanButton = CreateButton(requestRide, "Scan", CONTENT_WIDTH - 88, -6, 76, 24, function() ServicesMod.ScanForDrivers() end,
            "Ask drivers to refresh their listings now")

        -- Destination filter: "All" plus one city icon button per own-faction
        -- portal. Exactly one is selected (gold border); the choice is not
        -- saved and the window always opens on "All". The gold "Filters:" label
        -- names the row and left-aligns with the table headers at x=12 (the
        -- Driver column), so the row starts at the header margin with no indent
        -- The label text centres on the 24px button row (its top edge
        -- sits 6px above the row centre for the GameFontNormal height), and the
        -- buttons chain right of it: All 6px off the label, every city 6px off
        -- the previous button, so the row keeps its pitch at any label width.
        -- The separate TOP anchor holds every button on the row's top edge.
        self.findFilter = nil
        self.filterButtons = {}
        self.filterLabel = AddHeader(requestRide, "Filters:", 12, -12, nil)
        self.filterLabel:SetHeight(14) -- the real GameFontNormal height, so midpoint-anchored controls resolve against the text centre
        local allButton = CreateButton(requestRide, "All", 0, 0, 40, 24, function()
            UI.findFilter = nil
            UI:Refresh()
        end, "Show every Driver, regardless of destination")
        allButton:ClearAllPoints()
        allButton:SetPoint("LEFT", self.filterLabel, "RIGHT", 6, 0)
        allButton:SetPoint("TOP", requestRide, "TOP", 0, -6)
        self.filterButtons[#self.filterButtons + 1] = {
            code = nil, button = allButton, border = AddSelectionBorder(allButton, 40, 24),
        }
        for _, portal in ipairs(ConstantsMod.Portals) do
            if portal.faction == UtilMod.Faction() then
                -- The city button carries its portal code beside the icon
                -- the playtest asked the filters to read their
                -- destination without hovering for the tooltip. The button widens
                -- to fit the 16px icon, a gap and the code; the icon sits left and
                -- the label right of it, both centred on the 24px row, so nothing
                -- overlaps or cramps and the chain keeps its 6px pitch.
                local button = CreateFrame("Button", nil, requestRide)
                button:SetSize(50, 24)
                local prev = self.filterButtons[#self.filterButtons].button
                button:SetPoint("LEFT", prev, "RIGHT", 6, 0)
                button:SetPoint("TOP", requestRide, "TOP", 0, -6)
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
                    local key = UI.selectedDriver and UtilMod.NameKey(UI.selectedDriver)
                    local listing = key and NS.State.listings[key]
                    if listing and listing.prices and listing.prices[code] ~= nil then
                        UI.selectedPortal = code
                    end
                    UI:Refresh()
                end))
                SetControlTooltip(button, "Show only Drivers offering a portal to " .. portal.name)
                self.filterButtons[#self.filterButtons + 1] = {
                    code = code, button = button, border = AddSelectionBorder(button, 50, 24),
                    icon = icon, label = label,
                }
            end
        end

        -- Filter row, chained right of the city buttons on one 24px
        -- line: the search field, the price dropdown, the here-only
        -- checkbox and the rating dropdown. The price filter persists
        -- in MuberXDB.settings (findPriceFilter); the search text, the
        -- checkbox and rating are runtime-only, so the window always
        -- opens with a clear search.
        self.findSearchEdit = WidgetsMod.CreateSearchBox(requestRide, 200, "Name or zone", function(self)
            UI.findSearchQuery = self:GetText()
            UI:Refresh()
        end)
        self.findSearchEdit:ClearAllPoints()
        self.findSearchEdit:SetPoint("LEFT", self.filterButtons[#self.filterButtons].button, "RIGHT", 14, 0)
        self.findSearchEdit:SetPoint("TOP", requestRide, "TOP", 0, -6)

        local priceLabel = AddHeader(requestRide, "Price", 0, 0, nil)
        priceLabel:SetHeight(14)
        priceLabel:ClearAllPoints()
        priceLabel:SetPoint("LEFT", self.findSearchEdit, "RIGHT", 12, 0)
        priceLabel:SetPoint("TOP", requestRide, "TOP", 0, -12)
        self.priceDropdown = WidgetsMod.CreateDropdown(requestRide, priceLabel, 6, -6, 110,
            { { key = "Any", label = "Any" }, { key = "Free", label = "Free" }, { key = "1", label = "<=1g" }, { key = "2", label = "<=2g" } },
            function() return (MuberXDB and MuberXDB.settings and MuberXDB.settings.findPriceFilter) or "Any" end,
            function(key) MuberXDB.settings.findPriceFilter = key; UI:Refresh() end,
            "Price: Any, Free, or at most 1g / 2g")

        -- In-your-zone-only toggle: hides the Elsewhere group entirely.
        self.findHereOnlyCheck = CreateFrame("CheckButton", nil, requestRide, "UICheckButtonTemplate")
        self.findHereOnlyCheck:SetSize(24, 24)
        self.findHereOnlyCheck:ClearAllPoints()
        self.findHereOnlyCheck:SetPoint("LEFT", self.priceDropdown.button, "RIGHT", 12, 0)
        self.findHereOnlyCheck:SetPoint("TOP", requestRide, "TOP", 0, -6)
        self.findHereOnlyCheck:SetScript("OnClick", SafeClick(function()
            UI.findHereOnly = not UI.findHereOnly
            UI:Refresh()
        end))
        SetControlTooltip(self.findHereOnlyCheck, "Show only Drivers in your current zone")
        local hereOnlyLabel = CreateLabel(requestRide, "In your zone only", 0, 0, 110, "GameFontHighlight")
        hereOnlyLabel:ClearAllPoints()
        hereOnlyLabel:SetPoint("LEFT", self.findHereOnlyCheck, "RIGHT", 4, 0)
        self.findHereOnlyLabel = hereOnlyLabel

        self.ratingLabel = AddHeader(requestRide, "Rating", 0, 0, nil)
        self.ratingLabel:SetHeight(14)
        self.ratingLabel:ClearAllPoints()
        self.ratingLabel:SetPoint("LEFT", hereOnlyLabel, "RIGHT", 12, 0)
        self.ratingLabel:SetPoint("TOP", requestRide, "TOP", 0, -12)
        self.ratingDropdown = WidgetsMod.CreateDropdown(requestRide, self.ratingLabel, 6, -6, 90,
            { { key = "Any", label = "Any" }, { key = "4", label = "4+" }, { key = "3", label = "3+" } },
            function() return UI.findRatingFilter or "Any" end,
            function(key) UI.findRatingFilter = key; UI:Refresh() end,
            "Filter drivers by average rating")

        -- Second row, 32px below the filter row's top (one 28px pitch
        -- plus 4px of extra air): the ordering
        -- controls, kept apart from the filters above because they never
        -- remove rows. The Sort dropdown picks the order inside each zone
        -- group and persists in MuberXDB.settings (findSort); Favorites
        -- first is its companion ordering toggle, still runtime-only.
        self.sortLabel = AddHeader(requestRide, "Sort:", 12, -44, nil)
        self.sortLabel:SetHeight(14)
        self.sortDropdown = WidgetsMod.CreateDropdown(requestRide, self.sortLabel, 6, -38, 130,
            { { key = "Cheapest", label = "Cheapest" }, { key = "Highest rated", label = "Highest rated" }, { key = "Name", label = "Name" } },
            function() return (MuberXDB and MuberXDB.settings and MuberXDB.settings.findSort) or "Cheapest" end,
            function(key)
                if MuberXDB and MuberXDB.settings then MuberXDB.settings.findSort = key end
                UI:Refresh()
            end,
            "Sort Drivers within each zone group: cheapest price, highest average rating, or name.")

        self.findFavFirstCheck = CreateFrame("CheckButton", nil, requestRide, "UICheckButtonTemplate")
        self.findFavFirstCheck:SetSize(24, 24)
        self.findFavFirstCheck:ClearAllPoints()
        self.findFavFirstCheck:SetPoint("LEFT", self.sortDropdown.button, "RIGHT", 12, 0)
        self.findFavFirstCheck:SetPoint("TOP", requestRide, "TOP", 0, -38)
        self.findFavFirstCheck:SetScript("OnClick", SafeClick(function()
            UI.findFavoritesFirst = not UI.findFavoritesFirst
            UI:Refresh()
        end))
        SetControlTooltip(self.findFavFirstCheck, "List favorite drivers before everyone else")
        local favFirstLabel = CreateLabel(requestRide, "Favorites first", 0, 0, 120, "GameFontHighlight")
        favFirstLabel:ClearAllPoints()
        favFirstLabel:SetPoint("LEFT", self.findFavFirstCheck, "RIGHT", 4, 0)
        self.findFavFirstLabel = favFirstLabel

    -- Column headers over the list, yellow, with a hairline divider
    -- between the header row and the first listing. Each header anchors
    -- at the list margin (12, the scroll frame's x) plus its column x, so
    -- the header text starts at the same absolute x as the cells below.
    -- The section headers ("In your zone" / "Elsewhere") render inside
    -- the scroll child above each group, below these.
    local headerY = -72
    self.findHeaders = {
        AddHeader(requestRide, "Driver", 12 + NAME_COL_X, headerY, NAME_COL_WIDTH),
        AddHeader(requestRide, "Zone", 12 + ZONE_COL_X, headerY, ZONE_COL_WIDTH),
        AddHeader(requestRide, "Portals", 12 + PORTAL_COL_X, headerY, 200),
        AddHeader(requestRide, "Note", 12 + NOTE_COL_X, headerY, NOTE_COL_WIDTH),
        AddHeader(requestRide, "Rating", 12 + RATING_COL_X, headerY, 80),
        -- Favorite over the toggle column: the header reaches the x=1240
        -- right margin.
        AddHeader(requestRide, "Favorite", 12 + FAV_COL_X, headerY, 60),
    }
    local findHeaderDivider = requestRide:CreateTexture(nil, "ARTWORK")
    findHeaderDivider:SetSize(LIST_WIDTH, 1)
    -- The divider sits 16px below the header top edge (4px of clearance
    -- under the taller GameFontNormal header box), and the first data row
    -- starts 6px below the divider: the standard table gap.
    findHeaderDivider:SetPoint("TOPLEFT", requestRide, "TOPLEFT", 12, -88)
    local hairline = ThemeMod.Hairline()
    findHeaderDivider:SetColorTexture(hairline[1], hairline[2], hairline[3], hairline[4])
    self.findHeaderDivider = findHeaderDivider

    -- The driver list lives in a WowScrollBox so any listing count is
    -- reachable. The factory wires the MinimalScrollBar and the
    -- managed visibility behavior once, at creation time.
    local driverScroll, driverScrollChild, driverScrollBar =
        WidgetsMod.CreateScrollBox(requestRide, LIST_WIDTH, LIST_VIEWPORT, 12, -95, ROW_PITCH)
    self.driverScroll = driverScroll
    self.driverScrollChild = driverScrollChild
    self.driverScrollBar = driverScrollBar
    self.findSectionHeaders = {}

    -- Rows are children of the scroll child and are created on demand by
    -- RefreshRequestRide() (CreateDriverRow above), so the pool covers any count.
    self.driverRows = {}
    self.findVisible = {}

    -- Centered on the list viewport ((95 + 95 + LIST_VIEWPORT) / 2):
    -- the empty message reads in the larger highlight font; the rest of the
    -- tab keeps the small font.
    self.emptyState = CreateLabel(requestRide,
        "No Mages are offering portals right now. MuberX checks for new listings on its own; press Scan to ask again right away.",
        12, -(95 + LIST_VIEWPORT / 2), LIST_WIDTH, "GameFontHighlight")
    self.emptyState:SetJustifyH("CENTER")
    self.emptyState:SetShown(false)

    self:BuildRequestRidePanel(requestRide)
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

function UI:RefreshRequestRide()
    -- The header status bubble: the Blizzard presence circle (untinted
    -- atlases, colors baked into the art) carries the connection state
    -- as a dot, and the text carries connection plus, for mages, the
    -- offering state. The instance pause takes precedence over both
    -- readings: while paused inside a dungeon, raid or battleground
    -- the yellow away dot reads "Paused", never the red offline one,
    -- and the Connect/Disconnect toggle keeps mirroring the channel,
    -- because the client stays joined while paused.
    local onNetwork = ChannelMod.OnNetwork()
    local dotAtlas = TransportMod.instancePaused and ConstantsMod.PresenceDots.Paused
        or (onNetwork and ConstantsMod.PresenceDots.Online or ConstantsMod.PresenceDots.Offline)
    self.statusDot:SetAtlas(dotAtlas)
    local connection = onNetwork and "Connected" or "Disconnected"
    if TransportMod.instancePaused then
        self.statusPillText:SetText("Paused")
    elseif UtilMod.IsMage() and ServicesMod.RunePaused() then
        -- Intent is on but the guard paused at zero; outranks Offering.
        self.statusPillText:SetText(connection .. " - Paused (no runes)")
    elseif UtilMod.IsMage() and MuberXDB and MuberXDB.online then
        self.statusPillText:SetText(connection .. " - Offering")
    elseif UtilMod.IsMage() then
        self.statusPillText:SetText(connection .. " - Not offering")
    else
        self.statusPillText:SetText(connection)
    end
    -- The Rune of Portals count beside the bubble (mages only, built
    -- with the shell): the count tiers by how many runes the bag
    -- holds, dusty-rose at zero, shared gold at 1-3, plain at 4+.
    -- The icon shows only when the item art resolves, and Show
    -- defers while locked like every other header mutation.
    if self.runeCountLabel then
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
            if UtilMod.CanMutateUI() then self.runeIcon:Show() end
        else
            self.runeIcon:Hide()
        end
    end
    -- The toggle mirrors the channel state, including while paused:
    -- the client is still joined, so the button stays "Disconnect".
    -- It is built with the Settings tab, which Refresh builds before
    -- the first RefreshRequestRide runs; guard anyway for a partial build.
    if self.connectButton then
        if ChannelMod.OnNetwork() then
            self.connectButton:SetText("Disconnect")
            SetControlTooltip(self.connectButton,
                "Disconnect from MuberXMesh: stop all MuberX traffic and stop offering portals. Reconnect here; offering restarts only from Offer Rides.")
        else
            self.connectButton:SetText("Connect")
            SetControlTooltip(self.connectButton,
                "Connect to MuberXMesh: resume presence and discovery traffic. Offering stays off until you restart it on Offer Rides.")
        end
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
    local drivers = ServicesMod.ListingsForFinder(self.findFilter,
        (MuberXDB and MuberXDB.settings and MuberXDB.settings.findSort) or "Cheapest")
    local playerZone = UtilMod.ZoneName()
    if self.findHereOnly then
        local kept = {}
        for _, listing in ipairs(drivers) do
            if listing.zone == playerZone then kept[#kept + 1] = listing end
        end
        drivers = kept
    end
    -- Rating filter: a minimum average; unrated drivers drop out.
    if UI.findRatingFilter and UI.findRatingFilter ~= "Any" then
        local threshold = tonumber(UI.findRatingFilter)
        local kept = {}
        for _, listing in ipairs(drivers) do
            if listing.rating and listing.rating >= threshold then kept[#kept + 1] = listing end
        end
        drivers = kept
    end
    -- Favorites first, within each zone group: stable partition of the
    -- sorted order, here group then away group, so a favorite away
    -- driver never moves above a here driver.
    if self.findFavoritesFirst then
        local hereFavs, hereOthers, awayFavs, awayOthers = {}, {}, {}, {}
        for _, listing in ipairs(drivers) do
            local fav = ServicesMod.IsFavorite(listing.name)
            local here = listing.zone == playerZone
            if here and fav then hereFavs[#hereFavs + 1] = listing
            elseif here then hereOthers[#hereOthers + 1] = listing
            elseif fav then awayFavs[#awayFavs + 1] = listing
            else awayOthers[#awayOthers + 1] = listing end
        end
        drivers = {}
        for _, group in ipairs({ hereFavs, hereOthers, awayFavs, awayOthers }) do
            for _, listing in ipairs(group) do drivers[#drivers + 1] = listing end
        end
    end
    -- Price filter: Any / Free / at most 1g / at most 2g. Against the
    -- filtered city when one is selected, else the cheapest offer.
    local priceFilter = (MuberXDB and MuberXDB.settings and MuberXDB.settings.findPriceFilter) or "Any"
    if priceFilter ~= "Any" then
        local limit = priceFilter == "Free" and 0 or tonumber(priceFilter)
        local kept = {}
        for _, listing in ipairs(drivers) do
            local price
            if self.findFilter then price = (listing.prices or {})[self.findFilter]
            else
                for _, candidate in pairs(listing.prices or {}) do
                    if price == nil or candidate < price then price = candidate end
                end
            end
            if price ~= nil and price <= limit then kept[#kept + 1] = listing end
        end
        drivers = kept
    end
    -- Search: case-insensitive, NameKey-style (spaces and dashes
    -- collapse), against name and zone.
    local query = UtilMod.NameKey(self.findSearchQuery)
    if query then
        local kept = {}
        for _, listing in ipairs(drivers) do
            if (UtilMod.NameKey(listing.name) or ""):find(query, 1, true)
                or (UtilMod.NameKey(listing.zone) or ""):find(query, 1, true) then
                kept[#kept + 1] = listing
            end
        end
        drivers = kept
    end
    self.findVisible = {}
    for _, listing in ipairs(drivers) do self.findVisible[#self.findVisible + 1] = listing.name end

    -- A filter change that drops the selected driver from the final
    -- filtered list clears the selection (and its portal and eats
    -- picks); a driver who still passes every filter keeps it. The
    -- final list is the one authority: destination, zone, rating,
    -- price and search filters all apply before this check.
    if self.selectedDriver then
        local stillVisible = false
        for _, name in ipairs(self.findVisible) do
            if UtilMod.NameKey(name) == UtilMod.NameKey(self.selectedDriver) then stillVisible = true break end
        end
        if not stillVisible then
            self.selectedDriver, self.selectedPortal, self.findFood, self.findWater = nil, nil, nil, nil
        end
    end

    -- The filter controls re-sync from their stored values: dropdowns
    -- show the current choice, the checkboxes show the runtime toggles.
    if self.priceDropdown then self.priceDropdown:refresh() end
    if self.ratingDropdown then self.ratingDropdown:refresh() end
    if self.sortDropdown then self.sortDropdown:refresh() end
    if self.findHereOnlyCheck then self.findHereOnlyCheck:SetChecked(not not self.findHereOnly) end
    if self.findFavFirstCheck then self.findFavFirstCheck:SetChecked(not not self.findFavoritesFirst) end

    -- Section headers pool (two groups at most): shipped collapsible
    -- list headers. Collapse state is runtime-only, keyed by group.
    self.findCollapsed = self.findCollapsed or {}
    local function sectionHeader(index)
        local header = self.findSectionHeaders[index]
        if not header then
            header = WidgetsMod.CreateSectionHeader(self.driverScrollChild, LIST_WIDTH,
                function(h)
                    self.findCollapsed[h.groupKey] = h.collapsed
                    self:Refresh()
                end)
            self.findSectionHeaders[index] = header
        end
        return header
    end
    local hereCount, awayCount = 0, 0
    for _, listing in ipairs(drivers) do
        if listing.zone == playerZone then hereCount = hereCount + 1 else awayCount = awayCount + 1 end
    end

    local rows = self.driverRows
    local rowIndex, yOffset, headerIndex = 0, 0, 0
    local currentGroup
    for _, listing in ipairs(drivers) do
        local group = listing.zone == playerZone and "here" or "away"
        if group ~= currentGroup then
            currentGroup = group
            headerIndex = headerIndex + 1
            local header = sectionHeader(headerIndex)
            header.groupKey = group
            header:ClearAllPoints()
            header:SetPoint("TOPLEFT", self.driverScrollChild, "TOPLEFT", 0, -yOffset)
            header:SetCollapsed(not not self.findCollapsed[group])
            header:SetSectionText((group == "here" and "In your zone (" or "Elsewhere (") .. tostring(group == "here" and hereCount or awayCount) .. ")")
            header:Show()
            yOffset = yOffset + LayoutMod.FindSectionPitch
        end
        -- A collapsed group keeps its header but lays out no rows.
        if not self.findCollapsed[group] then
            rowIndex = rowIndex + 1
            local row = rows[rowIndex]
            if not row then
                -- Cards are created on demand so any listing count is reachable.
                row = DriverRowsMod.CreateDriverRow(self.driverScrollChild, rowIndex)
                rows[rowIndex] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", self.driverScrollChild, "TOPLEFT", 0, -yOffset)
            yOffset = yOffset + ROW_PITCH
            row.driverName = listing.name
            row:Show()
            -- Mage blue on every driver name: the class color marks a
            -- person wherever a list identifies one.
            row.nameText:SetText(ThemeMod.MageCode() .. UtilMod.ShortName(listing.name) .. "|r")
            -- The row's context menu whispers to the listing's address, else
            -- the display name.
            row.whisperName = listing.whisperAddress or listing.name
            row.zoneText:SetText(listing.zone or "Unknown")
            local selected = (self.selectedDriver == listing.name)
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
                if UtilMod.MuberXEatsIsFree(price) then
                    cell.price:SetText(ThemeMod.PositiveCode() .. "FREE|r")
                else
                    cell.price:SetText(UtilMod.FormatGoldText(price))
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
                FillCell(ConstantsMod.MuberXEatsIcons.Food, "Food", listing.food)
            end
            if listing.water ~= nil then
                FillCell(ConstantsMod.MuberXEatsIcons.Water, "Water", listing.water)
            end
            for index = slot + 1, #row.cells do
                row.cells[index].icon:Hide()
                row.cells[index].hover:Hide()
                row.cells[index].price:Hide()
            end

            -- The driver's beacon note, truncated and hidden
            -- when the listing carries none.
            if type(listing.note) == "string" and listing.note ~= "" then
                row.noteText:SetText(DriverRowsMod.TruncateNote(listing.note))
                row.noteText:Show()
            else
                row.noteText:Hide()
            end

            -- The driver's average rating (beacon field 11), shown for every
            -- listing. A driver with no reviews yet gets the star dimmed
            -- beside a "No rating" label, so a card never renders a
            -- blank rating cell.
            local rating = listing.rating
            WidgetsMod.SetStar(row.ratingIcon, rating ~= nil)
            if rating then
                -- A grounded rating reads in the primary text color (white
                -- in Default, TextPrimary on Modern surfaces).
                local ratingColor = AppearanceMod.IsModern() and ThemeMod.TextPrimary() or { 1, 1, 1 }
                row.ratingText:SetTextColor(ratingColor[1], ratingColor[2], ratingColor[3])
                -- The average only: the ride count stays on the wire and in
                -- the beacon, but the row shows the score alone.
                row.ratingText:SetText(string.format("%.1f", rating))
            else
                row.ratingText:SetTextColor(ThemeMod.DimRGB()[1], ThemeMod.DimRGB()[2], ThemeMod.DimRGB()[3])
                row.ratingText:SetText("No rating")
            end
            row.ratingIcon:Show()
            row.ratingText:Show()

            -- Favorite toggle state: natural tint when favorited, dim grey
            -- when not. The button carries the driver name for its click, and
            -- the tooltip names the action on the current state.
            local favorite = ServicesMod.IsFavorite(listing.name)
            row.favButton.driverName = listing.name
            local tint = favorite and 1 or 0.4
            row.favIcon:SetVertexColor(tint, tint, tint)
            SetControlTooltip(row.favButton, favorite
                and ("Remove " .. listing.name .. " from your favorites")
                or ("Add " .. listing.name .. " to your favorites"))
            end
    end
    for index = rowIndex + 1, #rows do
        rows[index].driverName = nil
        rows[index].whisperName = nil
        rows[index].favButton.driverName = nil
        rows[index]:Hide()
    end
    for index = headerIndex + 1, #self.findSectionHeaders do
        self.findSectionHeaders[index]:Hide()
    end

    -- Size the scroll child to the used extent and re-layout the
    -- scroll box, clamping the scroll position so a shrunken list
    -- cannot leave the view past the last row.
    self.driverScrollChild:SetSize(LIST_WIDTH, yOffset)
    WidgetsMod.RefreshScrollBox(self.driverScroll)
    self.emptyState:SetShown(#drivers == 0)

    -- Selection rules: a selection whose listing expired (ListingTTL) or is
    -- hidden by the destination filter is cleared; a selected portal the
    -- listing no longer offers clears instead of falling back.
    local selectedKey = self.selectedDriver and UtilMod.NameKey(self.selectedDriver)
    local selected = selectedKey and NS.State.listings[selectedKey]
    -- A listing that has left the state entirely (not-found drop,
    -- goodbye, prune) clears the selection with it; only checking the
    -- present-but-expired or filter-hidden case left a stale selection
    -- behind, which kept the Request again gate matching a driver who
    -- was no longer in the list.
    if not selected and self.selectedDriver then
        self.selectedDriver, self.selectedPortal, self.findFood, self.findWater = nil, nil, nil, nil
    end
    if selected then
        local expired = UtilMod.Now() - (selected.seen or 0) > ConstantsMod.ListingTTLFor(selected)
        local hidden = self.findFilter and (selected.prices or {})[self.findFilter] == nil
        if expired or hidden then
            self.selectedDriver, self.selectedPortal, self.findFood, self.findWater = nil, nil, nil, nil
            selected = nil
        end
    end
    self:RefreshRequestRidePanel(selected)
end
