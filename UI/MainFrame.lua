-- Main Muber window. UI callbacks delegate to Services/Transport; no business
-- logic should be embedded here.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local UI = NS.Module("UI.MainFrame", { "Core.Constants", "Core.Util", "Services.PortalServices", "Core.Net.Diagnostics", "Core.Net.Transport", "Core.Net.Presence", "Core.Net.Discovery" }, { "Core.Commands" })
NS.UI = UI
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local ServicesMod = NS.Mod("Services.PortalServices")
local DiagnosticsMod = NS.Mod("Core.Net.Diagnostics")
local TransportMod = NS.Mod("Core.Net.Transport")
local PresenceMod = NS.Mod("Core.Net.Presence")
local DiscoveryMod = NS.Mod("Core.Net.Discovery")

local function SafeClick(callback)
    return function(self, ...)
        local ok, err = pcall(callback, self, ...)
        if not ok then UtilMod.Print("That action failed: " .. tostring(err)) end
    end
end

local function SetControlTooltip(control, text)
    control:SetScript("OnEnter", SafeClick(function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(text, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end))
    control:SetScript("OnLeave", SafeClick(function()
        if GameTooltip then GameTooltip:Hide() end
    end))
end

local function CreateButton(parent, text, x, y, width, height, callback, tooltip)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, height)
    button:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    button:SetText(text)
    button:SetScript("OnClick", SafeClick(callback))
    SetControlTooltip(button, tooltip or ("Click to " .. tostring(text) .. "."))
    return button
end

-- Item 19: portal-button tooltip that matches the current learned state.
-- SetMotionScriptsWhileAllowed does not exist on Forever, so a disabled
-- button can never fire OnEnter/OnLeave; unlearned portals stay enabled and
-- explain themselves here (clicking is refused by Services.SetDestination,
-- which prints the guidance).
local function PortalTooltip(portal, learned)
    if learned == false then
        return "You haven't learned Portal: " .. portal.name .. " yet, so it cannot be offered."
    end
    return "Toggle whether " .. portal.name .. " is included in your portal advert."
end

-- Right-aligned counterpart of CreateButton: anchors to the parent's right
-- edge so a row of buttons stays tidy regardless of their widths.
local function CreateRightButton(parent, text, rightInset, y, width, height, callback, tooltip)
    local button = CreateButton(parent, text, 0, y, width, height, callback, tooltip)
    button:ClearAllPoints()
    button:SetPoint("TOPRIGHT", parent, "TOPRIGHT", rightInset, y)
    return button
end

local function CreateLabel(parent, text, x, y, width, fontObject)
    local label = parent:CreateFontString(nil, "OVERLAY", fontObject or "GameFontHighlight")
    label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    if width then label:SetWidth(width) end
    label:SetJustifyH("LEFT")
    label:SetText(text or "")
    return label
end

-- Adds a small icon inside a panel button and left-aligns the button text so
-- it clears the icon. The Text child comes from UIPanelButtonTemplate; guard
-- it because not every client/button exposes it.
local function AddButtonIcon(button, iconPath)
    if not iconPath or iconPath == "" then return nil end
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(16, 16)
    icon:SetPoint("LEFT", button, "LEFT", 7, 0)
    icon:SetTexture(iconPath)
    button.icon = icon
    if button.Text then
        button.Text:ClearAllPoints()
        button.Text:SetPoint("LEFT", button, "LEFT", 28, 0)
        button.Text:SetJustifyH("LEFT")
    end
    return icon
end

local function CreateNumericEditBox(parent, width, initialValue, tooltip)
    local edit = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    edit:SetSize(width, 24)
    edit:SetAutoFocus(false)
    edit:SetNumeric(true)
    edit:SetMaxLetters(7)
    edit:SetText(tostring(initialValue or 0))
    edit:SetScript("OnEscapePressed", SafeClick(function(self) self:ClearFocus() end))
    edit:SetScript("OnEnterPressed", SafeClick(function(self) self:ClearFocus() end))
    SetControlTooltip(edit, tooltip or "Enter a whole-gold amount.")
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

-- Mage rows are children of the mage-list scroll child and are created on
-- demand by Refresh() (spec 04), so the pool always covers the full listing
-- count. Rows keep the old 30px pitch and 26px height inside the 396px-wide
-- scroll area.
local function CreateMageRow(scrollChild, index)
    local row = CreateButton(scrollChild, "", 0, -((index - 1) * 30), 396, 26, function(button)
        if not button.mageName then return end
        UI.selectedMage = button.mageName
        local choices = DestinationsForListing(NS.State.listings[UtilMod.NameKey(button.mageName)])
        UI.selectedPortal = choices[1] and choices[1].code or nil
        UI:Refresh()
    end)
    row:SetNormalFontObject("GameFontHighlightSmall")
    row:SetHighlightFontObject("GameFontHighlightSmall")
    return row
end

-- The minimap button mirrors the same online state as this frame. It is
-- registered by UI/MinimapButton.lua and refreshed from Refresh() below.
function UI:SetMinimapButton(button)
    self.minimapButton = button
    if button and type(button.Refresh) == "function" then button:Refresh() end
end

function UI:Refresh()
    -- Refresh the minimap button before the frame-shown early return: every
    -- Services mutator calls Refresh() directly, so this is the single update
    -- chokepoint, and the icon must stay accurate while the frame is hidden.
    -- pcall so one widget's failure can never abort the whole panel again: the
    -- beta.4 SetVertexColor error took the location label down with it.
    if self.minimapButton and type(self.minimapButton.Refresh) == "function" then
        pcall(self.minimapButton.Refresh, self.minimapButton)
    end
    if not self.frame or not self.frame:IsShown() then return end

    local learned = #ServicesMod.EnabledPortals()
    if MuberDB.online then
        self.status:SetText("Portal service: |cff00ff00OFFERING|r")
    elseif UtilMod.IsMage() and learned == 0 then
        self.status:SetText("Portal service: |cffffcc66NOT OFFERING|r (no learned portals yet)")
    else
        self.status:SetText("Portal service: |cffff5555NOT OFFERING|r")
    end
    if self.onlineButton then
        self.onlineButton:SetText(MuberDB.online and "Go Offline" or "Go Online")
    end
    self.network:SetText("Network: " .. PresenceMod.StatusText() .. "    |    " .. TransportMod.StatusText() .. "    |    Peers: " .. DiscoveryMod.StatusText())
    self.location:SetText("Location: " .. UtilMod.ZoneName() .. "    Default price: " ..
        (MuberDB.free and "FREE" or (MuberDB.defaultPrice .. "g")))

    local mages = ServicesMod.ListingsSorted()
    local rows = self.mageRows
    for index, listing in ipairs(mages) do
        local row = rows[index]
        if not row then
            -- Rows are created on demand so any listing count is reachable
            -- (spec 04). This follows the panel's existing pattern: the whole
            -- window is built and mutated outside combat gating; the only
            -- lockdown deferrals in the codebase live in Core/Net/Transport.
            row = CreateMageRow(self.mageScrollChild, index)
            rows[index] = row
        end
        local portalBits = {}
        for _, portal in ipairs(ConstantsMod.Portals) do
            local price = listing.prices[portal.code]
            if price ~= nil then
                portalBits[#portalBits + 1] = portal.name .. " " .. (price == 0 and "FREE" or (price .. "g"))
            end
        end
        row.mageName = listing.name
        row:Show()
        row:SetText((self.selectedMage == listing.name and "|cffffff00» |r" or "") ..
            UtilMod.ShortName(listing.name) .. " - " .. (listing.zone or "Unknown") ..
            " - " .. table.concat(portalBits, ", "))
        if self.selectedMage == listing.name and
            (not self.selectedPortal or listing.prices[self.selectedPortal] == nil) then
            local choices = DestinationsForListing(listing)
            self.selectedPortal = choices[1] and choices[1].code or nil
        end
    end
    for index = #mages + 1, #rows do
        rows[index].mageName = nil
        rows[index]:Hide()
    end

    -- Size the scroll child to the used extent and clamp the offset so a
    -- shrunken list cannot leave the view scrolled past the last row.
    self.mageScrollChild:SetSize(396, #mages * 30)
    local scrollRange = self.mageScroll:GetVerticalScrollRange()
    if self.mageScroll:GetVerticalScroll() > scrollRange then
        self.mageScroll:SetVerticalScroll(scrollRange)
    end

    local selectedKey = self.selectedMage and UtilMod.NameKey(self.selectedMage)
    local selected = selectedKey and NS.State.listings[selectedKey]
    if selected and UtilMod.Now() - selected.seen <= ConstantsMod.ListingTTL then
        self.selectedInfo:SetText("Selected: " .. UtilMod.ShortName(self.selectedMage) .. " (" .. (selected.zone or "Unknown") .. ")")
        local portal = ConstantsMod.PortalByCode[self.selectedPortal]
        if portal and selected.prices[portal.code] ~= nil then
            local price = selected.prices[portal.code]
            self.destinationButton:SetText("Destination: " .. portal.name .. " - " .. (price == 0 and "FREE" or (price .. "g")) .. "  ▾")
            self.destinationButton:Enable()
            self.requestButton:Enable()
        else
            self.destinationButton:SetText("Destination: choose a Mage destination")
            self.destinationButton:Disable()
            self.requestButton:Disable()
        end
    else
        self.selectedMage = nil
        self.selectedPortal = nil
        self.selectedInfo:SetText("Select a Mage above to request a portal.")
        self.destinationButton:SetText("Destination: -")
        self.destinationButton:Disable()
        self.requestButton:Disable()
    end

    -- Item 18: the grid only contains own-faction portals (compacted at frame
    -- build), so every button is refreshed directly; there is no other-faction
    -- Hide() branch anymore. Show() stays because the harness (and a frame
    -- shown during lockdown) can present a button as hidden.
    for _, button in ipairs(self.portalButtons) do
        local portal = button.portal
        local learned = ServicesMod.IsPortalLearned(portal)
        local enabled = MuberDB.destinations[portal.code]
        local label
        if learned == false then
            -- Item 19: compact grey label; the old "[NOT LEARNED] Name"
            -- prefix overflowed the 192px button.
            label = "|cff888888" .. portal.name .. " (unlearned)|r"
        else
            label = (enabled and "|cff00ff00[ON]|r " or "|cffff6666[OFF]|r ") .. portal.name
            if learned == true then
                local price = ServicesMod.PortalPrice(portal.code)
                label = label .. "  " .. (price == 0 and "FREE" or (price .. "g"))
            end
        end
        button:SetText(label)
        button:Show()
        -- Item 19: never Disable() here - a disabled button cannot show a
        -- tooltip on Forever. The tooltip tracks the learned state; clicking
        -- an unlearned portal is refused by Services.SetDestination with a
        -- printed explanation.
        button:Enable()
        SetControlTooltip(button, PortalTooltip(portal, learned))
    end

    local pending = ServicesMod.PendingIncoming()
    for index, row in ipairs(self.requestRows) do
        local request = pending[index]
        if request then
            local item = request
            local portal = ConstantsMod.PortalByCode[request.portalCode]
            row.label:SetText(UtilMod.ShortName(request.customer) .. " → " ..
                (portal and portal.name or request.portalCode) .. " (" .. (request.tip or 0) .. "g)")
            row.accept:SetScript("OnClick", SafeClick(function() ServicesMod.ReplyToRequest(item, true) end))
            row.decline:SetScript("OnClick", SafeClick(function() ServicesMod.ReplyToRequest(item, false) end))
            SetControlTooltip(row.accept, "Accept this portal request. Inviting and casting remain manual.")
            SetControlTooltip(row.decline, "Decline this portal request.")
            row:Show()
        else
            row:Hide()
        end
    end

    local latest = MuberDB.outgoing[1]
    if latest then
        local portal = ConstantsMod.PortalByCode[latest.portalCode]
        self.outgoingInfo:SetText("Latest request: " .. UtilMod.ShortName(latest.mage) .. " - " ..
            (portal and portal.name or latest.portalCode) .. " - " .. latest.status)
    else
        self.outgoingInfo:SetText("No portal requests sent.")
    end
end

function UI:CycleDestination()
    local selectedKey = self.selectedMage and UtilMod.NameKey(self.selectedMage)
    local listing = selectedKey and NS.State.listings[selectedKey]
    if not listing then return end
    local choices = DestinationsForListing(listing)
    if #choices == 0 then return end

    local current = 0
    for index, portal in ipairs(choices) do
        if portal.code == self.selectedPortal then current = index break end
    end
    current = (current % #choices) + 1
    self.selectedPortal = choices[current].code
    self:Refresh()
end

function UI:Show()
    if not self.frame then
        local frame = CreateFrame("Frame", "MuberMainFrame", UIParent, "BasicFrameTemplateWithInset")
        -- Item 14 (beta.5 playtest): the template inherits the default MEDIUM
        -- strata, so other addons' frames covered the panel. HIGH sits above
        -- most addon frames and below Blizzard's DIALOG popups.
        frame:SetFrameStrata("HIGH")
        frame:SetSize(860, 600)
        frame:SetPoint("CENTER")
        frame:SetMovable(true)
        frame:EnableMouse(true)
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", SafeClick(function(self) self:StartMoving() end))
        frame:SetScript("OnDragStop", SafeClick(function(self) self:StopMovingOrSizing() end))

        local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        title:SetPoint("TOP", frame, "TOP", 0, -5)
        title:SetText("Muber - Mage Uber")

        -- UIPanelCloseButtonNoScripts is pure art with no scripts of its own;
        -- hiding frames is blocked during combat lockdown, so skip silently.
        local closeButton = CreateFrame("Button", nil, frame, "UIPanelCloseButtonNoScripts")
        closeButton:SetPoint("TOPRIGHT", frame, "TOPRIGHT", -5, -5)
        closeButton:SetScript("OnClick", function()
            if not UtilMod.CanMutateUI() then return end
            frame:Hide()
        end)
        SetControlTooltip(closeButton, "Close the Muber window.")
        self.closeButton = closeButton

        self.status = CreateLabel(frame, "Portal service: NOT OFFERING", 18, -36, 520, "GameFontNormalLarge")
        self.network = CreateLabel(frame, "Network: connecting to MuberNet automatically...", 18, -62, 824, "GameFontHighlightSmall")
        self.location = CreateLabel(frame, "Location: Unknown", 18, -82, 824, "GameFontHighlight")

        -- Item 21 (beta.7 playtest): the Go Online tooltip is class-aware.
        -- A non-mage can never turn advertising on (Services.SetOnline
        -- forces MuberDB.online false), so the generic "Offer or stop
        -- offering" text would mislead.
        local onlineTooltip
        if UtilMod.IsMage() then
            onlineTooltip = "Offer or stop offering portal services. Network presence is unaffected."
        else
            onlineTooltip = "Connect to the Muber network to find Mages and request portals. Portal advertising is Mage-only."
        end
        self.onlineButton = CreateButton(frame, "Go Online", 18, -106, 120, 26, function()
            ServicesMod.SetOnline(not MuberDB.online)
        end, onlineTooltip)
        CreateRightButton(frame, "Help", -18, -106, 80, 26, function() NS.Mod("Core.Commands").Help() end)
        CreateRightButton(frame, "Network Test", -104, -106, 105, 26, function() DiagnosticsMod.Run() end)
        CreateRightButton(frame, "Scan for Mages", -215, -106, 120, 26, function() ServicesMod.ScanForMages(true) end)

        CreateLabel(frame, "Available Mages", 18, -148, 400, "GameFontNormal")

        -- Spec 04: the mage list lives in a scroll frame so any listing count
        -- is reachable. 210px shows seven 30px rows; the template's scrollbar
        -- lands at x 420..436, clear of the right column at 445. The template
        -- ships wheel handlers but the client only dispatches wheel events to
        -- frames that opt in, so enable it once here, at creation time.
        local mageScroll = CreateFrame("ScrollFrame", nil, frame, "UIPanelScrollFrameTemplate")
        mageScroll:SetSize(396, 210)
        mageScroll:SetPoint("TOPLEFT", frame, "TOPLEFT", 18, -170)
        mageScroll:EnableMouseWheel(true)
        local mageScrollChild = CreateFrame("Frame", nil, mageScroll)
        mageScroll:SetScrollChild(mageScrollChild)
        mageScrollChild:SetSize(396, 30)
        self.mageScroll = mageScroll
        self.mageScrollChild = mageScrollChild

        -- Rows are children of the scroll child and are created on demand by
        -- Refresh() (CreateMageRow above), so the pool covers any count.
        self.mageRows = {}

        self.selectedInfo = CreateLabel(frame, "Select a Mage above to request a portal.", 18, -386, 405, "GameFontHighlight")
        self.destinationButton = CreateButton(frame, "Destination: -", 18, -408, 245, 26, function() UI:CycleDestination() end)
        CreateLabel(frame, "Offer (gold)", 275, -404, 90, "GameFontNormalSmall")
        self.tipEdit = CreateNumericEditBox(frame, 60, 0, "Enter the optional amount of gold the customer offers.")
        self.tipEdit:SetPoint("TOPLEFT", frame, "TOPLEFT", 275, -422)
        self.requestButton = CreateButton(frame, "Request Portal", 18, -442, 140, 26, function()
            local tip = tonumber(UI.tipEdit:GetText()) or 0
            if UI.selectedMage and UI.selectedPortal then
                ServicesMod.RequestPortal(UI.selectedMage, UI.selectedPortal, tip)
            end
        end)
        self.outgoingInfo = CreateLabel(frame, "No portal requests sent.", 18, -478, 405, "GameFontHighlightSmall")

        -- Item 21 (beta.7 playtest): offering portal services and answering
        -- requests is Mage-only. Non-mages keep the request side above and
        -- the footer below, and get a note in place of the offering column.
        -- Class cannot change during a session, so this is a build-time
        -- branch; Refresh's loops over portalButtons and requestRows stay
        -- valid no-ops on empty tables.
        self.portalButtons = {}
        self.requestRows = {}
        if UtilMod.IsMage() then
            CreateLabel(frame, "Your Portal Services", 445, -148, 380, "GameFontNormal")

            -- Item 18 (beta.5 playtest): every faction has exactly three
            -- portals, so only the player's own-faction portals get buttons,
            -- compacted into the slots - no holes for the other faction.
            -- Each button carries its portal reference; UI:Refresh iterates
            -- this compact list.
            local slot = 0
            for _, portal in ipairs(ConstantsMod.Portals) do
                if portal.faction == UtilMod.Faction() then
                    local col = slot % 2
                    local row = (slot - col) / 2
                    local button = CreateButton(frame, portal.name, 445 + col * 202, -170 - row * 32, 192, 28, function()
                        ServicesMod.SetDestination(portal.code, not MuberDB.destinations[portal.code])
                    end, PortalTooltip(portal, ServicesMod.IsPortalLearned(portal)))
                    button:SetNormalFontObject("GameFontHighlightSmall")
                    -- Without the highlight font the button falls back to the
                    -- default (larger) highlight font on hover and the label
                    -- visibly grows.
                    button:SetHighlightFontObject("GameFontHighlightSmall")
                    AddButtonIcon(button, portal.icon)
                    button.portal = portal
                    self.portalButtons[#self.portalButtons + 1] = button
                    slot = slot + 1
                end
            end

            -- The price section and everything below it sit 32px higher than
            -- the six-slot layout did (item 18), so the right column stays
            -- contiguous.
            CreateLabel(frame, "Default price (gold)", 445, -240, 130, "GameFontNormalSmall")
            self.defaultPriceEdit = CreateNumericEditBox(frame, 60, MuberDB.defaultPrice, "Enter the default advertised price in whole gold.")
            self.defaultPriceEdit:SetPoint("TOPLEFT", frame, "TOPLEFT", 445, -256)
            CreateButton(frame, "Set default", 515, -258, 105, 26, function()
                ServicesMod.SetPrice(nil, UI.defaultPriceEdit:GetText())
            end)
            CreateButton(frame, "Free portals", 445, -290, 105, 26, function() ServicesMod.SetFree(true) end)
            CreateButton(frame, "Paid portals", 560, -290, 105, 26, function() ServicesMod.SetFree(false) end)

            -- Spec 05: inbound requests get their own titled section,
            -- visually separated from the outbound services column above it.
            local separator = frame:CreateTexture(nil, "ARTWORK")
            separator:SetSize(397, 1)
            separator:SetPoint("TOPLEFT", frame, "TOPLEFT", 445, -319)
            separator:SetColorTexture(1, 1, 1, 0.25)
            self.requestSeparator = separator
            self.requestsTitle = CreateLabel(frame, "Requests", 445, -326, 380, "GameFontNormal")
            for index = 1, ConstantsMod.MaxVisibleRequests do
                local y = -348 - ((index - 1) * 31)
                local holder = CreateFrame("Frame", nil, frame)
                holder:SetSize(397, 28)
                holder:SetPoint("TOPLEFT", frame, "TOPLEFT", 445, y)
                holder.label = CreateLabel(holder, "", 0, 0, 225, "GameFontHighlightSmall")
                -- Refresh() wires per-item Accept/Decline handlers before
                -- showing a row; the creation-time handlers are no-ops so a
                -- stale row index can never fire ReplyToRequest.
                holder.accept = CreateButton(holder, "Accept", 232, 2, 72, 24, function() end)
                holder.decline = CreateButton(holder, "Decline", 309, 2, 84, 24, function() end)
                self.requestRows[index] = holder
            end
        else
            -- Item 21: the offering column is replaced by a note for
            -- non-mages. The request side above and below stays untouched.
            self.serviceNote = CreateLabel(frame,
                "Portal services are Mage-only. You can still join the Muber network, browse the Available Mages list, and request portals from a Mage.",
                445, -170, 380, "GameFontHighlight")
            self.serviceNote:SetWordWrap(true)
        end

        local footer = CreateLabel(frame,
            "Muber network presence is separate from portal advertising: you can connect and help peer discovery without knowing any Portal spells. Scan for Mages also runs a Blizzard WHO search. A Network Test checks local protocol handling and outgoing API acceptance; a second Muber client is required to confirm remote delivery. Portal casting, grouping, and payment remain manual.",
            18, -548, 824, "GameFontDisableSmall")
        footer:SetWordWrap(true)
        self.frame = frame
    end

    self.frame:Show()
    self:Refresh()
end