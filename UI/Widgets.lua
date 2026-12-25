-- Shared UI widget factories, split out of UI/MainFrame.lua so the tab
-- files (Favorites today, more tabs later) can build controls without
-- duplicating the helper layer. Everything here is a pure factory or a
-- script wrapper: no UI state, no business logic, no live WoW reads at
-- load time.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local Widgets = NS.Module("UI.Widgets", { "Core.Constants", "Core.Util", "Core.Theme" })
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local ThemeMod = NS.Mod("Core.Theme")

-- Wrap a click handler so a runtime error inside it prints a Muber line
-- instead of surfacing as a Lua error mid-interaction. Every OnClick,
-- OnEnter and script callback in the UI goes through this.
function Widgets.SafeClick(callback)
    return function(self, ...)
        local ok, err = pcall(callback, self, ...)
        if not ok then UtilMod.Print("That action failed: " .. tostring(err)) end
    end
end

-- Tooltip on a control: the standard anchor and hide-on-leave pair, with
-- the tooltip text captured at setup. Used for every interactive control
-- that explains itself on hover.
function Widgets.SetControlTooltip(control, text)
    control:SetScript("OnEnter", Widgets.SafeClick(function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(text, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end))
    control:SetScript("OnLeave", Widgets.SafeClick(function()
        if GameTooltip then GameTooltip:Hide() end
    end))
end

-- Open a whisper edit box for a player. ChatFrameUtil.SendTell is the
-- canonical open-whisper: it only preps the chat edit box ("/w <name> ") for
-- the player to send, so it is not a protected send and needs no chat
-- lockdown deferral. The type guard keeps a client or harness without
-- Blizzard_ChatFrameBase from erroring.
function Widgets.OpenWhisper(name)
    if type(name) ~= "string" or name == "" then return end
    if type(ChatFrameUtil) == "table" and type(ChatFrameUtil.SendTell) == "function" then
        ChatFrameUtil.SendTell(name)
    end
end

-- Left-justified font string anchored TOPLEFT to the parent at (x, y).
function Widgets.CreateLabel(parent, text, x, y, width, fontObject)
    local label = parent:CreateFontString(nil, "OVERLAY", fontObject or "GameFontHighlight")
    label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    if width then label:SetWidth(width) end
    label:SetJustifyH("LEFT")
    label:SetText(text or "")
    return label
end

-- Plain-text edit box for notes (driver note, favorite notes).
-- Deliberately NOT a generalization of the gold edit box: the gold filter
-- and the 7-letter cap are load-bearing for prices, and a shared helper
-- with a mode flag would complicate both callers. Same commit
-- discipline: Enter releases focus (which fires OnEditFocusLost, so one
-- commit path covers both), Escape restores the last synced text, and the
-- commit runs only when the text differs from lastText. SetMaxLetters
-- enforces the note cap (NoteMaxChars) while typing; SanitizeNote remains
-- the writer of record.
function Widgets.CreateTextEditBox(parent, width, initialValue, tooltip, onCommit)
    local edit = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    edit:SetSize(width, 24)
    edit:SetAutoFocus(false)
    edit:SetMaxLetters(ConstantsMod.NoteMaxChars)
    initialValue = tostring(initialValue or "")
    edit:SetText(initialValue)
    edit.lastText = initialValue
    edit:SetScript("OnEscapePressed", Widgets.SafeClick(function(self)
        self:SetText(self.lastText or "")
        self:ClearFocus()
    end))
    edit:SetScript("OnEnterPressed", Widgets.SafeClick(function(self) self:ClearFocus() end))
    if onCommit then
        edit:SetScript("OnEditFocusLost", Widgets.SafeClick(function(self)
            local text = self:GetText()
            if text == self.lastText then return end
            onCommit(self, text)
        end))
    end
    Widgets.SetControlTooltip(edit, tooltip or "Enter text, up to the note limit.")
    return edit
end

-- Standard action button: UIPanelButtonTemplate at (x, y) with the click
-- wrapped in SafeClick and a tooltip. Used for every plain button in the
-- window (tabs' actions, request answers, the favorites Remove).
function Widgets.CreateButton(parent, text, x, y, width, height, callback, tooltip)
    local button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    button:SetSize(width, height)
    button:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    button:SetText(text)
    button:SetScript("OnClick", Widgets.SafeClick(callback))
    Widgets.SetControlTooltip(button, tooltip or ("Click to " .. tostring(text) .. "."))
    return button
end

-- Yellow column header for a table-like layout: the selection-border gold
-- (#ffd100) at the font size of the "Portal Service:" status label, so a
-- header reads at the size of the status line. The caller draws the hairline
-- divider below the header row, 6px clear of the first data row.
function Widgets.AddHeader(parent, text, x, y, width)
    local label = Widgets.CreateLabel(parent, text, x, y, width, "GameFontNormal")
    label:SetTextColor(unpack(ThemeMod.Gold()))
    return label
end

-- Shared dropdown built from Blizzard primitives verified against the
-- Forever shipped UI source: a UIPanelButtonTemplate button with the
-- scroll-down arrow texture (Interface\ChatFrame\UI-ChatIcon-ScrollDown-Up,
-- the one UIDropDownMenuButtonTemplate itself uses), a BackdropTemplate
-- popup, radio-check textures on the rows (Interface\Common\
-- UI-DropDownRadioChecks, bottom-left quadrant, as in
-- UIDropDownMenuButtonTemplate), FULLSCREEN_DIALOG strata above the
-- window and its row hovers, and registration in UISpecialFrames so
-- ESC closes it. The classic UIDropDownMenu API does exist on Forever
-- (Blizzard_SharedXML loads its Mainline file), but its template is
-- CharacterCreate glue art over three shared single-column lists with
-- a securecall initializer; Muber needs themed fills and fixed
-- widths, so the popup is hand-built on the primitives instead.
-- Every popup is a single column. A full-screen dismiss frame under
-- the popup closes it on any click away without changing the value;
-- re-clicking the button and picking a row close it too.
-- opts: itemWidth, itemHeight (20), pitchY, pad (4). Returns
-- { button, popup, items, refresh, open, close, toggle }.
local openDropdown = nil
local dropdownCounter = 0

function Widgets.CloseOpenDropdown()
    if openDropdown then openDropdown:close() end
end

function Widgets.CreateDropdown(parent, anchor, gap, y, width, options, getKey, setKey, tooltip, opts)
    opts = opts or {}
    local pad = opts.pad or 4
    local itemHeight = opts.itemHeight or 20
    local pitchY = opts.pitchY or 24
    local itemWidth = opts.itemWidth or (width - 2 * pad)
    local height = #options * pitchY + 2 * pad

    local dropdown = {}
    local function Refresh()
        local current = getKey()
        local label = options[1] and options[1].label
        for _, option in ipairs(options) do
            if option.key == current then label = option.label end
        end
        dropdown.button:SetText(label or "")
        for _, item in ipairs(dropdown.items or {}) do
            if item.key == current then item.check:Show() else item.check:Hide() end
        end
    end
    dropdown.refresh = Refresh
    local function Close()
        if openDropdown == dropdown then openDropdown = nil end
        dropdown.popup:Hide()
        dropdown.dismiss:Hide()
    end
    dropdown.close = Close
    local function Open()
        if openDropdown and openDropdown ~= dropdown then openDropdown:close() end
        Refresh()
        dropdown.dismiss:Show()
        dropdown.popup:Show()
        openDropdown = dropdown
    end
    dropdown.open = Open
    local function Toggle()
        if dropdown.popup.shown then Close() else Open() end
    end
    dropdown.toggle = Toggle

    dropdown.button = Widgets.CreateButton(parent, "", 0, 0, width, 24, Toggle, tooltip)
    dropdown.button:ClearAllPoints()
    if opts.position then
        dropdown.button:SetPoint("TOPLEFT", parent, "TOPLEFT", opts.position[1], opts.position[2])
    else
        dropdown.button:SetPoint("LEFT", anchor, "RIGHT", gap, 0)
        dropdown.button:SetPoint("TOP", parent, "TOP", 0, y)
    end
    local arrow = dropdown.button:CreateTexture(nil, "ARTWORK")
    arrow:SetSize(16, 16)
    arrow:SetPoint("RIGHT", dropdown.button, "RIGHT", -4, 0)
    arrow:SetTexture("Interface\\ChatFrame\\UI-ChatIcon-ScrollDown-Up")
    dropdown.arrow = arrow

    -- The dismiss layer is created before the popup so the popup draws
    -- above it: any click that is not on the popup lands here and
    -- closes the dropdown without changing the value. It is a Button,
    -- not a Frame: only buttons support the OnClick script handler.
    local dismiss = CreateFrame("Button", nil, UIParent)
    dismiss:SetSize(4096, 4096)
    dismiss:SetPoint("CENTER", UIParent, "CENTER", 0, 0)
    if dismiss.SetFrameStrata then dismiss:SetFrameStrata("DIALOG") end
    dismiss:EnableMouse(true)
    dismiss:SetScript("OnClick", Widgets.SafeClick(Close))
    if dismiss.EnableKeyboard then dismiss:EnableKeyboard(true) end
    dismiss:SetScript("OnKeyDown", function(_, key) if key == "ESCAPE" then Close() end end)
    dismiss:Hide()
    dropdown.dismiss = dismiss

    dropdownCounter = dropdownCounter + 1
    local popup = CreateFrame("Frame", "MuberDropdownPopup" .. dropdownCounter, UIParent, "BackdropTemplate")
    if popup.SetFrameStrata then popup:SetFrameStrata("FULLSCREEN_DIALOG") end
    if popup.SetToplevel then popup:SetToplevel(true) end
    if popup.SetClampedToScreen then popup:SetClampedToScreen(true) end
    popup:SetSize(width, height)
    popup:SetPoint("TOPLEFT", dropdown.button, "BOTTOMLEFT", 0, -4)
    if popup.SetBackdrop then
        popup:SetBackdrop({
            bgFile = "Interface\\Tooltips\\UI-Tooltip-Background",
            edgeFile = "Interface\\Tooltips\\UI-Tooltip-Border",
            tile = true, tileSize = 16, edgeSize = 16,
            insets = { left = 4, right = 4, top = 4, bottom = 4 },
        })
        local panelFill = ThemeMod.PanelFill()
        popup:SetBackdropColor(panelFill[1], panelFill[2], panelFill[3], panelFill[4])
        local hairline = ThemeMod.Hairline()
        popup:SetBackdropBorderColor(hairline[1], hairline[2], hairline[3])
    else
        local fill = popup:CreateTexture(nil, "BACKGROUND")
        fill:SetSize(width, height)
        fill:SetPoint("TOPLEFT", popup, "TOPLEFT")
        local panelFill = ThemeMod.PanelFill()
        fill:SetColorTexture(panelFill[1], panelFill[2], panelFill[3], panelFill[4])
        Widgets.CreateBoxedPanel(popup, 0, 0, width, height, ThemeMod.Hairline())
    end
    if popup.EnableKeyboard then popup:EnableKeyboard(true) end
    popup:SetScript("OnKeyDown", function(_, key) if key == "ESCAPE" then Close() end end)
    -- ESC through the client's special-frames list, as Blizzard frames do.
    if type(UISpecialFrames) == "table" and popup.GetName then
        local name = popup:GetName()
        if name then UISpecialFrames[#UISpecialFrames + 1] = name end
    end
    dropdown.popup = popup

    dropdown.items = {}
    for index, option in ipairs(options) do
        local item = CreateFrame("Button", nil, popup)
        item:SetSize(itemWidth, itemHeight)
        item:SetPoint("TOPLEFT", popup, "TOPLEFT", pad, -(pad + (index - 1) * pitchY))
        item:RegisterForClicks("LeftButtonUp")
        item:SetHighlightTexture("Interface\\QuestFrame\\UI-QuestTitleHighlight")
        local check = item:CreateTexture(nil, "ARTWORK")
        check:SetSize(16, 16)
        check:SetPoint("LEFT", item, "LEFT", 4, 0)
        check:SetTexture("Interface\\Common\\UI-DropDownRadioChecks")
        check:SetTexCoord(0, 0.5, 0.5, 1.0)
        check:Hide()
        local text = item:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        text:SetPoint("LEFT", item, "LEFT", 24, 0)
        text:SetJustifyH("LEFT")
        text:SetText(option.label)
        item.label = text
        item.check = check
        item.width, item.height = itemWidth, itemHeight
        for key, value in pairs(option) do
            if key ~= "label" then item[key] = value end
        end
        local chosen = option.key
        item:SetScript("OnClick", Widgets.SafeClick(function()
            Close()
            setKey(chosen)
        end))
        dropdown.items[index] = item
    end
    popup:Hide()
    Refresh()
    return dropdown
end

-- Gold selection border: four 1px strips around the control. Used for the
-- selected tab underline alternative, the listing rows, the destination
-- buttons and the destination filter buttons. Returns { Show, Hide }.
function Widgets.AddSelectionBorder(control, width, height)
    local parts = {}
    local function strip(w, h, point, relPoint, x, y)
        local tex = control:CreateTexture(nil, "BORDER")
        tex:SetSize(w, h)
        tex:SetPoint(point, control, relPoint or point, x or 0, y or 0)
        -- Index the gold components explicitly: a non-tail unpack(GoldColor)
        -- truncates to one value, which SetColorTexture rejects on the client.
        local gold = ThemeMod.Gold()
        tex:SetColorTexture(gold[1], gold[2], gold[3], 1)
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

-- Hover highlight for a data row: the Find-tab mage-row pattern, a white
-- 0.12-alpha HIGHLIGHT texture shown while the mouse is over the row and
-- hidden when it leaves. Every selectable data row carries it so the lists
-- read the same way; the row keeps its own name for the texture
-- (row.highlightTex). The caller sizes the row first, and the row must take
-- the mouse (EnableMouse) for the scripts to fire.
function Widgets.AddRowHover(row)
    local highlight = row:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetSize(row:GetWidth(), row:GetHeight())
    highlight:SetPoint("TOPLEFT", row, "TOPLEFT")
    local hover = ThemeMod.Hover()
    highlight:SetColorTexture(hover[1], hover[2], hover[3], hover[4])
    highlight:Hide()
    row.highlightTex = highlight
    row:SetScript("OnEnter", function(self) self.highlightTex:Show() end)
    row:SetScript("OnLeave", function(self) self.highlightTex:Hide() end)
    return highlight
end

-- Border-only panel box: four 1px border strips in the given color
-- ({ r, g, b, a }, 0..1), anchored TOPLEFT to the parent at (x, y). The
-- Find tab's request section uses it (MUB-54: the MUB-51 dark fill came
-- off, the border took the divider hairline color white @ 0.25); the
-- strips stay visible, so a caller that wants the box only sometimes shows
-- and hides the returned textures itself. Returns { borders = { four
-- textures } }.
function Widgets.CreateBoxedPanel(parent, x, y, width, height, border)
    local box = {}
    -- All four strips anchor TOPLEFT to the parent with computed offsets:
    -- the box's position is a TOPLEFT offset, and the parent's own height
    -- is not known here, so a BOTTOMLEFT anchor would land somewhere else.
    local function strip(w, h, dx, dy)
        local tex = parent:CreateTexture(nil, "BORDER")
        tex:SetSize(w, h)
        tex:SetPoint("TOPLEFT", parent, "TOPLEFT", dx, dy)
        tex:SetColorTexture(border[1], border[2], border[3], border[4])
        tex:Show()
        return tex
    end
    box.borders = {
        strip(width, 1, x, y),
        strip(width, 1, x, y - height),
        strip(1, height, x, y),
        strip(1, height, x + width - 1, y),
    }
    return box
end

-- Gold amount edit box with an optional commit-on-focus-loss. Enter releases
-- focus, which fires OnEditFocusLost, so the commit runs from exactly one
-- script; Escape restores the last synced text and cancels. The commit
-- callback receives (editBox, text) and decides what an empty box means.
-- SetNumeric(true) is gone because it blocks "." and "," on Forever;
-- an OnTextChanged filter (Util.SanitizeGoldText) keeps the text a gold
-- amount while typing instead. Only user input is filtered, so the
-- programmatic SetText resyncs never re-enter the filter.
function Widgets.CreateNumericEditBox(parent, width, initialValue, tooltip, onCommit)
    local edit = CreateFrame("EditBox", nil, parent, "InputBoxTemplate")
    edit:SetSize(width, 24)
    edit:SetAutoFocus(false)
    edit:SetMaxLetters(5)
    edit:SetText(tostring(initialValue or 0))
    edit.lastText = tostring(initialValue or 0)
    edit:SetScript("OnTextChanged", function(self, userInput)
        if not userInput then return end
        local text = self:GetText()
        local sanitized = UtilMod.SanitizeGoldText(text)
        if sanitized ~= text then self:SetText(sanitized) end
    end)
    edit:SetScript("OnEscapePressed", Widgets.SafeClick(function(self)
        self:SetText(self.lastText or "")
        self:ClearFocus()
    end))
    edit:SetScript("OnEnterPressed", Widgets.SafeClick(function(self) self:ClearFocus() end))
    if onCommit then
        edit:SetScript("OnEditFocusLost", Widgets.SafeClick(function(self)
            local text = self:GetText()
            if text == self.lastText then return end
            onCommit(self, text)
        end))
    end
    Widgets.SetControlTooltip(edit, tooltip or "Enter a gold amount, up to two decimals.")
    return edit
end