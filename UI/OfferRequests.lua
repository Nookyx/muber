-- Offer Rides requests section: the incoming Accepted/Pending rows
-- refreshed by UI:RefreshOfferRidesRequests. Split out of UI/OfferRidesTab.lua
-- (which owns the offer form and UI:BuildOfferRidesTab) so the grouped
-- requests rendering lives in one file; the method stays on the UI
-- table so the Refresh dispatch and the tests see it like every other
-- tab method. ShowWhenFree is passed in from UI:RefreshOfferRides, which
-- owns the combat-deferred show helper.

local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

NS.Module("UI.OfferRequests", { "Core.Constants", "Core.Theme", "Core.Util", "Services.PortalServices", "UI.Widgets", "UI.MainFrame", "UI.OfferRidesTab" })
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local ThemeMod = NS.Mod("Core.Theme")
local ServicesMod = NS.Mod("Services.PortalServices")
local WidgetsMod = NS.Mod("UI.Widgets")
local UI = NS.UI
local SafeClick = WidgetsMod.SafeClick
local SetControlTooltip = WidgetsMod.SetControlTooltip
local CreateLabel = WidgetsMod.CreateLabel
local CreateButton = WidgetsMod.CreateButton
local AddRowHover = WidgetsMod.AddRowHover

-- Request-row geometry: must match the build-time geometry in
-- UI/OfferRidesTab.lua, where the scroll viewport is 13 * REQUEST_ROW_PITCH
-- tall and every row is PORTAL_LIST_WIDTH wide.
local PORTAL_LIST_WIDTH = 1228
local REQUEST_ROW_PITCH = 28

-- Fallback advance for a name measurement when GetStringWidth is
-- unavailable, matching the rate-label fallback in RequestRidePanel.
local REQUEST_NAME_CHAR_PITCH = 9.5

-- Measured width of plain text (no colour codes) in the row's font,
-- through a hidden FontString the caller owns. The fallback prices
-- the same text at a flat per-character pitch.
local function MeasureTextWidth(measure, text)
    measure:SetText(text or "")
    if type(measure.GetStringWidth) == "function" then
        return math.ceil(measure:GetStringWidth())
    end
    return math.ceil(REQUEST_NAME_CHAR_PITCH * #(text or ""))
end

-- One request row inside the scroll child. Created on demand by
-- RefreshOfferRides so any number of accepted and pending lines is
-- reachable; the Accept/Decline handlers are wired per refresh.
local function CreateRequestRow(scrollChild, index)
    local rowHolder = CreateFrame("Frame", nil, scrollChild)
    rowHolder:SetSize(PORTAL_LIST_WIDTH, 22)
    rowHolder:SetPoint("TOPLEFT", scrollChild, "TOPLEFT", 0, -((index - 1) * REQUEST_ROW_PITCH))
    -- The request rows are data rows like the Request a Ride listing and the
    -- favorites blocks: they take the mouse and carry the shared
    -- hover highlight (the child buttons still own their clicks).
    rowHolder:EnableMouse(true)
    AddRowHover(rowHolder)
    -- The label anchors LEFT-to-LEFT so its edge midpoint carries the
    -- row's vertical centre. Accept anchors 12px right of the label's
    -- right edge (LEFT-to-RIGHT, y 0), so the buttons follow the row
    -- text instead of sitting at a fixed x; Decline chains 8px right
    -- of Accept. The buttons are 16 tall in the 22-tall row, so they
    -- sit inside the row fill instead of cutting through it.
    rowHolder.label = CreateLabel(rowHolder, "", 0, 0, nil, "GameFontHighlight")
    rowHolder.label:ClearAllPoints()
    rowHolder.label:SetPoint("LEFT", rowHolder, "LEFT", 0, 0)
    -- RefreshOfferRides sizes the label to its measured text, so the
    -- answer buttons chain off a real right edge and the line never
    -- wraps onto a second line inside the 22px row.
    rowHolder.label:SetWordWrap(false)
    -- Hidden measuring FontString for the name button below: same
    -- font as the label, plain text only, so GetStringWidth measures
    -- the name glyphs and not the label's colour codes. Never shown
    -- and never takes the mouse.
    rowHolder.nameMeasure = rowHolder:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    rowHolder.nameMeasure:Hide()
    -- The mage name is the row's only whisper hit area: a transparent
    -- button over the name glyphs only, sized per refresh from the
    -- measured name. Left click preps a whisper straight away, right
    -- click opens the context menu (Whisper and Invite), the same one
    -- the Request a Ride driver rows open. The worst case, a 25-char name, still ends
    -- well before the destination and price text. Created before
    -- the answer buttons
    -- so they stay on top of it if a measurement ever overshoots.
    -- The rider's rating as a star pair after the label, on every
    -- kind: the request-time average, or the blend with the rating
    -- just given once the driver rates the rider. Chained off the
    -- label's right edge like the answer buttons, and the first
    -- button re-anchors past it per refresh. A transparent hover
    -- button spans the pair for the tooltip: a Texture takes no
    -- mouse or scripts, so the tooltip cannot ride on the star.
    rowHolder.ratingIcon = rowHolder:CreateTexture(nil, "ARTWORK")
    rowHolder.ratingIcon:SetSize(12, 12)
    rowHolder.ratingIcon:SetPoint("LEFT", rowHolder.label, "RIGHT", 12, 0)
    rowHolder.ratingIcon:Hide()
    rowHolder.ratingText = rowHolder:CreateFontString(nil, "ARTWORK", "GameFontHighlight")
    rowHolder.ratingText:SetPoint("LEFT", rowHolder.ratingIcon, "RIGHT", 4, 0)
    rowHolder.ratingText:SetJustifyH("LEFT")
    rowHolder.ratingText:Hide()
    rowHolder.ratingHover = CreateFrame("Button", nil, rowHolder)
    rowHolder.ratingHover:SetSize(0, 22)
    rowHolder.ratingHover:SetPoint("LEFT", rowHolder.label, "RIGHT", 12, 0)
    rowHolder.ratingHover:Hide()
    rowHolder.nameButton = CreateFrame("Button", nil, rowHolder)
    rowHolder.nameButton:SetSize(0, 22)
    rowHolder.nameButton:SetPoint("LEFT", rowHolder.label, "LEFT", 0, 0)
    rowHolder.nameButton:RegisterForClicks("LeftButtonUp", "RightButtonUp")
    rowHolder.nameButton:SetScript("OnClick", SafeClick(function(self, button)
        if button == "RightButton" then
            WidgetsMod.OpenWhisperContextMenu(self, self.whisperName, self.inviteName)
        else
            WidgetsMod.OpenWhisper(self.whisperName)
        end
    end))
    -- The creation-time handlers are no-ops so a stale row index can
    -- never fire ReplyToRequest or CancelIncomingRide.
    rowHolder.accept = CreateButton(rowHolder, "Accept", 0, 0, 72, 16, function() end)
    rowHolder.accept:ClearAllPoints()
    rowHolder.accept:SetPoint("LEFT", rowHolder.label, "RIGHT", 12, 0)
    rowHolder.decline = CreateButton(rowHolder, "Decline", 0, 0, 84, 16, function() end)
    rowHolder.decline:ClearAllPoints()
    rowHolder.decline:SetPoint("LEFT", rowHolder.accept, "RIGHT", 8, 0)
    -- Cancel takes the Accept slot on accepted rows, anchored to the
    -- label like Accept, so pending and accepted rows share one
    -- button column instead of a second one. Complete chains 8px
    -- right of Cancel, in the Decline column accepted rows do not
    -- use, so the two accepted-row actions stay disjoint.
    rowHolder.cancel = CreateButton(rowHolder, "Cancel", 0, 0, 72, 16, function() end)
    rowHolder.cancel:ClearAllPoints()
    rowHolder.cancel:SetPoint("LEFT", rowHolder.label, "RIGHT", 12, 0)
    rowHolder.complete = CreateButton(rowHolder, "Complete", 0, 0, 72, 16, function() end)
    rowHolder.complete:ClearAllPoints()
    rowHolder.complete:SetPoint("LEFT", rowHolder.cancel, "RIGHT", 8, 0)
    -- Invite takes the column after Complete on Accepted rows whose
    -- invite failed, is deferred, or was skipped by the auto-invite
    -- setting; the rating stars chain off it on those rows. Hidden
    -- otherwise.
    rowHolder.invite = CreateButton(rowHolder, "Invite", 0, 0, 72, 16, function() end)
    rowHolder.invite:ClearAllPoints()
    rowHolder.invite:SetPoint("LEFT", rowHolder.complete, "RIGHT", 8, 0)
    -- Remove takes the star-pair column on Completed rows; the
    -- refresh re-anchors it past the star pair, and the rating
    -- stars chain off it so they stay rightmost.
    rowHolder.remove = CreateButton(rowHolder, "Remove", 0, 0, 72, 16, function() end)
    rowHolder.remove:ClearAllPoints()
    rowHolder.remove:SetPoint("LEFT", rowHolder.label, "RIGHT", 12, 0)
    -- The rating stars are the only rating control: five 12px
    -- buttons chained from the last action button per refresh,
    -- rightmost on Accepted and Completed rows. Hovering star N
    -- lights stars 1..N and leaving dims them all again; the art
    -- is a texture child because SetAtlas lives on textures, not
    -- on Buttons. The click script is set per refresh, since it
    -- needs the row's record.
    rowHolder.rateStars = {}
    local function PaintStars(hovered)
        for index, star in ipairs(rowHolder.rateStars) do
            WidgetsMod.SetStar(star.starTex, index <= hovered)
        end
    end
    for rating = 1, 5 do
        local star = CreateFrame("Button", nil, rowHolder)
        star:SetSize(12, 12)
        star:RegisterForClicks("LeftButtonUp")
        star:SetScript("OnClick", function() end)
        local starTex = star:CreateTexture(nil, "ARTWORK")
        starTex:SetSize(12, 12)
        starTex:SetPoint("TOPLEFT", star, "TOPLEFT")
        WidgetsMod.SetStar(starTex, false)
        star.starTex = starTex
        -- The tooltip pair goes on first, then the hover paint
        -- wraps it: SetControlTooltip assigns OnEnter/OnLeave
        -- outright, so setting the paint handlers before it would
        -- lose them.
        SetControlTooltip(star, "Rate this rider " .. rating .. "/5")
        local tooltipEnter, tooltipLeave = star:GetScript("OnEnter"), star:GetScript("OnLeave")
        star:SetScript("OnEnter", function(self, ...)
            tooltipEnter(self, ...)
            PaintStars(rating)
        end)
        star:SetScript("OnLeave", function(self, ...)
            tooltipLeave(self, ...)
            PaintStars(0)
        end)
        star:Hide()
        rowHolder.rateStars[rating] = star
    end
    return rowHolder
end

-- Decline opens a reason menu instead of declining outright: one
-- entry per code, following the guarded context-menu pattern in
-- Widgets. Without MenuUtil the button declines with the Other
-- default, so it never becomes a dead button.
local function OpenDeclineMenu(row, item)
    if type(MenuUtil) ~= "table" or type(MenuUtil.CreateContextMenu) ~= "function" then
        ServicesMod.ReplyToRequest(item, false)
        return
    end
    MenuUtil.CreateContextMenu(row.decline, function(_, rootDescription)
        for _, reason in ipairs(ConstantsMod.DeclineReasons) do
            rootDescription:CreateButton(reason.code, function()
                ServicesMod.ReplyToRequest(item, false, reason.code)
            end)
        end
    end)
end

function UI:RefreshOfferRidesRequests(ShowWhenFree)
    -- Requests section: the Accepted, Completed, and Pending headers
    -- carry the counts (the tab counter carries the total); rows keep
    -- the per-refresh wiring of the click handlers (no stale row index).
    -- Accepted lines come first, grouped by destination (one line per
    -- rider, so price and eats stay per rider), then Completed rides
    -- with an open rating opportunity, grouped the same way, then
    -- pending requests: an accepted cast must stay visible even when
    -- the pending pool fills. The band scrolls, so every line is
    -- reachable.
    local pending = ServicesMod.PendingIncoming()
    local pendingCount = #pending
    local entries = {}
    local function addGrouped(list, kind)
        local groups, groupOrder = {}, {}
        for _, request in ipairs(list) do
            local group = groups[request.portalCode]
            if not group then
                group = {}
                groups[request.portalCode] = group
                groupOrder[#groupOrder + 1] = request.portalCode
            end
            group[#group + 1] = request
        end
        for _, code in ipairs(groupOrder) do
            for _, request in ipairs(groups[code]) do
                entries[#entries + 1] = { kind = kind, request = request }
            end
        end
    end
    addGrouped(ServicesMod.ActiveIncoming(), "accepted")
    addGrouped(ServicesMod.CompletedIncoming(), "completed")
    for _, request in ipairs(pending) do
        entries[#entries + 1] = { kind = "pending", request = request }
    end
    -- One line shape for pending and accepted rides: rider, destination,
    -- portal price, each booked Muber Eats with its price, and the
    -- total. Accepted lines price from the acceptance snapshot (the
    -- amount whispered on accept); pending lines price from the
    -- request-time quote, and only records with neither fall back to
    -- the driver's current eats prices.
    local function RequestLineText(request, kind)
        local portal = ConstantsMod.PortalByCode[request.portalCode]
        local snapshotted = type(request.acceptedTotal) == "number"
        local function eatsPriceFor(kind)
            if snapshotted and type(request.acceptedEatsPrices) == "table" and
                type(request.acceptedEatsPrices[kind]) == "number" then
                return request.acceptedEatsPrices[kind]
            end
            -- A pending row prices from the request-time quote when one
            -- rides on the record; only records without a quote fall
            -- back to the driver's current eats prices.
            if type(request.quotedEatsPrices) == "table" and
                type(request.quotedEatsPrices[kind]) == "number" then
                return request.quotedEatsPrices[kind]
            end
            return ServicesMod.EatsPrice(kind)
        end
        -- A free portal price renders green FREE, not a golden 0g;
        -- a paid one keeps the shared gold.
        local priceText
        if UtilMod.MuberXEatsIsFree(request.price or 0) then
            priceText = ThemeMod.PositiveCode() .. "FREE|r"
        else
            priceText = UtilMod.FormatGoldText(request.price or 0)
        end
        -- A request that carried a Muber Eats flag names each eat
        -- with its price, so the driver knows what to bring and what
        -- it earns. A free eats price renders green FREE like the
        -- portal price.
        local function eatsText(kind, label)
            local price = eatsPriceFor(kind)
            if UtilMod.MuberXEatsIsFree(price) then
                return " + " .. label .. " " .. ThemeMod.PositiveCode() .. "FREE|r"
            end
            return " + " .. label .. " " .. UtilMod.FormatGoldText(tonumber(price))
        end
        local muberxXEatsNote = ""
        local total = snapshotted and request.acceptedTotal or (request.price or 0)
        if request.muberxXEats then
            if request.muberxXEats:find("F", 1, true) then
                muberxXEatsNote = muberxXEatsNote .. eatsText("food", "food")
                if not snapshotted then total = total + (tonumber(eatsPriceFor("food")) or 0) end
            end
            if request.muberxXEats:find("W", 1, true) then
                muberxXEatsNote = muberxXEatsNote .. eatsText("water", "water")
                if not snapshotted then total = total + (tonumber(eatsPriceFor("water")) or 0) end
            end
        end
        -- The total (portal plus requested eats) closes the row. A
        -- zero total renders green FREE like every other free price.
        local totalText
        if UtilMod.MuberXEatsIsFree(total) then
            totalText = "  Total: " .. ThemeMod.PositiveCode() .. "FREE|r"
        else
            totalText = "  Total: " .. UtilMod.FormatGoldText(total)
        end
        -- Paid/Unpaid on accepted rows only, from paidAt: a free
        -- total never sets paidAt, so marking it Unpaid would be
        -- wrong, and pending rows have nothing to pay yet.
        local paymentText = ""
        if (kind == "accepted" or kind == "completed") and total > 0 then
            paymentText = request.paidAt
                and "  " .. ThemeMod.PositiveCode() .. "Paid|r"
                or "  " .. ThemeMod.NegativeCode() .. "Unpaid|r"
        end
        -- The rider's rating lives in the star pair after the
        -- label, never in this text.
        -- Mage blue on the rider name, like every other
        -- list name.
        return ThemeMod.MageCode() .. UtilMod.ShortName(request.rider) .. "|r  to " ..
            (portal and portal.name or request.portalCode) .. "  " ..
            priceText .. muberxXEatsNote .. totalText .. paymentText
    end

    -- Section headers pool (three groups at most), like the Request a Ride
    -- tab's zone headers: a shipped collapsible list header consuming
    -- one row pitch above each non-empty group, so the accepted,
    -- completed, and pending blocks read as groups instead of one
    -- run distinguished only by button shape. Collapse state is
    -- runtime-only, keyed by group.
    self.requestsCollapsed = self.requestsCollapsed or {}
    local function sectionHeader(index)
        local header = self.requestSectionHeaders[index]
        if not header then
            header = WidgetsMod.CreateSectionHeader(self.requestScrollChild, PORTAL_LIST_WIDTH,
                function(h)
                    self.requestsCollapsed[h.groupKey] = h.collapsed
                    self:Refresh()
                end)
            self.requestSectionHeaders[index] = header
        end
        return header
    end
    local acceptedCount, completedCount = 0, 0
    for _, entry in ipairs(entries) do
        if entry.kind == "accepted" then acceptedCount = acceptedCount + 1
        elseif entry.kind == "completed" then completedCount = completedCount + 1 end
    end
    local headerLabels = { accepted = "Accepted (", completed = "Completed (", pending = "Pending (" }
    local headerCounts = { accepted = acceptedCount, completed = completedCount, pending = pendingCount }
    local rowIndex, yOffset, headerIndex, currentKind = 0, 0, 0, nil
    for _, entry in ipairs(entries) do
        if entry.kind ~= currentKind then
            currentKind = entry.kind
            headerIndex = headerIndex + 1
            local header = sectionHeader(headerIndex)
            header.groupKey = entry.kind
            header:ClearAllPoints()
            header:SetPoint("TOPLEFT", self.requestScrollChild, "TOPLEFT", 0, -yOffset)
            header:SetCollapsed(not not self.requestsCollapsed[entry.kind])
            header:SetSectionText(headerLabels[entry.kind] .. tostring(headerCounts[entry.kind]) .. ")")
            header:Show()
            yOffset = yOffset + REQUEST_ROW_PITCH
        end
        -- A collapsed group keeps its header but lays out no rows.
        if not self.requestsCollapsed[entry.kind] then
            rowIndex = rowIndex + 1
            local index = rowIndex
            local row = self.requestRows[index]
            if not row then
                row = CreateRequestRow(self.requestScrollChild, index)
                self.requestRows[index] = row
            end
            row:ClearAllPoints()
            row:SetPoint("TOPLEFT", self.requestScrollChild, "TOPLEFT", 0, -yOffset)
            yOffset = yOffset + REQUEST_ROW_PITCH
            local request, item = entry.request, entry.request
            row.label:SetText(RequestLineText(request, entry.kind))
            if type(row.label.GetStringWidth) == "function" then
                row.label:SetWidth(math.ceil(row.label:GetStringWidth()))
            end
            -- The name button hugs the name glyphs only, sized to the
            -- measured display name, so clicks on the destination, price
            -- or answer buttons never whisper. The rider is the packet
            -- sender, so it is the trusted whisper address.
            row.nameButton.whisperName = request.rider
            row.nameButton.inviteName = request.rider
            row.nameButton:ClearAllPoints()
            row.nameButton:SetPoint("LEFT", row.label, "LEFT", 0, 0)
            row.nameButton:SetSize(MeasureTextWidth(row.nameMeasure, UtilMod.ShortName(request.rider)), 22)
            -- The star pair after the label, on every kind: the
            -- request-time average (absence means unrated, never
            -- zero), blended with the rating just given once the
            -- driver rates the rider. The decimal form is always
            -- the average, the integer form always the rating given.
            local average = tonumber(request.rating)
            local validAverage = average and average > 0 and average <= 5
            local given = tonumber(request.givenRating)
            local validGiven = request.reviewed and given
                and given == math.floor(given) and given >= 1 and given <= 5
            local ratingTooltip
            if validGiven then
                WidgetsMod.SetStar(row.ratingIcon, true)
                local primary = ThemeMod.TextPrimary()
                row.ratingText:SetTextColor(primary[1], primary[2], primary[3])
                if validAverage then
                    row.ratingText:SetText(string.format("%.1f/5 - Rated %d/5", average, given))
                    ratingTooltip = string.format(
                        "You rated this rider %d/5. Their average rating from previous rides, as of this request, was %.1f/5.",
                        given, average)
                else
                    row.ratingText:SetText(string.format("Rated %d/5", given))
                    ratingTooltip = string.format("You rated this rider %d/5.", given)
                end
            elseif validAverage then
                WidgetsMod.SetStar(row.ratingIcon, true)
                local primary = ThemeMod.TextPrimary()
                row.ratingText:SetTextColor(primary[1], primary[2], primary[3])
                row.ratingText:SetText(string.format("%.1f/5", average))
                ratingTooltip = "This rider's average rating from previous rides, as of this request."
            else
                WidgetsMod.SetStar(row.ratingIcon, false)
                local dim = ThemeMod.DimRGB()
                row.ratingText:SetTextColor(dim[1], dim[2], dim[3])
                row.ratingText:SetText("No rating")
                ratingTooltip = "This rider has not been rated yet."
            end
            local ratingTextWidth = 40
            if type(row.ratingText.GetStringWidth) == "function" then
                ratingTextWidth = math.ceil(row.ratingText:GetStringWidth())
                row.ratingText:SetWidth(ratingTextWidth)
            end
            row.ratingIcon:Show()
            row.ratingText:Show()
            row.ratingHover:ClearAllPoints()
            row.ratingHover:SetPoint("LEFT", row.label, "RIGHT", 12, 0)
            row.ratingHover:SetSize(12 + 4 + ratingTextWidth, 22)
            SetControlTooltip(row.ratingHover, ratingTooltip)
            ShowWhenFree(row.ratingHover)
            -- Rating control: five inline stars chained from the
            -- last action button (Complete or Invite on Accepted
            -- rows, Remove on Completed rows), so they stay
            -- rightmost. A rated or skipped record hides them
            -- while the Accepted row stays actionable.
            local function showRatingControls(origin, gap)
                for _, star in ipairs(row.rateStars) do
                    star:Hide()
                    WidgetsMod.SetStar(star.starTex, false)
                end
                if entry.kind == "pending" or request.reviewed or request.reviewSkipped then return end
                local previous = origin
                for rating, star in ipairs(row.rateStars) do
                    star:ClearAllPoints()
                    star:SetPoint("LEFT", previous, "RIGHT", rating == 1 and gap or 4, 0)
                    star:SetScript("OnClick", SafeClick(function() ServicesMod.SendRiderReview(item, rating) end))
                    ShowWhenFree(star)
                    previous = star
                end
            end
            if entry.kind == "accepted" then
                row.accept:Hide()
                row.decline:Hide()
                row.remove:Hide()
                row.cancel:SetScript("OnClick", SafeClick(function() ServicesMod.CancelIncomingRide(item) end))
                SetControlTooltip(row.cancel, "Cancel this accepted ride")
                -- Cancel chains past the star pair, not the label.
                row.cancel:ClearAllPoints()
                row.cancel:SetPoint("LEFT", row.ratingText, "RIGHT", 12, 0)
                ShowWhenFree(row.cancel)
                row.complete:SetScript("OnClick", SafeClick(function() ServicesMod.CompleteIncomingRide(item) end))
                SetControlTooltip(row.complete, "Mark this accepted ride complete")
                ShowWhenFree(row.complete)
                -- Invite shows only when the auto-invite failed, is
                -- deferred, or was skipped by the setting; a sent
                -- invite (even a declined one, which the driver sees
                -- in chat) leaves no recovery state to act on.
                row.invite:SetScript("OnClick", SafeClick(function() ServicesMod.InviteRider(item) end))
                SetControlTooltip(row.invite, "Invite this rider to your party again")
                local inviteNeeded = request.inviteState == "failed" or request.inviteState == "deferred" or request.inviteState == "off"
                if inviteNeeded then
                    ShowWhenFree(row.invite)
                    showRatingControls(row.invite, 8)
                else
                    row.invite:Hide()
                    showRatingControls(row.complete, 8)
                end
            elseif entry.kind == "completed" then
                row.accept:Hide()
                row.decline:Hide()
                row.invite:Hide()
                row.cancel:Hide()
                row.complete:Hide()
                row.remove:SetScript("OnClick", SafeClick(function() ServicesMod.RemoveCompletedRide(item) end))
                SetControlTooltip(row.remove, "Remove this completed ride from your list")
                -- Remove chains past the star pair; the stars chain
                -- off it and stay rightmost.
                row.remove:ClearAllPoints()
                row.remove:SetPoint("LEFT", row.ratingText, "RIGHT", 12, 0)
                ShowWhenFree(row.remove)
                showRatingControls(row.remove, 8)
            else
                row.cancel:Hide()
                row.complete:Hide()
                row.invite:Hide()
                row.remove:Hide()
                for _, star in ipairs(row.rateStars) do star:Hide() end
                row.accept:SetScript("OnClick", SafeClick(function() ServicesMod.ReplyToRequest(item, true) end))
                row.decline:SetScript("OnClick", SafeClick(function() OpenDeclineMenu(row, item) end))
                SetControlTooltip(row.accept, "Accept this portal request and invite the requester to your party. Casting remains manual.")
                SetControlTooltip(row.decline, "Decline this portal request")
                -- Accept chains past the star pair, not the label.
                row.accept:ClearAllPoints()
                row.accept:SetPoint("LEFT", row.ratingText, "RIGHT", 12, 0)
                ShowWhenFree(row.accept)
                ShowWhenFree(row.decline)
            end
            ShowWhenFree(row)
        end
    end
    for index = rowIndex + 1, #self.requestRows do
        self.requestRows[index].nameButton.whisperName = nil
        self.requestRows[index].nameButton.inviteName = nil
        self.requestRows[index]:Hide()
    end
    for index = headerIndex + 1, #self.requestSectionHeaders do
        self.requestSectionHeaders[index]:Hide()
    end
    -- With no accepted, completed or pending requests the band would
    -- be blank: say so, like the Request a Ride and Favorites empty
    -- states. The label sits in the scroll child at the first row's
    -- spot, so it scrolls away as soon as a request arrives.
    if #entries == 0 then
        if not self.requestsEmpty then
            self.requestsEmpty = CreateLabel(self.requestScrollChild,
                "No requests yet. Riders will appear here when they ask for a portal.",
                0, 0, PORTAL_LIST_WIDTH, "GameFontHighlight")
            self.requestsEmpty:SetJustifyH("CENTER")
        end
        -- Show is lockdown-sensitive like the rows' ShowWhenFree;
        -- Hide is not, so the else branch stays direct.
        ShowWhenFree(self.requestsEmpty)
    elseif self.requestsEmpty then
        self.requestsEmpty:Hide()
    end
    -- Size the scroll child to the used extent (headers plus rows)
    -- and re-layout the scroll box, clamping the scroll position so
    -- a shrunken list cannot leave the view past the last row.
    self.requestScrollChild:SetSize(PORTAL_LIST_WIDTH, math.max(yOffset, REQUEST_ROW_PITCH))
    WidgetsMod.RefreshScrollBox(self.requestScroll)
end
