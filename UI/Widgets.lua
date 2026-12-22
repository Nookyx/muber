-- Shared UI widget factories, split out of UI/MainFrame.lua so the tab
-- files (Favorites today, more tabs later) can build controls without
-- duplicating the helper layer. Everything here is a pure factory or a
-- script wrapper: no UI state, no business logic, no live WoW reads at
-- load time.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local Widgets = NS.Module("UI.Widgets", { "Core.Constants", "Core.Util" })
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")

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
-- enforces the 64-char wire cap while typing; SanitizeNote remains the
-- writer of record.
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