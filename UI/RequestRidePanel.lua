-- Request a Ride tab request panel: the request box build (portal and
-- Muber Eats check rows, rate row) and its refresh. The methods
-- live on the shared UI table; geometry is read from
-- LayoutMod.CurrentGeometry() at build time, the same source
-- UI:BuildRequestRideTab uses.
local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

NS.Module("UI.RequestRidePanel", { "Core.Constants", "Core.Theme", "Core.Layout", "Core.Appearance", "Core.Util", "Services.PortalServices", "UI.Widgets", "UI.MainFrame" })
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
local AddHeader = WidgetsMod.AddHeader

local PORTAL_ROW_TOP, PORTAL_ROW_PITCH, PORTAL_MAX = -498, 28, 3
local EATS_COLUMN_X = 346
local RATE_LABEL_CHAR_PITCH, RATE_LABEL_GAP = 9.5, 8

local function RateLabelWidth(label, text)
    if label and type(label.GetStringWidth) == "function" then
        return math.ceil(label:GetStringWidth()) + 4
    end
    return RATE_LABEL_CHAR_PITCH * #(text or "")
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


function UI:BuildRequestRidePanel(requestRide)
    local modern = AppearanceMod.IsModern()
    local geo = LayoutMod.CurrentGeometry()
    local LIST_WIDTH = geo.FindListWidth
    local REQUEST_BOX_TOP, REQUEST_BOX_HEIGHT = (modern and -(geo.FindRequestCardTop - 100) or geo.FindRequestCardTop), geo.FindRequestCardHeight
    local rowTop = modern and -450 or PORTAL_ROW_TOP
    self.requestRowTop = rowTop
    -- The request box: the hairline border around the whole
    -- request section. It spans the header through the rate row, which sits
    -- inside the box. Always shown: the section always carries the
    -- no-selection hint, so there is no state where the box would be empty.
    -- insets everything inside the box by 12px so the content clears
    -- the border.
    -- Modern request card internals shift +48 with the box top.
    -- Build-local, never the file-local: assigning PORTAL_ROW_TOP
    -- permanently would leak the Modern value into the next Classic
    -- build and push the rows above the Classic box top. RefreshRequestRide
    -- reads self.requestRowTop for the same reason.
    -- The border reads the theme panel-border token at build time, so
    -- a theme rebuild (UI:Rebuild) repaints it like every other panel;
    -- the fill follows Theme.PanelFill the same way.
    self.requestBox = WidgetsMod.CreateBoxedPanel(requestRide, 12, REQUEST_BOX_TOP,
        LIST_WIDTH, REQUEST_BOX_HEIGHT, ThemeMod.PanelBorder())

    -- Request panel inside the box, inset 12px from the border.
    -- The driver line is the card's first inner row, 12px below the
    -- card top (Modern -406, Default -462): same offset in both.
    self.selectedInfo = CreateLabel(requestRide, "Select a Driver above to request a portal.", 24, REQUEST_BOX_TOP - 12, 430, "GameFontHighlight")
    -- Two gold column headings under the driver line, one per request
    -- column (the same AddHeader gold as the Filter and column labels).
    -- They only make sense once a driver is selected, so they start
    -- hidden and RefreshRequestRide toggles them with the selection.
    self.portalHeading = AddHeader(requestRide, "Portal", 24, modern and -430 or -478, 120)
    self.portalHeading:Hide()
    self.eatsHeading = AddHeader(requestRide, "Muber Eats", EATS_COLUMN_X, modern and -430 or -478, 120)
    self.eatsHeading:Hide()
    -- The vertical hairline between the portal rows and the Muber Eats
    -- column, spanning the rows like the Offer Rides divider.
    local requestColumnDivider = requestRide:CreateTexture(nil, "ARTWORK")
    requestColumnDivider:SetSize(1, PORTAL_ROW_PITCH * 2 + 24)
    requestColumnDivider:SetPoint("TOPLEFT", requestRide, "TOPLEFT", EATS_COLUMN_X - 14, rowTop)
    local dividerHairline = ThemeMod.Hairline()
    requestColumnDivider:SetColorTexture(dividerHairline[1], dividerHairline[2], dividerHairline[3], dividerHairline[4])
    requestColumnDivider:Hide()
    self.requestColumnDivider = requestColumnDivider

    -- Portal check rows, one per portal the selected listing offers
    -- (max 3), top to down. Checking one deselects the others; the
    -- tooltip rides on the check itself.
    self.requestPortalRows = {}
    for index = 1, PORTAL_MAX do
        local check = CreateFrame("CheckButton", nil, requestRide, "UICheckButtonTemplate")
        check:SetSize(24, 24)
        check:SetPoint("TOPLEFT", requestRide, "TOPLEFT", 24, rowTop - (index - 1) * PORTAL_ROW_PITCH)
        check:SetScript("OnClick", SafeClick(function(self)
            if not self.portalCode then return end
            UI.selectedPortal = (UI.selectedPortal == self.portalCode) and nil or self.portalCode
            UI:Refresh()
        end))
        local icon = requestRide:CreateTexture(nil, "ARTWORK")
        icon:SetSize(24, 24)
        icon:SetPoint("LEFT", check, "RIGHT", 8, 0)
        local label = CreateLabel(requestRide, "", 0, 0, 230, "GameFontHighlight")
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
    self.requestButton = CreateButton(requestRide, "Request Ride", 470, REQUEST_BOX_TOP - 12, 140, 26, function()
        if UI.selectedDriver and UI.selectedPortal then
            -- The ticked muberxXEats ride as the request flag.
            -- Only shown checks contribute (RefreshRequestRide clears a hidden
            -- check's flag), so a stale tick can never ride.
            local muberxXEats
            if UI.findFood and UI.findWater then muberxXEats = "FW"
            elseif UI.findFood then muberxXEats = "F"
            elseif UI.findWater then muberxXEats = "W" end
            ServicesMod.RequestPortal(UI.selectedDriver, UI.selectedPortal, muberxXEats)
        end
    end, nil, true)
    self.requestButton:SetEnabled(false)
    -- Hidden until a driver is selected (RefreshRequestRide shows it, disabled,
    -- for a selection with no portal checked yet).
    self.requestButton:Hide()

    -- The Muber Eats request row. Each check shows only when the
    -- selected Driver offers that Muber Eats (RefreshRequestRide gates on the
    -- listing) and the label carries the offered price. Built hidden so a
    -- client with no selection never shows a stale row; the click toggles
    -- the rider-side flag and re-syncs through RefreshRequestRide.
    -- The Muber Eats checks live in the right column, same row shape as
    -- the portal rows: check, icon, label. RefreshRequestRide packs the offered
    -- checks from the first row, so a lone water takes the top row.
    self.foodCheck = CreateFrame("CheckButton", nil, requestRide, "UICheckButtonTemplate")
    self.foodCheck:SetSize(24, 24)
    self.foodCheck:SetPoint("TOPLEFT", requestRide, "TOPLEFT", EATS_COLUMN_X, rowTop)
    self.foodCheck:SetScript("OnClick", SafeClick(function()
        UI.findFood = not UI.findFood
        UI:Refresh()
    end))
    SetControlTooltip(self.foodCheck, "Request conjured food with the portal")
    -- The requestRide* prefix keeps these handles distinct from the My
    -- Portals offer row's foodIcon/foodLabel/waterIcon/waterLabel. Both
    -- tabs once wrote the same four names, so the Offer Rides build (last)
    -- left the handles pointing at its own widgets and RefreshRequestRide's hide
    -- branch hid the Offer Rides offer icons whenever no listing was
    -- selected - the missing-icons bug this naming prevents.
    self.findFoodIcon = requestRide:CreateTexture(nil, "ARTWORK")
    self.findFoodIcon:SetSize(24, 24)
    self.findFoodIcon:SetPoint("LEFT", self.foodCheck, "RIGHT", 8, 0)
    self.findFoodIcon:SetTexture(ConstantsMod.MuberXEatsIcons.Food)
    self.findFoodLabel = CreateLabel(requestRide, "", 0, 0, 140, "GameFontHighlight")
    self.findFoodLabel:ClearAllPoints()
    self.findFoodLabel:SetPoint("LEFT", self.findFoodIcon, "RIGHT", 8, 0)
    self.waterCheck = CreateFrame("CheckButton", nil, requestRide, "UICheckButtonTemplate")
    self.waterCheck:SetSize(24, 24)
    self.waterCheck:SetPoint("TOPLEFT", requestRide, "TOPLEFT", EATS_COLUMN_X, rowTop - PORTAL_ROW_PITCH)
    self.waterCheck:SetScript("OnClick", SafeClick(function()
        UI.findWater = not UI.findWater
        UI:Refresh()
    end))
    SetControlTooltip(self.waterCheck, "Request conjured water with the portal")
    self.findWaterIcon = requestRide:CreateTexture(nil, "ARTWORK")
    self.findWaterIcon:SetSize(24, 24)
    self.findWaterIcon:SetPoint("LEFT", self.waterCheck, "RIGHT", 8, 0)
    self.findWaterIcon:SetTexture(ConstantsMod.MuberXEatsIcons.Water)
    self.findWaterLabel = CreateLabel(requestRide, "", 0, 0, 140, "GameFontHighlight")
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
    self.noEatsLabel = CreateLabel(requestRide, "No Food/Water offered", EATS_COLUMN_X, rowTop - 6, 200, "GameFontDisable")
    self.noEatsLabel:Hide()

    self.outgoingInfo = CreateLabel(requestRide, "No portal requests sent.", 24, modern and -546 or -594, LIST_WIDTH, "GameFontHighlight")
    self.requestAgainButton = CreateButton(requestRide, "Request again", 1100, modern and -542 or -590, 116, 22, function()
        local latest = MuberXDB and MuberXDB.outgoing and MuberXDB.outgoing[1]
        -- Acts on the latest outgoing request itself, not on the Request a Ride
        -- selection: the handler reads latest.driver, so a click can
        -- never re-send to the wrong driver even when the selection
        -- has moved on or the listing has been dropped.
        if latest and latest.driver and latest.portalCode then
            ServicesMod.RequestPortal(latest.driver, latest.portalCode, latest.muberxXEats)
        end
    end, "Re-send the same request")
    self.requestAgainButton:Hide()
    -- Cancel sits 16px left of Request again (968 + 116 = 1084, then
    -- the gap), same row and height, inside the 1228-wide request box.
    self.cancelRequestButton = CreateButton(requestRide, "Cancel", 968, modern and -542 or -590, 116, 22, function()
        local latest = MuberXDB and MuberXDB.outgoing and MuberXDB.outgoing[1]
        -- Same latest-request rule as Request again: the handler reads
        -- latest.driver, so it withdraws exactly the request the
        -- outgoing line names, selection or not.
        if latest and latest.driver and latest.portalCode then
            ServicesMod.CancelOutgoingRequest(latest.driver, latest.portalCode)
        end
    end, "Withdraw this pending request")
    self.cancelRequestButton:Hide()

    -- The rate-driver row. Five star buttons appear while any
    -- outgoing ride is Accepted or Completed and unreviewed (the same predicate
    -- Services.SendReview scans with); "Rated N/5" replaces them once the
    -- newest ride is rated. Built hidden so a fresh client never shows a
    -- stale row. The rate row sits inside the request box (box bottom
    -- -629), inset 12px from the border like every other control in the
    -- box; the stars at y=-605 end well above the content bottom.
    self.rateLabel = CreateLabel(requestRide, "Rate the ride:", 24, modern and -568 or -616, nil, "GameFontHighlight")
    -- One clean line at any name length: the width is the measured
    -- text width, and wrapping stays off as the backstop.
    self.rateLabel:SetWordWrap(false)
    local resetWidth = RateLabelWidth(self.rateLabel, "Rate the ride:")
    self.rateLabel:SetWidth(resetWidth)
    self.rateStars = {}
    -- The stars start as the off cell and hovering star N lights
    -- stars 1..N. The art is a texture child rather than the
    -- button's normal texture because SetAtlas lives on textures,
    -- not on Buttons.
    local function PaintStars(hovered)
        for index, star in ipairs(self.rateStars) do
            WidgetsMod.SetStar(star.starTex, index <= hovered)
        end
    end
    for rating = 1, 5 do
        local star = CreateFrame("Button", nil, requestRide, nil)
        star:SetSize(12, 12)
        -- Midpoint anchor to the label: the star centre rides the
        -- label's vertical centre whatever the font metrics are.
        star:SetPoint("LEFT", self.rateLabel, "RIGHT", RATE_LABEL_GAP + (rating - 1) * 16, 0)
        local starTex = star:CreateTexture(nil, "ARTWORK")
        starTex:SetSize(12, 12)
        starTex:SetPoint("TOPLEFT", star, "TOPLEFT")
        WidgetsMod.SetStar(starTex, false)
        star.starTex = starTex
        star:RegisterForClicks("LeftButtonUp")
        star:SetScript("OnClick", SafeClick(function()
            -- SendReview refreshes the window itself on success.
            ServicesMod.SendReview(rating)
        end))
        -- The tooltip pair goes on first, then the hover paint wraps
        -- it: SetControlTooltip assigns OnEnter/OnLeave outright, so
        -- setting the paint handlers before it would lose them.
        SetControlTooltip(star, "Rate this driver " .. rating .. "/5")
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
    -- Skip and Skip all chain right of the last star and show and
    -- hide with the stars: they leave an unrated ride out of the
    -- rate queue permanently instead of blocking newer rides.
    self.skipReviewButton = CreateButton(requestRide, "Skip", 0, 0, 72, 22, function()
        ServicesMod.SkipReview()
    end)
    self.skipReviewButton:ClearAllPoints()
    self.skipReviewButton:SetPoint("LEFT", self.rateStars[5], "RIGHT", 8, 0)
    SetControlTooltip(self.skipReviewButton, "Skip rating this ride. It leaves the rate queue permanently.")
    self.skipAllButton = CreateButton(requestRide, "Skip all", 0, 0, 88, 22, function()
        ServicesMod.SkipAllReviews()
    end)
    self.skipAllButton:ClearAllPoints()
    self.skipAllButton:SetPoint("LEFT", self.skipReviewButton, "RIGHT", 8, 0)
    SetControlTooltip(self.skipAllButton, "Skip rating every unrated ride. All of them leave the rate queue permanently.")
    self.skipReviewButton:Hide()
    self.skipAllButton:Hide()
    self.rateRatedLabel = CreateLabel(requestRide, "", 24 + resetWidth + RATE_LABEL_GAP, modern and -568 or -616, 300, "GameFontHighlight")
    self.rateLabel:Hide()
    self.rateRatedLabel:Hide()

    -- The manual-portal caveat at the bottom of the Request a Ride tab, where a
    -- rider reads it right after the
    -- request and rate flow. Below the request box (bottom -634), on the
    -- content's left margin, inside the content bottom (-644).
    self.manualNote = CreateLabel(requestRide,
        "Portal casting, grouping, and payment remain manual.",
        12, modern and -606 or -638, LIST_WIDTH, "GameFontDisable")
end

function UI:RefreshRequestRidePanel(selected)
    if selected then
        -- One SetText for the whole line: FontStrings have no .text field
        -- (only GetText()), so appending to a previous value must go
        -- through a local, not the frame.
        local info = "Request a portal from " ..
            ThemeMod.MageCode() .. UtilMod.ShortName(self.selectedDriver) .. "|r"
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
                    or UtilMod.FormatGoldText(price)) .. ")")
            entry.label:Show()
            entry.portalCode = portal.code
            SetControlTooltip(entry.check, "Request a portal to " .. portal.name)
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
    -- The requestRide* handles are the Request a Ride request row's own widgets; the
    -- Offer Rides offer row's foodIcon/waterIcon are never touched here, so a
    -- Request a Ride refresh can no longer hide them.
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
            (UtilMod.MuberXEatsIsFree(selected.food) and ThemeMod.PositiveCode() .. "FREE|r"
                or UtilMod.FormatGoldText(selected.food)) .. ")")
        self.findFoodLabel:Show()
        self.foodCheck:ClearAllPoints()
        self.foodCheck:SetPoint("TOPLEFT", self.requestRideFrame, "TOPLEFT", EATS_COLUMN_X, self.requestRowTop - eatsRow * PORTAL_ROW_PITCH)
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
            (UtilMod.MuberXEatsIsFree(selected.water) and ThemeMod.PositiveCode() .. "FREE|r"
                or UtilMod.FormatGoldText(selected.water)) .. ")")
        self.findWaterLabel:Show()
        self.waterCheck:ClearAllPoints()
        self.waterCheck:SetPoint("TOPLEFT", self.requestRideFrame, "TOPLEFT", EATS_COLUMN_X, self.requestRowTop - eatsRow * PORTAL_ROW_PITCH)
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
    local latest = MuberXDB.outgoing[1]
    if latest then
        local portal = ConstantsMod.PortalByCode[latest.portalCode]
        local color = "|cffffffff"
        if latest.status == "Pending" or latest.status == "Queued" then color = "|cffffff00"
        elseif latest.status == "Accepted" or latest.status == "Completed" then color = ThemeMod.PositiveCode()
        elseif latest.status == "Declined" or latest.status == "Cancelled" then color = ThemeMod.NegativeCode()
        elseif latest.status == "Expired" then color = ThemeMod.WarningCode() end
        -- Paid/Unpaid on a paid accepted or completed ride, from
        -- paidAt: a free ride never sets it, so it shows no marker.
        local paymentText = ""
        if (latest.status == "Accepted" or latest.status == "Completed") and (tonumber(latest.price) or 0) > 0 then
            paymentText = latest.paidAt
                and " - " .. ThemeMod.PositiveCode() .. "Paid|r"
                or " - " .. ThemeMod.NegativeCode() .. "Unpaid|r"
        end
        self.outgoingInfo:SetText("Latest request: " ..
            ThemeMod.MageCode() .. UtilMod.ShortName(latest.driver) .. "|r - " ..
            (portal and portal.name or latest.portalCode) .. " - " .. color .. tostring(latest.status) .. "|r" .. paymentText)
    else
        self.outgoingInfo:SetText("No portal requests sent.")
    end
    if self.requestAgainButton then
        -- Both buttons belong to the latest outgoing request, whose
        -- line above is selection-independent: gate them on the record
        -- alone. Tying them to the Request a Ride selection stranded a live
        -- Pending request with no Cancel once a not-found line dropped
        -- the listing and cleared the selection.
        -- Request again re-sends only a refused request. A live
        -- Pending or Queued request is already on its way, so a
        -- second send would be a duplicate; settled records
        -- (Expired, Cancelled, Completed) and Accepted rides have
        -- nothing to re-send either.
        self.requestAgainButton:SetShown(latest ~= nil and latest.driver ~= nil and latest.portalCode ~= nil
            and latest.status == "Declined")
    end
    if self.cancelRequestButton then
        -- Cancel only withdraws a live unanswered request; settled
        -- and accepted records have nothing to withdraw.
        local latest = MuberXDB and MuberXDB.outgoing and MuberXDB.outgoing[1]
        self.cancelRequestButton:SetShown(latest ~= nil and latest.driver ~= nil and latest.portalCode ~= nil
            and (latest.status == "Pending" or latest.status == "Queued"))
    end

    -- The rate-driver row. Stars while any outgoing ride is
    -- Accepted or Completed and unreviewed - the same newest-first predicate
    -- Services.SendReview scans with - otherwise "Rated N/5" for the newest
    -- rated ride, and hidden when nothing is rateable. The rating is read
    -- defensively (validated on read, like paidAt), so a hand-crafted record
    -- can never print "Rated /5".
    local pendingRide
    for _, candidate in ipairs(MuberXDB.outgoing) do
        -- reviewSkipped: the driver was offline when the rating was
        -- sent, so the pending rating was dropped permanently.
        if (candidate.status == "Accepted" or candidate.status == "Completed") and not candidate.reviewed and not candidate.reviewSkipped then pendingRide = candidate; break end
    end
    -- The Rated state describes the latest ride only: it shows
    -- when the newest outgoing record itself is the reviewed one,
    -- as brief confirmation right after rating. Any newer record
    -- (a sent request, a decline, a skip) hides it, since an older
    -- rating on a request-box row reads as if it belonged to the
    -- ride the user is looking at now.
    local ratedRating
    local newest = MuberXDB.outgoing[1]
    if newest and newest.reviewed and tonumber(newest.rating) then
        ratedRating = tonumber(newest.rating)
    end
    if pendingRide then
        -- Name the driver the stars will rate: with several Accepted
        -- rides the target is the newest unrated one, and a bare
        -- "Rate the ride:" leaves the rider guessing. The label
        -- width follows the actual name and the stars shift with
        -- it, so the row stays one clean line at any name length.
        local labelText = "Rate " .. UtilMod.ShortName(pendingRide.driver) .. ":"
        self.rateLabel:SetText(labelText)
        local labelWidth = RateLabelWidth(self.rateLabel, labelText)
        self.rateLabel:SetWidth(labelWidth)
        for index, star in ipairs(self.rateStars) do
            star:ClearAllPoints()
            star:SetPoint("LEFT", self.rateLabel, "RIGHT", RATE_LABEL_GAP + (index - 1) * 16, 0)
            star:Show()
        end
        self.rateLabel:Show()
        self.rateRatedLabel:Hide()
        self.skipReviewButton:Show()
        self.skipAllButton:Show()
    elseif ratedRating then
        self.rateLabel:SetText("Rate the ride:")
        local labelWidth = RateLabelWidth(self.rateLabel, "Rate the ride:")
        self.rateLabel:SetWidth(labelWidth)
        self.rateRatedLabel:ClearAllPoints()
        self.rateRatedLabel:SetPoint("TOPLEFT", self.requestRideFrame, "TOPLEFT", 24 + labelWidth + RATE_LABEL_GAP, AppearanceMod.IsModern() and -568 or -616)
        self.rateLabel:Show()
        for _, star in ipairs(self.rateStars) do star:Hide() end
        self.skipReviewButton:Hide()
        self.skipAllButton:Hide()
        self.rateRatedLabel:SetText("Rated " .. tostring(ratedRating) .. "/5")
        self.rateRatedLabel:Show()
    else
        self.rateLabel:Hide()
        for _, star in ipairs(self.rateStars) do star:Hide() end
        self.rateRatedLabel:Hide()
        self.skipReviewButton:Hide()
        self.skipAllButton:Hide()
    end

    -- The request button shows only for a selected driver, and disables
    -- until a portal check is ticked; food and water alone never enable
    -- it. Show/Hide and SetEnabled are lockdown-sensitive, so they apply
    -- only outside combat and the next refresh re-applies them. The
    -- OnClick guard stays as defense either way.
    local canRequest = self.selectedDriver ~= nil and self.selectedPortal ~= nil
    if UtilMod.CanMutateUI() then
        if self.selectedDriver then self.requestButton:Show() else self.requestButton:Hide() end
        self.requestButton:SetEnabled(canRequest)
    end
end
