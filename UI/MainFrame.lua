-- Main Muber window: a tabbed shell with the Find a Portal tab, the
-- Favorites tab, the Mage-only My Portals tab, the Stats tab and the
-- Network tab. The Favorites tab's build and refresh live in
-- UI/FavoritesTab.lua (methods on this UI table); the shared widget
-- factories live in UI/Widgets.lua. UI callbacks delegate to
-- Services/Transport; no business logic lives here.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local UI = NS.Module("UI.MainFrame", { "Core.Constants", "Core.Util", "Services.PortalServices", "Core.Net.Diagnostics", "Core.Net.Transport", "Core.Net.Presence", "Core.Net.Discovery", "UI.Widgets" }, { "Core.Commands" })
NS.UI = UI
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local ServicesMod = NS.Mod("Services.PortalServices")
local DiagnosticsMod = NS.Mod("Core.Net.Diagnostics")
local TransportMod = NS.Mod("Core.Net.Transport")
local PresenceMod = NS.Mod("Core.Net.Presence")
local DiscoveryMod = NS.Mod("Core.Net.Discovery")
local WidgetsMod = NS.Mod("UI.Widgets")
-- Local aliases keep the widget factories at their existing call sites;
-- the definitions live in UI/Widgets.lua.
local SafeClick = WidgetsMod.SafeClick
local SetControlTooltip = WidgetsMod.SetControlTooltip
local CreateLabel = WidgetsMod.CreateLabel
local CreateTextEditBox = WidgetsMod.CreateTextEditBox

-- ---------------------------------------------------------------------------
-- Geometry. Fixed sizes live here as named constants; the build code below
-- anchors everything to the content frames with these values.
-- ---------------------------------------------------------------------------

-- The window is 860x600: a smaller tabbed size crowded every column. The
-- content frames below scale with these two numbers.
local FRAME_WIDTH, FRAME_HEIGHT = 860, 600
local TAB_WIDTH, TAB_HEIGHT, TAB_GAP = 150, 30, 6
local TAB_TOP = -28
local CONTENT_LEFT, CONTENT_TOP = 14, -64
local CONTENT_WIDTH = FRAME_WIDTH - 2 * CONTENT_LEFT
local CONTENT_HEIGHT = FRAME_HEIGHT + CONTENT_TOP - 12

-- Find tab list: row pitch/height, column offsets and the scroll viewport.
-- The content spans the full width: lists and rows run x=12..820, the same
-- 12px margins as the rest of the content frame, and the columns spread with
-- them.
local LIST_WIDTH = 808
-- The viewport height leaves room for the note line under the list (the list
-- still scrolls; a 262px viewport shows 8 rows of the 30px pitch).
local LIST_VIEWPORT = 262
local ROW_PITCH, ROW_HEIGHT = 30, 26
local ROW_WIDTH = LIST_WIDTH
local NAME_COL_X, NAME_COL_WIDTH = 6, 190
local ZONE_COL_X, ZONE_COL_WIDTH = 202, 130
local PORTAL_COL_X, PORTAL_ICON_SIZE, CELL_PITCH = 340, 20, 150

-- Find tab request panel: destination buttons and the offer controls.
local DEST_SIZE, DEST_PITCH, DEST_MAX = 34, 46, 3

-- My Portals tab: portal rows and the requests section. The 32px pitch
-- keeps the three-row stack ending clear of the free/default line below,
-- with room for the header band above.
local PORTAL_ROW_PITCH, PORTAL_ROW_HEIGHT = 32, 32
local PORTAL_ICON = 32
local REQUEST_ROW_PITCH = 28

local function CreateButton(parent, text, x, y, width, height, callback, tooltip)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, height)
    button:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    button:SetText(text)
    button:SetScript("OnClick", SafeClick(callback))
    SetControlTooltip(button, tooltip or ("Click to " .. tostring(text) .. "."))
    return button
end

-- Yellow column header for a table-like layout: the selection-border gold
-- (#ffd100). The caller draws the hairline divider below the header row.
local function AddHeader(parent, text, x, y, width)
    local label = CreateLabel(parent, text, x, y, width, "GameFontDisableSmall")
    label:SetTextColor(1, 0.82, 0)
    return label
end

-- Gold selection border: four 1px strips around the control. Used for the
-- selected tab underline alternative, the listing rows, the destination
-- buttons and the destination filter buttons. Returns { Show, Hide }.
local function AddSelectionBorder(control, width, height)
    local parts = {}
    local function strip(w, h, point, relPoint, x, y)
        local tex = control:CreateTexture(nil, "BORDER")
        tex:SetSize(w, h)
        tex:SetPoint(point, control, relPoint or point, x or 0, y or 0)
        tex:SetColorTexture(1, 0.82, 0, 1)
        tex:Hide()
        parts[#parts + 1] = tex
    end
    strip(width, 1, "TOPLEFT", "TOPLEFT")
    strip(width, 1, "BOTTOMLEFT", "BOTTOMLEFT")
    strip(1, height, "TOPLEFT", "TOPLEFT")
    strip(1, height, "TOPRIGHT", "TOPRIGHT")
    return { parts = parts, Show = function() for _, tex in ipairs(parts) do tex:Show() end end,
        Hide = function() for _, tex in ipairs(parts) do tex:Hide() end end }
end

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

-- Gold amount edit box with an optional commit-on-focus-loss. Enter releases
-- focus, which fires OnEditFocusLost, so the commit runs from exactly one
-- script; Escape restores the last synced text and cancels. The commit
-- callback receives (editBox, text) and decides what an empty box means.
-- SetNumeric(true) is gone because it blocks "." and "," on Forever;
-- an OnTextChanged filter (Util.SanitizeGoldText) keeps the text a gold
-- amount while typing instead. Only user input is filtered, so the programmatic
-- SetText resyncs never re-enter the filter.
local function CreateNumericEditBox(parent, width, initialValue, tooltip, onCommit)
    local edit = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    edit:SetSize(width, 24)
    edit:SetAutoFocus(false)
    edit:SetMaxLetters(7)
    edit:SetText(tostring(initialValue or 0))
    edit.lastText = tostring(initialValue or 0)
    edit:SetScript("OnTextChanged", function(self, userInput)
        if not userInput then return end
        local text = self:GetText()
        local sanitized = UtilMod.SanitizeGoldText(text)
        if sanitized ~= text then self:SetText(sanitized) end
    end)
    edit:SetScript("OnEscapePressed", SafeClick(function(self)
        self:SetText(self.lastText or "")
        self:ClearFocus()
    end))
    edit:SetScript("OnEnterPressed", SafeClick(function(self) self:ClearFocus() end))
    if onCommit then
        edit:SetScript("OnEditFocusLost", SafeClick(function(self)
            local text = self:GetText()
            if text == self.lastText then return end
            onCommit(self, text)
        end))
    end
    SetControlTooltip(edit, tooltip or "Enter a gold amount, up to two decimals.")
    return edit
end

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

-- The portal a fresh listing selection lands on: the destination filter city
-- when the listing offers it (selecting a city preselects it in the
-- request panel), else the first offered portal.
local function FirstChoicePortal(listing)
    if listing and UI.findFilter and listing.prices and listing.prices[UI.findFilter] ~= nil then
        return UI.findFilter
    end
    local choices = DestinationsForListing(listing)
    return choices[1] and choices[1].code or nil
end

-- Mage rows are children of the Find-tab scroll child and are created on
-- demand by RefreshFind(), so the pool always covers the full listing
-- count. Plain buttons (no Blizzard template) with name, zone and one icon
-- plus price per offered portal; hover highlight and a gold selection
-- border, no text prefix.
local function CreateMageRow(scrollChild, index)
    local row = CreateFrame("Button", nil, scrollChild)
    row:SetSize(ROW_WIDTH, ROW_HEIGHT)
    row:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, -((index - 1) * ROW_PITCH))
    row:RegisterForClicks("LeftButtonUp")

    local highlight = row:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetSize(ROW_WIDTH, ROW_HEIGHT)
    highlight:SetPoint("TOPLEFT", row, "TOPLEFT")
    highlight:SetColorTexture(1, 1, 1, 0.12)
    highlight:Hide()
    row.highlightTex = highlight
    row:SetScript("OnEnter", function(self) self.highlightTex:Show() end)
    row:SetScript("OnLeave", function(self) self.highlightTex:Hide() end)

    row.nameText = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    row.nameText:SetPoint("TOPLEFT", row, "TOPLEFT", NAME_COL_X, -2)
    row.nameText:SetWidth(NAME_COL_WIDTH)
    row.nameText:SetJustifyH("LEFT")

    row.zoneText = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
    row.zoneText:SetPoint("TOPLEFT", row, "TOPLEFT", ZONE_COL_X, -2)
    row.zoneText:SetWidth(ZONE_COL_WIDTH)
    row.zoneText:SetJustifyH("LEFT")

    row.cells = {}
    for slot = 1, DEST_MAX do
        local icon = row:CreateTexture(nil, "ARTWORK")
        icon:SetSize(PORTAL_ICON_SIZE, PORTAL_ICON_SIZE)
        icon:SetPoint("TOPLEFT", row, "TOPLEFT", PORTAL_COL_X + (slot - 1) * CELL_PITCH, -3)
        icon:Hide()
        local price = row:CreateFontString(nil, "ARTWORK", "GameFontHighlightSmall")
        price:SetPoint("LEFT", icon, "RIGHT", 4, 0)
        price:SetJustifyH("LEFT")
        price:Hide()
        row.cells[#row.cells + 1] = { icon = icon, price = price }
    end

    -- Favorite toggle (MUB-45): the chocolate-box icon on the row's right
    -- edge, past the last portal cell. Natural tint when the driver is a
    -- favorite, dim grey when not; RefreshFind re-syncs the tint and the
    -- tooltip, and the click writes Services.ToggleFavorite. The child
    -- button consumes the click, so toggling a favorite does not also
    -- select the driver.
    row.favButton = CreateFrame("Button", nil, row)
    row.favButton:SetSize(20, 20)
    row.favButton:SetPoint("TOPRIGHT", row, "TOPRIGHT", -4, -3)
    row.favButton:RegisterForClicks("LeftButtonUp")
    row.favIcon = row.favButton:CreateTexture(nil, "ARTWORK")
    row.favIcon:SetSize(20, 20)
    row.favIcon:SetPoint("CENTER", row.favButton, "CENTER")
    row.favIcon:SetTexture(ConstantsMod.FavoriteIcon)
    row.favButton:SetScript("OnClick", SafeClick(function(self)
        if self.mageName then ServicesMod.ToggleFavorite(self.mageName) end
    end))

    row.border = AddSelectionBorder(row, ROW_WIDTH, ROW_HEIGHT)
    row:SetScript("OnClick", SafeClick(function(self)
        if not self.mageName then return end
        UI.selectedMage = self.mageName
        UI.selectedPortal = FirstChoicePortal(NS.State.listings[UtilMod.NameKey(self.mageName)])
        UI:Refresh()
    end))
    return row
end

-- One tab button: plain Button (no Blizzard tab template, so no template
-- risk on Forever), 20x20 icon, label, hover highlight and a gold selected
-- underline. The icon spec comes from Constants.TabIcons: a texture path or
-- the per-faction portal atlas.
local function CreateTabButton(parent, id, label, iconSpec, x)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(TAB_WIDTH, TAB_HEIGHT)
    button:SetPoint("TOPLEFT", parent, "TOPLEFT", x, TAB_TOP)
    button:RegisterForClicks("LeftButtonUp")

    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetSize(TAB_WIDTH, TAB_HEIGHT)
    highlight:SetPoint("TOPLEFT", button, "TOPLEFT")
    highlight:SetColorTexture(1, 1, 1, 0.15)
    -- Exposed so the full-width layout pass (after the last tab is added)
    -- can resize the highlight with the button.
    button.highlight = highlight

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("LEFT", button, "LEFT", 10, 0)
    if iconSpec.Texture then
        icon:SetTexture(iconSpec.Texture)
    elseif iconSpec.Atlas then
        icon:SetAtlas(ConstantsMod.MinimapIcons[UtilMod.Faction()] or ConstantsMod.MinimapIcons.Alliance)
    end

    local text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("LEFT", button, "LEFT", 36, 0)
    text:SetJustifyH("LEFT")
    text:SetText(label)
    -- The label rides on the button so tests (and any future reader)
    -- can pin the visible tab text without touching the FontString.
    button.label = label

    local selectedBar = button:CreateTexture(nil, "ARTWORK")
    selectedBar:SetSize(TAB_WIDTH, 2)
    selectedBar:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT")
    selectedBar:SetColorTexture(1, 0.82, 0, 1)
    selectedBar:Hide()

    button:SetScript("OnClick", SafeClick(function() UI:SelectTab(id) end))
    SetControlTooltip(button, "Show the " .. label .. " tab.")
    return button, selectedBar
end

-- The minimap button mirrors the same online state as this frame. It is
-- registered by UI/MinimapButton.lua and refreshed from Refresh() below.
function UI:SetMinimapButton(button)
    self.minimapButton = button
    if button and type(button.Refresh) == "function" then button:Refresh() end
end

-- Show the given tab and hide the others. Combat lockdown blocks the switch
-- silently, exactly like the close button.
function UI:SelectTab(id)
    local tab = self.tabs and self.tabs[id]
    if not tab then return end
    if not UtilMod.CanMutateUI() then return end
    self.activeTab = id
    for tabId, entry in pairs(self.tabs) do
        local active = (tabId == id)
        entry.content:SetShown(active)
        if entry.selectedBar then entry.selectedBar:SetShown(active) end
    end
    self:Refresh()
end

-- Red count badge on the My Portals tab: the number of pending
-- incoming requests. Updated on every refresh; the only hint that a Mage has
-- work to do, since the window always opens on Find.
function UI:RefreshBadge()
    local tab = self.tabs and self.tabs.portals
    if not tab or not tab.badge then return end
    local count = #ServicesMod.PendingIncoming()
    if count > 0 then
        tab.badge:SetText(count)
        tab.badge:Show()
    else
        tab.badge:Hide()
    end
end

function UI:Refresh()
    -- Refresh the minimap button before the frame-shown early return: every
    -- Services mutator calls Refresh() directly, so this is the single update
    -- chokepoint, and the icon must stay accurate while the frame is hidden.
    -- pcall so one widget's failure can never abort the whole panel again: a
    -- SetVertexColor error once took the location label down with it.
    if self.minimapButton and type(self.minimapButton.Refresh) == "function" then
        pcall(self.minimapButton.Refresh, self.minimapButton)
    end
    if not self.frame or not self.frame:IsShown() then return end

    self:RefreshBadge()
    if self.activeTab == "find" then
        self:RefreshFind()
    elseif self.activeTab == "favorites" then
        self:RefreshFavorites()
    elseif self.activeTab == "portals" then
        self:RefreshPortals()
    elseif self.activeTab == "network" then
        self:RefreshNetwork()
    elseif self.activeTab == "stats" then
        self:RefreshStats()
    end
end

-- ---------------------------------------------------------------------------
-- Find a Portal tab
-- ---------------------------------------------------------------------------

-- The one free-price rule for Muber Eats: the stored price reads free
-- when it is empty, zero or unparseable. Both the rider's price text and
-- the driver's green FREE marker derive from it, so the offer side can
-- never disagree with what the rider hears.
local function MuberEatsIsFree(price)
    local amount = tonumber(price)
    return not amount or amount <= 0
end

-- The offered Muber Eats price as rider-facing text. A free price reads
-- "free"; anything else renders through the one price renderer (whole
-- gold whole, fractions two decimals).
local function MuberEatsPriceText(price)
    if MuberEatsIsFree(price) then return "free" end
    return UtilMod.FormatGold(tonumber(price)) .. "g"
end

function UI:RefreshFind()
    -- Status line: the Blizzard presence circle plus the connection text.
    -- Untinted atlases (colors baked into the art) instead of the
    -- old neon SetColorTexture square; same mapping as Blizzard's
    -- SocialUIUtil presence icons. N counts every current listing and
    -- ignores the destination filter.
    local allListings = ServicesMod.ListingsSorted()
    if TransportMod.OnNetwork() then
        self.statusDot:SetAtlas("friends-status-online")
        -- Green, the same colour the My Portals offering-state label uses
        -- for OFFERING, so both tabs read the same state the same way.
        self.statusText:SetText("|cff78c778Connected to MuberNet - " .. #allListings .. " Drivers offering|r")
    else
        self.statusDot:SetAtlas("friends-status-offline")
        self.statusText:SetText("|cffcc7777Not connected to MuberNet|r")
    end

    -- Filter buttons: exactly one selected (gold border). The window always
    -- opens on "All" and the choice is not saved.
    for _, entry in ipairs(self.filterButtons) do
        local selected = (entry.code == self.findFilter)
        if selected then entry.border:Show() else entry.border:Hide() end
    end

    -- The list itself comes from the service so the UI never sorts or
    -- compares zones itself.
    local mages = ServicesMod.ListingsForFinder(self.findFilter)
    local rows = self.mageRows
    for index, listing in ipairs(mages) do
        local row = rows[index]
        if not row then
            -- Rows are created on demand so any listing count is reachable.
            -- This follows the panel's existing pattern: the whole window is
            -- built and mutated outside combat gating; the only lockdown
            -- deferrals in the codebase live in Core/Net/Transport.
            row = CreateMageRow(self.mageScrollChild, index)
            rows[index] = row
        end
        row.mageName = listing.name
        row:Show()
        row.nameText:SetText(UtilMod.ShortName(listing.name))
        row.zoneText:SetText(listing.zone or "Unknown")
        local selected = (self.selectedMage == listing.name)
        if selected then row.border:Show() else row.border:Hide() end

        -- One icon plus price per offered portal, own faction only (beacons
        -- are same-faction anyway; the check keeps injected listings honest).
        local slot = 0
        for _, portal in ipairs(ConstantsMod.Portals) do
            local price = listing.prices[portal.code]
            if price ~= nil and portal.faction == UtilMod.Faction() then
                slot = slot + 1
                local cell = row.cells[slot]
                if cell then
                    cell.icon:SetTexture(portal.icon)
                    cell.icon:Show()
                    if price == 0 then
                        cell.price:SetText("|cff78c778FREE|r")
                    else
                        cell.price:SetText(UtilMod.FormatGold(price) .. "g")
                    end
                    cell.price:Show()
                end
            end
        end
        for slot = slot + 1, #row.cells do
            row.cells[slot].icon:Hide()
            row.cells[slot].price:Hide()
        end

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
    for index = #mages + 1, #rows do
        rows[index].mageName = nil
        rows[index].favButton.mageName = nil
        rows[index]:Hide()
    end

    self.emptyState:SetShown(#mages == 0)

    -- Size the scroll child to the used extent and clamp the offset so a
    -- shrunken list cannot leave the view scrolled past the last row.
    self.mageScrollChild:SetSize(LIST_WIDTH, #mages * ROW_PITCH)
    local scrollRange = self.mageScroll:GetVerticalScrollRange()
    if self.mageScroll:GetVerticalScroll() > scrollRange then
        self.mageScroll:SetVerticalScroll(scrollRange)
    end

    -- Selection rules: a selection whose listing expired (ListingTTL) or is
    -- hidden by the destination filter is cleared; a selected portal the
    -- listing no longer offers falls back to the filter city if offered,
    -- else the first offered portal.
    local selectedKey = self.selectedMage and UtilMod.NameKey(self.selectedMage)
    local selected = selectedKey and NS.State.listings[selectedKey]
    if selected then
        local expired = UtilMod.Now() - (selected.seen or 0) > ConstantsMod.ListingTTL
        local hidden = self.findFilter and (selected.prices or {})[self.findFilter] == nil
        if expired or hidden then
            self.selectedMage, self.selectedPortal = nil, nil
            selected = nil
        end
    end

    if selected then
        self.selectedInfo:SetText("Request a portal from " .. UtilMod.ShortName(self.selectedMage))
        if not self.selectedPortal or selected.prices[self.selectedPortal] == nil then
            self.selectedPortal = FirstChoicePortal(selected)
        end
    else
        self.selectedInfo:SetText("Select a Driver above to request a portal.")
        self.selectedPortal = nil
    end

    -- The selected driver's note line, between the list and the
    -- request panel. Shown only while a listed driver with a note stands
    -- selected; the note arrives on the listing (beacon field 11) and the
    -- line follows the selection like every other Find control.
    if selected and type(selected.note) == "string" and selected.note ~= "" then
        self.noteText:SetText("Note: " .. selected.note)
        self.noteText:Show()
    else
        self.noteText:Hide()
    end

    -- Destination buttons: one per portal the selected listing offers
    -- (max 3), price below, gold border on UI.selectedPortal.
    local choices = selected and DestinationsForListing(selected) or {}
    for index, entry in ipairs(self.destButtons) do
        local portal = choices[index]
        if portal then
            local price = selected.prices[portal.code]
            entry.icon:SetTexture(portal.icon)
            entry.icon:Show()
            entry.price:SetText(price == 0 and "|cff78c778FREE|r" or (UtilMod.FormatGold(price) .. "g"))
            entry.price:Show()
            entry.button:Show()
            entry.portalCode = portal.code
            entry.button.portalCode = portal.code -- the OnClick reads self.portalCode
            if self.selectedPortal == portal.code then entry.border:Show() else entry.border:Hide() end
            SetControlTooltip(entry.button, "Request a portal to " .. portal.name .. ".")
        else
            entry.button:Hide()
            entry.price:Hide()
            entry.border:Hide()
            entry.portalCode = nil
            entry.button.portalCode = nil
        end
    end

    -- The Muber Eats request row. Each check shows only when the
    -- selected Driver offers that Muber Eats; a hidden check clears its flag
    -- so a stale tick can never ride a later request. The label carries the
    -- offered price ("free" or "<n>g").
    -- The find* handles are the Find request row's own widgets; the
    -- My Portals offer row's foodIcon/waterIcon are never touched here, so a
    -- Find refresh can no longer hide them.
    if selected and selected.food ~= nil then
        self.foodCheck:Show()
        self.findFoodIcon:Show()
        self.findFoodLabel:SetText("Food (" .. MuberEatsPriceText(selected.food) .. ")")
        self.findFoodLabel:Show()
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
        self.findWaterLabel:SetText("Water (" .. MuberEatsPriceText(selected.water) .. ")")
        self.findWaterLabel:Show()
        self.waterCheck:SetChecked(not not self.findWater)
    else
        self.waterCheck:Hide()
        self.findWaterIcon:Hide()
        self.findWaterLabel:Hide()
        self.findWater = nil
    end

    -- Latest outgoing request, colored by status.
    local latest = MuberDB.outgoing[1]
    if latest then
        local portal = ConstantsMod.PortalByCode[latest.portalCode]
        local color = "|cffffffff"
        if latest.status == "Pending" or latest.status == "Queued" then color = "|cffffff00"
        elseif latest.status == "Accepted" then color = "|cff78c778"
        elseif latest.status == "Declined" then color = "|cffcc7777" end
        self.outgoingInfo:SetText("Latest request: " .. UtilMod.ShortName(latest.mage) .. " - " ..
            (portal and portal.name or latest.portalCode) .. " - " .. color .. tostring(latest.status) .. "|r")
    else
        self.outgoingInfo:SetText("No portal requests sent.")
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

    -- The request button must not be actionable
    -- without an offering mage selected. The
    -- disabled state relies on the native disabled grey-out; the extra
    -- SetAlpha dimming is gone. SetEnabled is lockdown-sensitive (rule 6), so
    -- it applies only outside combat and the next refresh re-applies it. The
    -- OnClick guard stays as defense either way.
    local canRequest = self.selectedMage ~= nil and self.selectedPortal ~= nil
    if UtilMod.CanMutateUI() then self.requestButton:SetEnabled(canRequest) end
end

-- ---------------------------------------------------------------------------
-- My Portals tab (Mages only)
-- ---------------------------------------------------------------------------

function UI:RefreshPortals()
    local learned = #ServicesMod.EnabledPortals()
    if MuberDB.online then
        self.portalStateLabel:SetText("Portal service: |cff78c778OFFERING|r")
    elseif learned == 0 then
        self.portalStateLabel:SetText("Portal service: |cffffcc66NOT OFFERING|r (check a learned portal below)")
    else
        self.portalStateLabel:SetText("Portal service: |cffcc7777NOT OFFERING|r")
    end
    self.onlineButton:SetText(MuberDB.online and "Stop offering" or "Start offering")
    -- Disable the button when there is nothing to offer:
    -- the native disabled grey-out is the only disabled
    -- cue; the extra SetAlpha dimming is gone. SetEnabled is lockdown-
    -- sensitive (AGENTS.md rule 6), so it applies only outside combat and the
    -- next refresh re-applies it. The OnClick guard is the defense either way.
    local canOffer = MuberDB.online or learned > 0
    if UtilMod.CanMutateUI() then self.onlineButton:SetEnabled(canOffer) end

    for _, entry in ipairs(self.portalRows) do
        local portal = entry.portal
        local isLearned = ServicesMod.IsPortalLearned(portal)
        if isLearned == false then
            -- Grey name plus the separate "(unlearned)" marker; no price box.
            -- The check is disabled below and SetDestination refuses a
            -- stray click as defense. The name label carries the hover
            -- explanation.
            entry.nameLabel:SetText("|cff888888" .. portal.name .. "|r")
            entry.unlearnedLabel:Show()
            entry.priceEdit:Hide()
            entry.gLabel:Hide()
            entry.defaultLabel:Hide()
            entry.freeLabel:Hide()
        elseif MuberDB.free then
            -- Free mode: price boxes hidden, green FREE label instead.
            entry.nameLabel:SetText(portal.name)
            entry.unlearnedLabel:Hide()
            entry.priceEdit:Hide()
            entry.gLabel:Hide()
            entry.defaultLabel:Hide()
            entry.freeLabel:Show()
        else
            entry.nameLabel:SetText(portal.name)
            entry.unlearnedLabel:Hide()
            entry.freeLabel:Hide()
            entry.priceEdit:Show()
            entry.gLabel:Show()
            -- Prefill the effective price, but never clobber text the player
            -- is typing (a network refresh must not eat an in-progress edit):
            -- only resync when the box still holds the last synced text.
            if entry.priceEdit.lastText == nil or entry.priceEdit:GetText() == entry.priceEdit.lastText then
                local price = UtilMod.FormatGold(ServicesMod.PortalPrice(portal.code))
                entry.priceEdit:SetText(price)
                entry.priceEdit.lastText = price
            end
            if MuberDB.prices[portal.code] == nil then
                -- Default state: grey number plus the grey "default" label.
                entry.priceEdit:SetTextColor(0.55, 0.55, 0.55)
                entry.defaultLabel:SetText("default")
                entry.defaultLabel:Show()
            else
                -- Own price: white number.
                entry.priceEdit:SetTextColor(1, 1, 1)
                entry.defaultLabel:Hide()
            end
        end
        entry.check:SetChecked(not not MuberDB.destinations[portal.code])
        -- Unlearned rows keep the check visible but disabled: the native
        -- grey-out states it better than a hole in the row, and Button
        -- :SetEnabled (which CheckButton inherits) works on Forever. The
        -- disabled check cannot be clicked in-game; SetDestination still
        -- refuses a stray script call as defense. Show/Enable are plain
        -- widget state and always apply, matching the sibling calls above.
        entry.check:Show()
        entry.check:SetEnabled(isLearned ~= false)
        SetControlTooltip(entry.check, PortalTooltip(portal, isLearned))
        -- The name label carries the same explanation (it keeps the mouse).
        SetControlTooltip(entry.nameLabel, PortalTooltip(portal, isLearned))
    end

    self.freeCheck:SetChecked(not not MuberDB.free)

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
    -- while the offer stands AND its price reads free, taking the "g"
    -- suffix's place, so a free offer never hides behind an unexplained
    -- zero. SetMuberEats and SetMuberEatsPrice both Refresh, so checking
    -- and committing keep it in sync.
    if MuberDB.offerFood and MuberEatsIsFree(MuberDB.foodPrice) then
        self.foodFreeLabel:Show()
        self.foodGLabel:Hide()
    else
        self.foodFreeLabel:Hide()
        self.foodGLabel:Show()
    end
    if MuberDB.offerWater and MuberEatsIsFree(MuberDB.waterPrice) then
        self.waterFreeLabel:Show()
        self.waterGLabel:Hide()
    else
        self.waterFreeLabel:Hide()
        self.waterGLabel:Show()
    end
    -- The note box carries the same typing guard: a beacon-driven
    -- refresh resyncs an untouched box, never an in-progress edit.
    if self.noteEdit.lastText == nil or self.noteEdit:GetText() == self.noteEdit.lastText then
        self.noteEdit:SetText(MuberDB.note or "")
        self.noteEdit.lastText = MuberDB.note or ""
    end

    -- Requests section: title carries the pending count; rows keep the
    -- per-refresh wiring of the click handlers (no stale row index).
    -- Overflow: when more requests are pending than the pool holds, the
    -- last slot becomes a "+N more" line (its answer buttons hidden) and
    -- the title keeps the true count.
    local pending = ServicesMod.PendingIncoming()
    local pendingCount = #pending
    local overflow = pendingCount > ConstantsMod.MaxVisibleRequests
    local realCount = overflow and (ConstantsMod.MaxVisibleRequests - 1) or pendingCount
    self.requestsTitle:SetText("Requests (" .. pendingCount .. ")")
    for index, row in ipairs(self.requestRows) do
        if overflow and index == ConstantsMod.MaxVisibleRequests then
            local hidden = pendingCount - (ConstantsMod.MaxVisibleRequests - 1)
            row.label:SetText("|cff78c778+" .. hidden .. " more|r")
            row.accept:Hide()
            row.decline:Hide()
            row:Show()
        elseif index <= realCount then
            local request = pending[index]
            local item = request
            local portal = ConstantsMod.PortalByCode[request.portalCode]
            -- A request that carried a Muber Eats flag names them on
            -- the row, so the driver knows what to bring before accepting.
            local muberEatsNote = ""
            if request.muberEats then
                if request.muberEats:find("F", 1, true) then muberEatsNote = muberEatsNote .. " + food" end
                if request.muberEats:find("W", 1, true) then muberEatsNote = muberEatsNote .. " + water" end
            end
            row.label:SetText(UtilMod.ShortName(request.customer) .. "  to " ..
                (portal and portal.name or request.portalCode) .. "  " .. UtilMod.FormatGold(request.price or 0) .. "g" ..
                muberEatsNote)
            row.accept:SetScript("OnClick", SafeClick(function() ServicesMod.ReplyToRequest(item, true) end))
            row.decline:SetScript("OnClick", SafeClick(function() ServicesMod.ReplyToRequest(item, false) end))
            SetControlTooltip(row.accept, "Accept this portal request. Inviting and casting remain manual.")
            SetControlTooltip(row.decline, "Decline this portal request.")
            row.accept:Show()
            row.decline:Show()
            row:Show()
        else
            row:Hide()
        end
    end
end

-- ---------------------------------------------------------------------------
-- Network tab
-- ---------------------------------------------------------------------------

function UI:RefreshNetwork()
    self.networkLines[1]:SetText(PresenceMod.StatusText())
    self.networkLines[2]:SetText(TransportMod.StatusText())
    self.networkLines[3]:SetText(DiscoveryMod.StatusText())
    -- The toggle mirrors the channel state. The tooltip explains the
    -- action and why network presence and portal offering are separate
    -- controls (short and precise).
    if TransportMod.OnNetwork() then
        self.networkButton:SetText("Leave MuberNet")
        SetControlTooltip(self.networkButton,
            "Leave MuberNet: stop all Muber traffic and stop offering portals. Rejoin with this button; offering restarts only from My Portals.")
    else
        self.networkButton:SetText("Rejoin MuberNet")
        SetControlTooltip(self.networkButton,
            "Rejoin MuberNet: resume presence and discovery traffic. Offering stays off until you restart it on My Portals.")
    end
end

-- The Stats tab. Plain text rows in two columns (no charts: the
-- harness frames have no texture surface and text is the proven surface).
-- Left: the driver side (accepted portals, confirmed earnings, reviews,
-- muberEats). Right: the rider side (requests, acceptances, spend,
-- muberEats). Per-city rows follow the Constants portal order and only
-- appear once the city has a row; unused pool labels hide.
local STATS_LABELS_PER_COLUMN = 12
local STATS_COLUMN_X = { provider = 12, rider = 420 }
local STATS_LINE_PITCH = 22

local function StatsCount(value)
    local number = tonumber(value)
    if not number then return "0" end
    return tostring(math.floor(number))
end

local function Plural(count, word)
    return count == 1 and word or (word .. "s")
end

function UI:RefreshStats()
    local stats = (type(MuberDB) == "table" and MuberDB.stats) or {}
    local provider = stats.provider or {}
    local rider = stats.rider or {}

    -- Driver column rows.
    local providerLines = {
        "As a Driver",
        "Accepted portals: " .. StatsCount(provider.portals),
        "Gold earned: " .. UtilMod.FormatGold(provider.gold) .. "g",
    }
    local reviews = tonumber(provider.reviewsReceived) or 0
    if reviews > 0 then
        local average = (tonumber(provider.reviewPoints) or 0) / reviews
        providerLines[#providerLines + 1] = "Reviews received: " .. reviews ..
            " (avg " .. string.format("%.1f", average) .. "/5)"
    else
        providerLines[#providerLines + 1] = "Reviews received: 0"
    end
    providerLines[#providerLines + 1] = "Muber Eats provided: " .. StatsCount(provider.muberEats)
    local providerCities = 0
    for _, portal in ipairs(ConstantsMod.Portals) do
        local row = provider.perCity and provider.perCity[portal.code]
        if row then
            local portals = tonumber(row.portals) or 0
            providerLines[#providerLines + 1] = "  " .. portal.name .. ": " ..
                StatsCount(portals) .. " " .. Plural(portals, "portal") ..
                ", " .. UtilMod.FormatGold(row.gold) .. "g"
            providerCities = providerCities + 1
        end
    end
    if providerCities > 0 then
        table.insert(providerLines, 6, "Per city:") -- under the totals, above the rows
    end

    -- Rider column rows.
    local riderLines = {
        "As a Rider",
        "Requests sent: " .. StatsCount(rider.requests),
        "Accepted: " .. StatsCount(rider.accepted),
        "Gold spent: " .. UtilMod.FormatGold(rider.gold) .. "g",
        "Muber Eats requested: " .. StatsCount(rider.muberEatsRequested),
    }
    local riderCities = 0
    for _, portal in ipairs(ConstantsMod.Portals) do
        local row = rider.perCity and rider.perCity[portal.code]
        if row then
            riderLines[#riderLines + 1] = "  " .. portal.name .. ": " ..
                StatsCount(row.requests) .. " " .. Plural(tonumber(row.requests) or 0, "request") ..
                ", " .. StatsCount(row.accepted) .. " accepted, " ..
                UtilMod.FormatGold(row.gold) .. "g"
            riderCities = riderCities + 1
        end
    end
    if riderCities > 0 then
        table.insert(riderLines, 6, "Per city:")
    end

    -- Paint both columns from the pool.
    for _, column in ipairs({ { key = "provider", lines = providerLines }, { key = "rider", lines = riderLines } }) do
        local pool = self.statsLines and self.statsLines[column.key]
        if pool then
            for index = 1, #pool do
                local text = column.lines[index]
                if text then
                    pool[index]:SetText(text)
                    pool[index]:Show()
                else
                    pool[index]:Hide()
                end
            end
        end
    end
end

function UI:Show()
    if not self.frame then
        local frame = CreateFrame("Frame", "MuberMainFrame", UIParent, "BasicFrameTemplateWithInset")
        -- The template inherits the default MEDIUM
        -- strata, so other addons' frames covered the panel. HIGH sits above
        -- most addon frames and below Blizzard's DIALOG popups.
        frame:SetFrameStrata("HIGH")
        frame:SetSize(FRAME_WIDTH, FRAME_HEIGHT)
        frame:SetPoint("CENTER")
        frame:SetMovable(true)
        frame:EnableMouse(true)
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", SafeClick(function(self) self:StartMoving() end))
        frame:SetScript("OnDragStop", SafeClick(function(self) self:StopMovingOrSizing() end))

        local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        title:SetPoint("TOP", frame, "TOP", 0, -5)
        title:SetText("Muber - Mage Uber")

        -- The BasicFrameTemplateWithInset family ships its
        -- own CloseButton (UIPanelCloseButtonDefaultAnchors: RedButton-Exit
        -- art, sized and TOPRIGHT-anchored by its own OnLoad mixin, see
        -- Blizzard_SharedXML/SharedUIPanelTemplates.lua). The addon wires the
        -- template's button: OnClick is replaced with the combat-gated hide -
        -- the template default calls HideUIPanel, which Muber's plain frame
        -- is not registered with and which carries no lockdown gate - and the
        -- which carries no lockdown gate - and the template's own anchors
        -- and art stay as the template placed them. The guard keeps this safe
        -- on clients whose template never defines a CloseButton.
        local closeButton = frame.CloseButton
        if closeButton then
            closeButton:SetScript("OnClick", SafeClick(function()
                if not UtilMod.CanMutateUI() then return end
                frame:Hide()
            end))
            SetControlTooltip(closeButton, "Close the Muber window.")
        end
        self.closeButton = closeButton

        -- Tab shell. One content frame per tab, built below the tab
        -- strip; the My Portals tab exists for Mages only (class cannot
        -- change during a session, so this stays a build-time branch).
        self.tabs = {}
        self.tabOrder = {}
        self.activeTab = "find"
        local tabIcons = ConstantsMod.TabIcons
        local function AddTab(id, label, iconSpec)
            local x = CONTENT_LEFT + #self.tabOrder * (TAB_WIDTH + TAB_GAP)
            local button, selectedBar = CreateTabButton(frame, id, label, iconSpec, x)
            local content = CreateFrame("Frame", nil, frame)
            content:SetSize(CONTENT_WIDTH, CONTENT_HEIGHT)
            content:SetPoint("TOPLEFT", frame, "TOPLEFT", CONTENT_LEFT, CONTENT_TOP)
            content:Hide()
            self.tabs[id] = { button = button, content = content, selectedBar = selectedBar }
            self.tabOrder[#self.tabOrder + 1] = id
            return content
        end

        -- ----- Find a Portal tab -----
        local find = AddTab("find", "Find a Portal", tabIcons.Find)

        -- Blizzard's own presence circle from the friends frame
        -- (friends-status-online / friends-status-offline atlases), set
        -- untinted in RefreshFind like Blizzard_SocialUIShared does; the soft
        -- colors are baked into the art, drawn at the native 19x19. The circle
        -- anchors RIGHT-to-LEFT on the status text: the text's LEFT edge
        -- midpoint is the label's vertical centre, so the circle stays centred
        -- at any font height, where the old hand-computed TOPLEFT offset
        -- assumed a taller line than GameFontNormal has and read low in game.
        -- The -6 gap keeps the old span; the text reaches the x=820 margin.
        self.statusText = CreateLabel(find, "Not connected to MuberNet", 37, -6, 783, "GameFontNormal")
        self.statusDot = find:CreateTexture(nil, "ARTWORK")
        self.statusDot:SetSize(19, 19)
        self.statusDot:SetPoint("RIGHT", self.statusText, "LEFT", -6, 0)
        -- Scan moved off the status row onto the city filter row,
        -- right-aligned to the same x=820 right
        -- margin the lists now reach, so the status row is text only and the
        -- list below is not squeezed beside a Scan column.
        self.scanButton = CreateButton(find, "Scan", CONTENT_WIDTH - 88, -36, 76, 24, function() ServicesMod.ScanForMages() end,
            "Ask the network for Drivers offering portals.")

        -- Destination filter: "All" plus one city icon button per own-faction
        -- portal. Exactly one is selected (gold border); the choice is not
        -- saved and the window always opens on "All".
        self.findFilter = nil
        self.filterButtons = {}
        local allButton = CreateButton(find, "All", 12, -36, 40, 24, function()
            UI.findFilter = nil
            UI:Refresh()
        end, "Show every Driver, regardless of destination.")
        self.filterButtons[#self.filterButtons + 1] = {
            code = nil, button = allButton, border = AddSelectionBorder(allButton, 40, 24),
        }
        for _, portal in ipairs(ConstantsMod.Portals) do
            if portal.faction == UtilMod.Faction() then
                -- Slot after "All": All is already in the table, so the first
                -- city is slot 2 (x=58). Using the raw count put the first
                -- city at x=28, under the 40px-wide "All" button.
                local index = #self.filterButtons + 1
                local button = CreateFrame("Button", nil, find)
                button:SetSize(24, 24)
                button:SetPoint("TOPLEFT", find, "TOPLEFT", 58 + (index - 2) * 30, -36)
                button:RegisterForClicks("LeftButtonUp")
                local icon = button:CreateTexture(nil, "ARTWORK")
                icon:SetSize(16, 16)
                icon:SetPoint("CENTER", button, "CENTER")
                icon:SetTexture(portal.icon)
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
                    code = code, button = button, border = AddSelectionBorder(button, 24, 24),
                }
            end
        end

        -- Column headers over the list, yellow, with a hairline divider
        -- between the header row and the first listing.
        self.findHeaders = {
            AddHeader(find, "Mage", 12, -66, 120),
            AddHeader(find, "Zone", ZONE_COL_X, -66, ZONE_COL_WIDTH),
            AddHeader(find, "Portals", PORTAL_COL_X, -66, 200),
        }
        local findHeaderDivider = find:CreateTexture(nil, "ARTWORK")
        findHeaderDivider:SetSize(LIST_WIDTH, 1)
        findHeaderDivider:SetPoint("TOPLEFT", find, "TOPLEFT", 12, -80)
        findHeaderDivider:SetColorTexture(1, 1, 1, 0.25)
        self.findHeaderDivider = findHeaderDivider

        -- The mage list lives in a scroll frame so any listing count is
        -- reachable. The template ships wheel handlers but the client only
        -- dispatches wheel events to frames that opt in, so enable it once
        -- here, at creation time.
        local mageScroll = CreateFrame("ScrollFrame", nil, find, "UIPanelScrollFrameTemplate")
        mageScroll:SetSize(LIST_WIDTH, LIST_VIEWPORT)
        mageScroll:SetPoint("TOPLEFT", find, "TOPLEFT", 12, -84)
        mageScroll:EnableMouseWheel(true)
        local mageScrollChild = CreateFrame("Frame", nil, mageScroll)
        mageScroll:SetScrollChild(mageScrollChild)
        mageScrollChild:SetSize(LIST_WIDTH, ROW_PITCH)
        self.mageScroll = mageScroll
        self.mageScrollChild = mageScrollChild

        -- Rows are children of the scroll child and are created on demand by
        -- RefreshFind() (CreateMageRow above), so the pool covers any count.
        self.mageRows = {}

        -- Re-centered on the 262px viewport ((84 + 346) / 2 = 215).
        self.emptyState = CreateLabel(find,
            "No Drivers are offering portals right now. Click Scan to ask the network.",
            12, -215, LIST_WIDTH, "GameFontHighlightSmall")
        self.emptyState:SetJustifyH("CENTER")
        self.emptyState:SetShown(false)

        -- The selected driver's note line, in the band the shrunken
        -- viewport freed (list ends -346, request panel starts -370). Hidden
        -- unless the selected listing carries a note (RefreshFind).
        self.noteText = CreateLabel(find, "", 12, -352, LIST_WIDTH, "GameFontHighlightSmall")
        self.noteText:SetShown(false)

        -- Request panel below the list.
        self.selectedInfo = CreateLabel(find, "Select a Driver above to request a portal.", 12, -370, 430, "GameFontHighlight")
        self.destButtons = {}
        for index = 1, DEST_MAX do
            local x = 12 + (index - 1) * DEST_PITCH
            local button = CreateFrame("Button", nil, find)
            button:SetSize(DEST_SIZE, DEST_SIZE)
            button:SetPoint("TOPLEFT", find, "TOPLEFT", x, -392)
            button:RegisterForClicks("LeftButtonUp")
            local icon = button:CreateTexture(nil, "ARTWORK")
            icon:SetSize(DEST_SIZE - 8, DEST_SIZE - 8)
            icon:SetPoint("CENTER", button, "CENTER")
            button:SetScript("OnClick", SafeClick(function(self)
                if not self.portalCode then return end
                UI.selectedPortal = self.portalCode
                UI:Refresh()
            end))
            button:Hide()
            local price = CreateLabel(find, "", x - 6, -428, DEST_SIZE + 12, "GameFontDisableSmall")
            price:SetJustifyH("CENTER")
            price:Hide()
            self.destButtons[#self.destButtons + 1] = {
                button = button, icon = icon, price = price,
                border = AddSelectionBorder(button, DEST_SIZE, DEST_SIZE),
            }
        end

        -- The requester pays the listing's advertised price, so the
        -- request button carries the destination alone, centered against the
        -- destination-button row. RefreshFind dims and disables it
        -- while no mage and portal are selected; a disabled button cannot
        -- show a tooltip on Forever, so none shows in that state. The
        -- OnClick guard below stays as defense.
        self.requestButton = CreateButton(find, "Request Portal", 170, -395, 140, 26, function()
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
        end)

        -- The Muber Eats request row. Each check shows only when the
        -- selected Driver offers that Muber Eats (RefreshFind gates on the
        -- listing) and the label carries the offered price. Built hidden so a
        -- client with no selection never shows a stale row; the click toggles
        -- the rider-side flag and re-syncs through RefreshFind.
        self.foodCheck = CreateFrame("CheckButton", nil, find, "UICheckButtonTemplate")
        self.foodCheck:SetSize(24, 24)
        self.foodCheck:SetPoint("TOPLEFT", find, "TOPLEFT", 12, -450)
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
        self.findFoodIcon:SetSize(18, 18)
        self.findFoodIcon:SetPoint("TOPLEFT", find, "TOPLEFT", 42, -453)
        self.findFoodIcon:SetTexture(ConstantsMod.MuberEatsIcons.Food)
        self.findFoodLabel = CreateLabel(find, "", 64, -456, 84, "GameFontHighlightSmall")
        self.waterCheck = CreateFrame("CheckButton", nil, find, "UICheckButtonTemplate")
        self.waterCheck:SetSize(24, 24)
        self.waterCheck:SetPoint("TOPLEFT", find, "TOPLEFT", 156, -450)
        self.waterCheck:SetScript("OnClick", SafeClick(function()
            UI.findWater = not UI.findWater
            UI:Refresh()
        end))
        SetControlTooltip(self.waterCheck, "Request conjured water with the portal.")
        self.findWaterIcon = find:CreateTexture(nil, "ARTWORK")
        self.findWaterIcon:SetSize(18, 18)
        self.findWaterIcon:SetPoint("TOPLEFT", find, "TOPLEFT", 186, -453)
        self.findWaterIcon:SetTexture(ConstantsMod.MuberEatsIcons.Water)
        self.findWaterLabel = CreateLabel(find, "", 208, -456, 84, "GameFontHighlightSmall")
        self.foodCheck:Hide()
        self.findFoodIcon:Hide()
        self.findFoodLabel:Hide()
        self.waterCheck:Hide()
        self.findWaterIcon:Hide()
        self.findWaterLabel:Hide()

        self.outgoingInfo = CreateLabel(find, "No portal requests sent.", 12, -482, LIST_WIDTH, "GameFontHighlightSmall")

        -- The rate-driver row. Five star buttons appear while any
        -- outgoing ride is Accepted and unreviewed (the same predicate
        -- Services.SendReview scans with); "Rated N/5" replaces them once the
        -- newest ride is rated. Built hidden so a fresh client never shows a
        -- stale row. The band below outgoingInfo is the only free space in
        -- the Find tab: stars at y=-505 (20px) end exactly at the content
        -- bottom of -524.
        self.rateLabel = CreateLabel(find, "Rate the ride:", 12, -508, 104, "GameFontHighlightSmall")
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
            star:SetPoint("TOPLEFT", find, "TOPLEFT", 120 + (rating - 1) * 24, -505)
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
        self.rateRatedLabel = CreateLabel(find, "", 120, -508, 300, "GameFontHighlightSmall")
        self.rateLabel:Hide()
        self.rateRatedLabel:Hide()

        -- ----- Favorites tab (everyone: riders favorite drivers, and a
        -- mage may favorite other drivers too). Built in
        -- UI/FavoritesTab.lua; local-only, the list never rides the wire.
        -- Inserted here so the strip stays find, favorites, portals, ... -----
        self:BuildFavoritesTab(AddTab)

        -- ----- My Portals tab (Mages only) -----
        self.portalRows = {}
        self.requestRows = {}
        if UtilMod.IsMage() then
            local portals = AddTab("portals", "My Portals", tabIcons.MyPortals)

            -- Red count badge: pending incoming requests.
            local badge = self.tabs.portals.button:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            badge:SetPoint("TOPRIGHT", self.tabs.portals.button, "TOPRIGHT", -4, -2)
            badge:SetTextColor(1, 0.2, 0.2)
            badge:Hide()
            self.tabs.portals.badge = badge

            self.portalStateLabel = CreateLabel(portals, "Portal service: NOT OFFERING", 12, -6, 400, "GameFontNormal")
            self.onlineButton = CreateButton(portals, "Start offering", 12, -26, 130, 24, function()
                -- With nothing learned and nothing selected
                -- there is nothing to offer, so starting is refused. Stopping
                -- stays available in every state. RefreshPortals disables and
                -- dims the button in that state; this guard covers a stray
                -- click or a stale enabled state during lockdown.
                if not MuberDB.online and #ServicesMod.EnabledPortals() == 0 then return end
                ServicesMod.SetOnline(not MuberDB.online)
            end, "Offer or stop offering portal services. Network presence is unaffected.")

            -- The portal table's column headers, yellow, with a hairline
            -- divider before the first row.
            self.portalHeaders = {
                AddHeader(portals, "Portal", 14, -52, 100),
                AddHeader(portals, "Offer", 244, -52, 32),
                AddHeader(portals, "Price", 278, -52, 44),
            }
            local portalHeaderDivider = portals:CreateTexture(nil, "ARTWORK")
            portalHeaderDivider:SetSize(LIST_WIDTH, 1)
            portalHeaderDivider:SetPoint("TOPLEFT", portals, "TOPLEFT", 12, -64)
            portalHeaderDivider:SetColorTexture(1, 1, 1, 0.25)
            self.portalHeaderDivider = portalHeaderDivider

            -- One row per own-faction portal (compacted like the old grid:
            -- no holes for the other faction).
            for _, portal in ipairs(ConstantsMod.Portals) do
                if portal.faction == UtilMod.Faction() then
                    local index = #self.portalRows + 1
                    local y = -66 - (index - 1) * PORTAL_ROW_PITCH
                    local holder = CreateFrame("Frame", nil, portals)
                    holder:SetSize(LIST_WIDTH, PORTAL_ROW_HEIGHT)
                    holder:SetPoint("TOPLEFT", portals, "TOPLEFT", 12, y)

                    local icon = holder:CreateTexture(nil, "ARTWORK")
                    icon:SetSize(PORTAL_ICON, PORTAL_ICON)
                    icon:SetPoint("TOPLEFT", holder, "TOPLEFT", 2, 0)
                    icon:SetTexture(portal.icon)

                    -- Row layout: <icon> <city
                    -- name> <(unlearned) marker, unlearned only> <offer
                    -- check, visible always and disabled while unlearned>.
                    -- The name label takes the mouse so it can carry the
                    -- hover explanation.
                    local nameLabel = CreateLabel(holder, portal.name, 40, -6, 104, "GameFontHighlightSmall")
                    nameLabel:EnableMouse(true)

                    local unlearnedLabel = CreateLabel(holder, "(unlearned)", 148, -6, 80, "GameFontDisableSmall")
                    unlearnedLabel:SetTextColor(0.55, 0.55, 0.55)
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
                    check:SetPoint("TOPLEFT", holder, "TOPLEFT", 232, -2)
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

                    local gLabel = CreateLabel(holder, "g", 310, -6, 12, "GameFontHighlightSmall")
                    local defaultLabel = CreateLabel(holder, "default", 324, -6, 50, "GameFontDisableSmall")
                    local freeLabel = CreateLabel(holder, "|cff78c778FREE|r", 266, -6, 50, "GameFontHighlightSmall")
                    freeLabel:Hide()

                    self.portalRows[#self.portalRows + 1] = {
                        portal = portal, holder = holder, icon = icon, nameLabel = nameLabel,
                        unlearnedLabel = unlearnedLabel,
                        check = check, priceEdit = priceEdit, gLabel = gLabel, defaultLabel = defaultLabel,
                        freeLabel = freeLabel,
                    }
                end
            end

            -- The free/default line (the -166 band), ONE row, entirely in
            -- the left column: the default price block first - coin +
            -- label + box + "g" - then the free-portals check with its
            -- label. Enter or focus loss commits; a portal with its own
            -- price ignores the default. The coin fronts the block, the
            -- label and the "g" sit level on the line.
            self.defaultPriceCoin = portals:CreateTexture(nil, "ARTWORK")
            self.defaultPriceCoin:SetSize(14, 14)
            self.defaultPriceCoin:SetPoint("TOPLEFT", portals, "TOPLEFT", 14, -169)
            self.defaultPriceCoin:SetTexture(ConstantsMod.CoinIcon)
            self.defaultPriceLabel = CreateLabel(portals, "Default price", 34, -171, 90, "GameFontNormalSmall")
            self.defaultPriceEdit = CreateNumericEditBox(portals, 40, MuberDB.defaultPrice,
                "Enter the default advertised price in gold, up to two decimals. 0 means free. A portal with its own price ignores the default.",
                function(self, text)
                    if ServicesMod.SetPrice(nil, text) then self.lastText = text end
                end)
            self.defaultPriceEdit:SetPoint("TOPLEFT", portals, "TOPLEFT", 128, -168)
            self.defaultPriceGLabel = CreateLabel(portals, "g", 172, -171, 12, "GameFontHighlightSmall")

            self.freeCheck = CreateFrame("CheckButton", nil, portals, "UICheckButtonTemplate")
            self.freeCheck:SetSize(24, 24)
            self.freeCheck:SetPoint("TOPLEFT", portals, "TOPLEFT", 200, -166)
            self.freeCheck:SetScript("OnClick", SafeClick(function()
                ServicesMod.SetFree(not MuberDB.free)
            end))
            SetControlTooltip(self.freeCheck, "List every enabled portal at 0 gold. Unchecking restores your saved prices.")
            -- Anchor the label LEFT to the checkbox's RIGHT edge so
            -- its vertical center matches the 24px checkbox.
            self.freePortalsLabel = CreateLabel(portals, "Free portals (all prices 0)", 228, -164, 240, "GameFontHighlightSmall")
            self.freePortalsLabel:ClearAllPoints()
            self.freePortalsLabel:SetPoint("LEFT", self.freeCheck, "RIGHT", 4, 0)

            -- The column divider: a vertical hairline between the portal
            -- rows and the Muber Eats column. It spans the portal rows and
            -- stops above the free/default line (-166), so that line and
            -- the note row below run undivided, full width.
            local divider = portals:CreateTexture(nil, "ARTWORK")
            divider:SetSize(1, 96)
            divider:SetPoint("TOPLEFT", portals, "TOPLEFT", 520, -66)
            divider:SetColorTexture(1, 1, 1, 0.25)
            self.columnDivider = divider

            -- Muber Eats. The mage optionally offers conjured food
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
            -- <icon> <name> <check> <price box> <g|FREE> order with
            -- tightened gaps (the w44 name ends x=602, the check follows at
            -- x=606). The food row aligns with the first portal row (top
            -- -66); the water row sits one 34px pitch below.
            self.muberEatsLabel = CreateLabel(portals, "Muber Eats", 534, -52, 120, "GameFontNormalSmall")

            self.foodIcon = portals:CreateTexture(nil, "ARTWORK")
            self.foodIcon:SetSize(18, 18)
            self.foodIcon:SetPoint("TOPLEFT", portals, "TOPLEFT", 534, -69)
            self.foodIcon:SetTexture(ConstantsMod.MuberEatsIcons.Food)
            self.foodLabel = CreateLabel(portals, "Food", 558, -72, 44, "GameFontHighlightSmall")
            self.offerFoodCheck = CreateFrame("CheckButton", nil, portals, "UICheckButtonTemplate")
            self.offerFoodCheck:SetSize(24, 24)
            self.offerFoodCheck:SetPoint("TOPLEFT", portals, "TOPLEFT", 606, -66)
            self.offerFoodCheck:SetScript("OnClick", SafeClick(function()
                ServicesMod.SetMuberEats("food", not MuberDB.offerFood)
            end))
            SetControlTooltip(self.offerFoodCheck, "Offer conjured food with your portals. 0 means free. Checking with an empty box sets the price to 0.")
            self.foodEdit = CreateNumericEditBox(portals, 40, MuberDB.foodPrice,
                "Enter the food price in gold, up to two decimals. 0 means free.",
                function(self, text)
                    if ServicesMod.SetMuberEatsPrice("food", text) then self.lastText = text end
                end)
            self.foodEdit:SetPoint("TOPLEFT", portals, "TOPLEFT", 636, -68)
            self.foodGLabel = CreateLabel(portals, "g", 680, -70, 12, "GameFontHighlightSmall")
            -- The green FREE marker sits in the "g" suffix's place; the
            -- Refresh swaps the two while a free offer stands. Hidden at
            -- build like the portal rows' free labels.
            self.foodFreeLabel = CreateLabel(portals, "|cff78c778FREE|r", 680, -70, 50, "GameFontHighlightSmall")
            self.foodFreeLabel:Hide()

            self.waterIcon = portals:CreateTexture(nil, "ARTWORK")
            self.waterIcon:SetSize(18, 18)
            self.waterIcon:SetPoint("TOPLEFT", portals, "TOPLEFT", 534, -103)
            self.waterIcon:SetTexture(ConstantsMod.MuberEatsIcons.Water)
            self.waterLabel = CreateLabel(portals, "Water", 558, -106, 44, "GameFontHighlightSmall")
            self.offerWaterCheck = CreateFrame("CheckButton", nil, portals, "UICheckButtonTemplate")
            self.offerWaterCheck:SetSize(24, 24)
            self.offerWaterCheck:SetPoint("TOPLEFT", portals, "TOPLEFT", 606, -100)
            self.offerWaterCheck:SetScript("OnClick", SafeClick(function()
                ServicesMod.SetMuberEats("water", not MuberDB.offerWater)
            end))
            SetControlTooltip(self.offerWaterCheck, "Offer conjured water with your portals. 0 means free. Checking with an empty box sets the price to 0.")
            self.waterEdit = CreateNumericEditBox(portals, 40, MuberDB.waterPrice,
                "Enter the water price in gold, up to two decimals. 0 means free.",
                function(self, text)
                    if ServicesMod.SetMuberEatsPrice("water", text) then self.lastText = text end
                end)
            self.waterEdit:SetPoint("TOPLEFT", portals, "TOPLEFT", 636, -102)
            self.waterGLabel = CreateLabel(portals, "g", 680, -104, 12, "GameFontHighlightSmall")
            self.waterFreeLabel = CreateLabel(portals, "|cff78c778FREE|r", 680, -104, 50, "GameFontHighlightSmall")
            self.waterFreeLabel:Hide()

            -- The single global driver note. The row spans the full
            -- width: the icon fronts it on the content's left margin, the
            -- label anchors RIGHT to the box's LEFT edge (the
            -- free-portals label pattern) so it centers on the 24px box,
            -- and the box stretches to x=796. The 64-char cap rides with
            -- SetMaxLetters and Services.SetNote is the writer of record.
            -- The note rides the beacon's field 11 and shows in the Find
            -- tab for the selected listing.
            self.noteIcon = portals:CreateTexture(nil, "ARTWORK")
            self.noteIcon:SetSize(18, 18)
            self.noteIcon:SetPoint("TOPLEFT", portals, "TOPLEFT", 12, -197)
            self.noteIcon:SetTexture(ConstantsMod.NoteIcon)
            self.noteEdit = CreateTextEditBox(portals, 678, MuberDB.note,
                "A note riders see when they select your listing (max 64 characters). Leave it empty for no note.",
                function(self, text)
                    if ServicesMod.SetNote(text) then self.lastText = text end
                end)
            self.noteEdit:SetPoint("TOPLEFT", portals, "TOPLEFT", 118, -194)
            self.noteLabel = CreateLabel(portals, "Driver note", 12, -324, 80, "GameFontNormalSmall")
            self.noteLabel:ClearAllPoints()
            self.noteLabel:SetPoint("RIGHT", self.noteEdit, "LEFT", -4, 0)

            -- Inbound requests get their own titled section filling the
            -- band below the note row, visually separated by a full-width
            -- hairline. The ten-row pool starts at -248 with the
            -- REQUEST_ROW_PITCH; the last row ends at -522, inside the
            -- -524 content bottom. Overflow beyond the pool collapses
            -- into a "+N more" line (RefreshPortals).
            local separator = portals:CreateTexture(nil, "ARTWORK")
            separator:SetSize(LIST_WIDTH, 1)
            separator:SetPoint("TOPLEFT", portals, "TOPLEFT", 12, -220)
            separator:SetColorTexture(1, 1, 1, 0.25)
            self.requestSeparator = separator
            self.requestsTitle = CreateLabel(portals, "Requests (0)", 12, -226, 300, "GameFontNormal")
            for index = 1, ConstantsMod.MaxVisibleRequests do
                local y = -248 - ((index - 1) * REQUEST_ROW_PITCH)
                local rowHolder = CreateFrame("Frame", nil, portals)
                rowHolder:SetSize(LIST_WIDTH, 22)
                rowHolder:SetPoint("TOPLEFT", portals, "TOPLEFT", 12, y)
                rowHolder.label = CreateLabel(rowHolder, "", 0, 0, 620, "GameFontHighlightSmall")
                -- RefreshPortals() wires per-item Accept/Decline handlers
                -- before showing a row; the creation-time handlers are no-ops
                -- so a stale row index can never fire ReplyToRequest.
                -- The label widens with the row and the answer
                -- buttons shift right to keep the row spanning the content;
                -- Decline ends at x=802, inside the 808px row.
                rowHolder.accept = CreateButton(rowHolder, "Accept", 640, 0, 72, 22, function() end)
                rowHolder.decline = CreateButton(rowHolder, "Decline", 718, 0, 84, 22, function() end)
                self.requestRows[index] = rowHolder
            end
        end

        -- ----- Statistics tab -----
        -- Two columns of plain text rows (driver side left, rider side
        -- right); the pool is fixed and RefreshStats shows or hides each
        -- label as the row list changes. This tab sits
        -- ahead of Network; the
        -- tab id stays "stats", so selection and refresh dispatch are
        -- unchanged.
        local stats = AddTab("stats", "Statistics", tabIcons.Stats)
        self.statsLines = { provider = {}, rider = {} }
        for _, key in ipairs({ "provider", "rider" }) do
            for index = 1, STATS_LABELS_PER_COLUMN do
                local label = CreateLabel(stats, "", STATS_COLUMN_X[key], -12 - (index - 1) * STATS_LINE_PITCH,
                    390, "GameFontHighlightSmall")
                label:Hide()
                self.statsLines[key][index] = label
            end
        end

        -- ----- Network tab -----
        -- The taller window lets the status lines breathe (24px pitch) and
        -- pushes the buttons and footer paragraph down with them.
        local network = AddTab("network", "Network", tabIcons.Network)
        self.networkLines = {}
        for index = 1, 3 do
            self.networkLines[index] = CreateLabel(network, "", 12, -12 - (index - 1) * 24, LIST_WIDTH, "GameFontHighlightSmall")
        end
        -- The network toggle is the primary control on this tab, so
        -- it sits first; Network Test and Help follow. The label and tooltip
        -- flip with the channel state in RefreshNetwork().
        self.networkButton = CreateButton(network, "Leave MuberNet", 12, -92, 150, 26, function()
            if TransportMod.OnNetwork() then
                NS.Mod("Core.Commands").Disconnect()
            else
                NS.Mod("Core.Commands").Connect()
            end
        end, "Leave MuberNet: stop all Muber traffic and stop offering portals. Rejoin with this button; offering restarts only from My Portals.")
        CreateButton(network, "Network Test", 170, -92, 110, 26, function() DiagnosticsMod.Run() end,
            "Run the local network self-test.")
        CreateButton(network, "Help", 288, -92, 80, 26, function() NS.Mod("Core.Commands").Help() end)

        -- The old footer paragraph, moved here as wrapped grey help text.
        -- It explains the network concepts once, on the tab about them,
        -- instead of at the bottom of every view.
        local footer = CreateLabel(network,
            "Muber network presence is separate from portal advertising: you can connect and help peer discovery without knowing any Portal spells. A Network Test checks local protocol handling and outgoing API acceptance; a second Muber client is required to confirm remote delivery. Portal casting, grouping, and payment remain manual.",
            12, -140, LIST_WIDTH, "GameFontDisableSmall")
        footer:SetWordWrap(true)

        -- Full-width tab strip (MUB-46): every tab shares the content width
        -- evenly, so the strip always spans CONTENT_WIDTH whether there are
        -- four tabs (non-mage: Find, Favorites, Statistics, Network) or five
        -- (mage adds My Portals). The count is only final after the last
        -- AddTab, so this runs once here: each button is resized and
        -- repositioned to an equal share, left-aligned from CONTENT_LEFT.
        -- ClearAllPoints first because the button was provisionally anchored
        -- in CreateTabButton; a plain Button carries no template anchors, so
        -- clearing drops nothing needed. The icon, label and selection bar
        -- anchor to the button itself and follow automatically; only the
        -- button's own frame-relative anchor and the two full-width textures
        -- (highlight, selection bar) are set here.
        do
            local count = #self.tabOrder
            if count > 0 then
                local tabWidth = math.floor((CONTENT_WIDTH - (count - 1) * TAB_GAP) / count)
                for index, id in ipairs(self.tabOrder) do
                    local entry = self.tabs[id]
                    local x = CONTENT_LEFT + (index - 1) * (tabWidth + TAB_GAP)
                    entry.button:ClearAllPoints()
                    entry.button:SetPoint("TOPLEFT", frame, "TOPLEFT", x, TAB_TOP)
                    entry.button:SetSize(tabWidth, TAB_HEIGHT)
                    entry.button.highlight:SetSize(tabWidth, TAB_HEIGHT)
                    entry.selectedBar:SetSize(tabWidth, 2)
                end
            end
        end

        self.frame = frame
    end

    self.frame:Show()
    -- The window always opens on Find: the last
    -- tab is not remembered and pending requests do not switch a Mage to
    -- My Portals; the badge is the only hint. Under lockdown the tab switch
    -- is skipped silently and only the text refresh runs.
    if UtilMod.CanMutateUI() then
        self:SelectTab("find")
    else
        self:Refresh()
    end
end