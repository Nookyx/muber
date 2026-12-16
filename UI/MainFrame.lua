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

local function CreateLabel(parent, text, x, y, width, fontObject)
    local label = parent:CreateFontString(nil, "OVERLAY", fontObject or "GameFontHighlight")
    label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    if width then label:SetWidth(width) end
    label:SetJustifyH("LEFT")
    label:SetText(text or "")
    return label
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

function UI:Refresh()
    if not self.frame or not self.frame:IsShown() then return end

    local learned = #ServicesMod.EnabledPortals()
    if MuberDB.online then
        self.status:SetText("Portal service: |cff00ff00OFFERING|r")
    elseif UtilMod.IsMage() and learned == 0 then
        self.status:SetText("Portal service: |cffffcc66NOT OFFERING|r (no learned portals yet)")
    else
        self.status:SetText("Portal service: |cffff5555NOT OFFERING|r")
    end
    self.network:SetText("Network: " .. PresenceMod.StatusText() .. "    |    " .. TransportMod.StatusText() .. "    |    Peers: " .. DiscoveryMod.StatusText())
    self.location:SetText("Location: " .. UtilMod.ZoneName() .. "    Default price: " ..
        (MuberDB.free and "FREE" or (MuberDB.defaultPrice .. "g")))

    local mages = ServicesMod.ListingsSorted()
    for index, row in ipairs(self.mageRows) do
        local listing = mages[index]
        if listing then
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
                UtilMod.ShortName(listing.name) .. " — " .. (listing.zone or "Unknown") ..
                " — " .. table.concat(portalBits, ", "))
            if self.selectedMage == listing.name and
                (not self.selectedPortal or listing.prices[self.selectedPortal] == nil) then
                local choices = DestinationsForListing(listing)
                self.selectedPortal = choices[1] and choices[1].code or nil
            end
        else
            row.mageName = nil
            row:Hide()
        end
    end

    local selectedKey = self.selectedMage and UtilMod.NameKey(self.selectedMage)
    local selected = selectedKey and NS.State.listings[selectedKey]
    if selected and UtilMod.Now() - selected.seen <= ConstantsMod.ListingTTL then
        self.selectedInfo:SetText("Selected: " .. UtilMod.ShortName(self.selectedMage) .. " (" .. (selected.zone or "Unknown") .. ")")
        local portal = ConstantsMod.PortalByCode[self.selectedPortal]
        if portal and selected.prices[portal.code] ~= nil then
            local price = selected.prices[portal.code]
            self.destinationButton:SetText("Destination: " .. portal.name .. " — " .. (price == 0 and "FREE" or (price .. "g")) .. "  ▾")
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
        self.destinationButton:SetText("Destination: —")
        self.destinationButton:Disable()
        self.requestButton:Disable()
    end

    for index, portal in ipairs(ConstantsMod.Portals) do
        local button = self.portalButtons[index]
        if portal.faction == UtilMod.Faction() then
            local learned = ServicesMod.IsPortalLearned(portal)
            local enabled = MuberDB.destinations[portal.code]
            local label
            if learned == false then
                label = "|cff888888[NOT LEARNED]|r " .. portal.name
            else
                label = (enabled and "|cff00ff00[ON]|r " or "|cffff6666[OFF]|r ") .. portal.name
                if learned == true then
                    local price = ServicesMod.PortalPrice(portal.code)
                    label = label .. "  " .. (price == 0 and "FREE" or (price .. "g"))
                end
            end
            button:SetText(label)
            button:Show()
            if learned == false then button:Disable() else button:Enable() end
        else
            button:Hide()
        end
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
        self.outgoingInfo:SetText("Latest request: " .. UtilMod.ShortName(latest.mage) .. " — " ..
            (portal and portal.name or latest.portalCode) .. " — " .. latest.status)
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
        frame:SetSize(735, 610)
        frame:SetPoint("CENTER")
        frame:SetMovable(true)
        frame:EnableMouse(true)
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", SafeClick(function(self) self:StartMoving() end))
        frame:SetScript("OnDragStop", SafeClick(function(self) self:StopMovingOrSizing() end))

        local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        title:SetPoint("TOP", frame, "TOP", 0, -5)
        title:SetText("Muber — Mage Uber")

        self.status = CreateLabel(frame, "Portal service: NOT OFFERING", 18, -38, 360, "GameFontNormalLarge")
        self.network = CreateLabel(frame, "Network: connecting to MuberNet automatically...", 18, -64, 695, "GameFontHighlightSmall")
        self.location = CreateLabel(frame, "Location: Unknown", 18, -86, 695, "GameFontHighlight")

        CreateButton(frame, "Go Online / Connect", 18, -111, 125, 26, function() ServicesMod.SetOnline(true) end)
        CreateButton(frame, "Stop Offering", 149, -111, 105, 26, function() ServicesMod.SetOnline(false) end)
        CreateButton(frame, "Scan for Mages", 260, -111, 120, 26, function() ServicesMod.ScanForMages(true) end)
        CreateButton(frame, "Network Test", 386, -111, 105, 26, function() DiagnosticsMod.Run() end)
        CreateButton(frame, "Help", 622, -111, 90, 26, function() NS.Mod("Core.Commands").Help() end)

        CreateLabel(frame, "Available Mages", 18, -151, 320, "GameFontNormal")
        CreateLabel(frame, "Your Portal Services", 385, -151, 300, "GameFontNormal")

        self.mageRows = {}
        for index = 1, ConstantsMod.MaxVisibleMages do
            local row = CreateButton(frame, "", 18, -173 - ((index - 1) * 31), 345, 27, function(button)
                if not button.mageName then return end
                UI.selectedMage = button.mageName
                local choices = DestinationsForListing(NS.State.listings[UtilMod.NameKey(button.mageName)])
                UI.selectedPortal = choices[1] and choices[1].code or nil
                UI:Refresh()
            end)
            row:SetNormalFontObject("GameFontHighlightSmall")
            row:SetHighlightFontObject("GameFontHighlightSmall")
            self.mageRows[index] = row
        end

        self.selectedInfo = CreateLabel(frame, "Select a Mage above to request a portal.", 18, -407, 345, "GameFontHighlight")
        self.destinationButton = CreateButton(frame, "Destination: —", 18, -431, 230, 26, function() UI:CycleDestination() end)
        CreateLabel(frame, "Offer (gold)", 258, -427, 85, "GameFontNormalSmall")
        self.tipEdit = CreateNumericEditBox(frame, 65, 0, "Enter the optional amount of gold the customer offers.")
        self.tipEdit:SetPoint("TOPLEFT", frame, "TOPLEFT", 258, -450)
        self.requestButton = CreateButton(frame, "Request Portal", 18, -469, 135, 27, function()
            local tip = tonumber(UI.tipEdit:GetText()) or 0
            if UI.selectedMage and UI.selectedPortal then
                ServicesMod.RequestPortal(UI.selectedMage, UI.selectedPortal, tip)
            end
        end)
        self.outgoingInfo = CreateLabel(frame, "No portal requests sent.", 18, -507, 345, "GameFontHighlightSmall")

        self.portalButtons = {}
        local portalPositions = {
            { 385, -174 }, { 545, -174 },
            { 385, -205 }, { 545, -205 },
            { 385, -236 }, { 545, -236 },
        }
        for index, portal in ipairs(ConstantsMod.Portals) do
            local position = portalPositions[index]
            local button = CreateButton(frame, portal.name, position[1], position[2], 155, 27, function()
                ServicesMod.SetDestination(portal.code, not MuberDB.destinations[portal.code])
            end, "Toggle whether " .. portal.name .. " is included in your portal advert. You must know the Portal spell.")
            button:SetNormalFontObject("GameFontHighlightSmall")
            self.portalButtons[index] = button
        end

        CreateLabel(frame, "Default price (gold)", 385, -278, 120, "GameFontNormalSmall")
        self.defaultPriceEdit = CreateNumericEditBox(frame, 65, MuberDB.defaultPrice, "Enter the default advertised price in whole gold.")
        self.defaultPriceEdit:SetPoint("TOPLEFT", frame, "TOPLEFT", 510, -291)
        CreateButton(frame, "Set default", 580, -288, 105, 26, function()
            ServicesMod.SetPrice(nil, UI.defaultPriceEdit:GetText())
        end)
        CreateButton(frame, "Free portals", 385, -320, 105, 26, function() ServicesMod.SetFree(true) end)
        CreateButton(frame, "Paid portals", 496, -320, 105, 26, function() ServicesMod.SetFree(false) end)

        CreateLabel(frame, "Incoming Requests", 385, -359, 300, "GameFontNormal")
        self.requestRows = {}
        for index = 1, ConstantsMod.MaxVisibleRequests do
            local y = -382 - ((index - 1) * 33)
            local holder = CreateFrame("Frame", nil, frame)
            holder:SetSize(325, 29)
            holder:SetPoint("TOPLEFT", frame, "TOPLEFT", 385, y)
            holder.label = CreateLabel(holder, "", 0, 0, 172, "GameFontHighlightSmall")
            holder.accept = CreateButton(holder, "Accept", 175, 1, 68, 23, function() ServicesMod.ReplyToRequest(index, true) end)
            holder.decline = CreateButton(holder, "Decline", 247, 1, 72, 23, function() ServicesMod.ReplyToRequest(index, false) end)
            self.requestRows[index] = holder
        end

        local footer = CreateLabel(frame,
            "Muber network presence is separate from portal advertising: you can connect and help peer discovery without knowing any Portal spells. Scan for Mages also runs a Blizzard WHO search. A Network Test checks local protocol handling and outgoing API acceptance; a second Muber client is required to confirm remote delivery. Portal casting, grouping, and payment remain manual.",
            18, -565, 695, "GameFontDisableSmall")
        footer:SetWordWrap(true)
        self.frame = frame
    end

    self.frame:Show()
    self:Refresh()
end
