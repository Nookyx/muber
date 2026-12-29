-- Offline harness part: SearchBoxTemplate emulation. The template
-- ships the placeholder Instructions, a magnifier icon and a clear
-- button whose visibility follows focus and text. Model the children
-- and the template handlers so tests can drive them like the client:
-- the factory captures the handlers installed here and chains its own
-- filter refresh after them.

local H = ...

local function InstallSearchBox(frame)
    local client = frame.client
    local function child(kind)
        local made = H.NewControl(client, kind)
        made.parent = frame
        return made
    end

    local instructions = child("FontString")
    instructions:SetText(frame.instructionText or "SEARCH")
    instructions:Show()
    frame.Instructions = instructions

    local icon = child("Texture")
    icon:SetSize(10, 10)
    icon:Show()
    if type(icon.SetAtlas) == "function" then
        pcall(icon.SetAtlas, icon, "common-search-magnifyingglass")
    end
    icon:SetVertexColor(0.6, 0.6, 0.6)
    frame.searchIcon = icon

    local clear = child("Button")
    clear:SetSize(17, 17)
    clear:Hide()
    local clearIcon = child("Texture")
    clearIcon:SetSize(10, 10)
    clear.Icon = clearIcon
    frame.clearButton = clear

    frame.hasFocus = false
    -- The template's focus handlers own the chrome (Blizzard's
    -- SearchBoxTemplate_OnEditFocusGained/Lost): a factory that
    -- overwrites OnEditFocusLost without chaining it loses the
    -- empty-text hide, so SetFocus/ClearFocus only flip the flag
    -- and dispatch, like the client.
    function frame:SetFocus()
        self.hasFocus = true
        self:RunScript("OnEditFocusGained")
    end
    function frame:ClearFocus()
        self.hasFocus = false
        self:RunScript("OnEditFocusLost")
    end
    frame:SetScript("OnEditFocusGained", function(self)
        if self.searchIcon then self.searchIcon:SetVertexColor(1, 1, 1) end
        if self.clearButton then self.clearButton:Show() end
    end)
    frame:SetScript("OnEditFocusLost", function(self)
        if (self:GetText() or "") == "" then
            if self.searchIcon then self.searchIcon:SetVertexColor(0.6, 0.6, 0.6) end
            if self.clearButton then self.clearButton:Hide() end
        end
    end)

    -- SearchBoxTemplate_OnTextChanged: brighten the icon and show the
    -- clear button when focused or non-empty; dim and hide when
    -- unfocused and empty. The placeholder hides with text.
    local function refreshChrome(self)
        local hasText = (self:GetText() or "") ~= ""
        if self.hasFocus or hasText then
            if self.searchIcon then self.searchIcon:SetVertexColor(1, 1, 1) end
            if self.clearButton then self.clearButton:Show() end
        else
            if self.searchIcon then self.searchIcon:SetVertexColor(0.6, 0.6, 0.6) end
            if self.clearButton then self.clearButton:Hide() end
        end
        if self.Instructions then
            if hasText then self.Instructions:Hide() else self.Instructions:Show() end
        end
    end
    frame:SetScript("OnTextChanged", refreshChrome)

    clear:SetScript("OnClick", function(self)
        frame:SetText("")
        -- The client dispatches OnTextChanged from SetText; re-fire it
        -- here so the chained filter refresh runs through the same path.
        frame:RunScript("OnTextChanged")
        frame:ClearFocus()
    end)
end

H.InstallSearchBox = InstallSearchBox
