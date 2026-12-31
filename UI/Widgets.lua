-- Shared UI widget factories, split out of UI/MainFrame.lua so the tab
-- files (Favorites today, more tabs later) can build controls without
-- duplicating the helper layer. Everything here is a pure factory or a
-- script wrapper: no UI state, no business logic, no live WoW reads at
-- load time.
local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

local Widgets = NS.Module("UI.Widgets", { "Core.Constants", "Core.Util", "Core.Theme", "Core.Appearance", "Services.PortalServices" })
local UtilMod = NS.Mod("Core.Util")
local ServicesMod = NS.Mod("Services.PortalServices")
local ConstantsMod = NS.Mod("Core.Constants")
local ThemeMod = NS.Mod("Core.Theme")
local AppearanceMod = NS.Mod("Core.Appearance")

-- Modern skin decisions are made once, at build time, from the saved
-- appearance. Default appearance takes the shipped Blizzard-template
-- paths below unchanged; Modern draws flat surfaces from Theme's
-- surface tokens instead.
local function modern()
    return AppearanceMod.IsModern()
end

-- Wrap a click handler so a runtime error inside it prints a MuberX line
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
        GameTooltip:SetOwner(self, "ANCHOR_RIGHT")
        GameTooltip:SetText(text, 1, 1, 1, 1, true)
        GameTooltip:Show()
    end))
    control:SetScript("OnLeave", Widgets.SafeClick(function()
        GameTooltip:Hide()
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

-- Invite a character by display name through the checked invite
-- path. The name must be in First Last form; anything else (a
-- whisper address, a concatenated key, a hyphenated form) is
-- refused before it can reach the invite API.
function Widgets.InviteName(name)
    local display = UtilMod.CleanPlayerName(name)
    if not display then return false end
    return ServicesMod.InviteName(display)
end

-- Right-click context menu: a Whisper entry prepping a chat whisper
-- to the given address, plus an Invite entry inviting the given
-- display name. Guarded like every optional modern API; without
-- MenuUtil a right click is a no-op. Callers pass the whisper
-- address and the display name separately: an address such as
-- "ZedArcher-Realm" is never an invite target. The Invite entry
-- appears only when the display name is in First Last form.
function Widgets.OpenWhisperContextMenu(owner, whisperName, inviteName)
    if type(MenuUtil) ~= "table" or type(MenuUtil.CreateContextMenu) ~= "function" then return end
    MenuUtil.CreateContextMenu(owner, function(_, rootDescription)
        rootDescription:CreateButton("Whisper", function()
            Widgets.OpenWhisper(whisperName)
        end)
        local display = UtilMod.CleanPlayerName(inviteName)
        if display then
            rootDescription:CreateButton("Invite", function()
                Widgets.InviteName(display)
            end)
        end
    end)
end

-- Left-justified font string anchored TOPLEFT to the parent at (x, y).
function Widgets.CreateLabel(parent, text, x, y, width, fontObject)
    local label = parent:CreateFontString(nil, "OVERLAY", fontObject or "GameFontHighlight")
    label:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    if width then label:SetWidth(width) end
    label:SetJustifyH("LEFT")
    label:SetText(text or "")
    if modern() then
        local primary = ThemeMod.TextPrimary()
        label:SetTextColor(primary[1], primary[2], primary[3])
    end
    return label
end

-- Flat white8x8 asset (interface/buttons/white8x8) tinted with
-- SetColorTexture, the Modern button's fill. Declared here, above
-- every factory that uses it: a later declaration would read as a
-- nil global at the earlier call sites.
local FLAT_STATE_ASSET = 130871

-- Collapsible section header: the shipped list-header button
-- (ListHeaderVisualTemplate + ListHeaderMixin, the profession
-- category header's visual and code halves), 25px tall, gold title,
-- with the plus/minus collapse icon on the right. onToggle(header)
-- fires after a click flips header.collapsed; the caller owns the
-- state table and refreshes. The template and its mixins ship with
-- the Forever client's Blizzard_SharedXML, so they are used
-- directly: a missing piece errors loudly instead of degrading to a
-- non-collapsible label that hides the failure.
function Widgets.CreateSectionHeader(parent, width, onToggle)
    if modern() then
        -- Modern draws flat, like CreateButton: a plain button with
        -- the white8x8 asset tinted from theme tokens and a gold
        -- GameFontNormal label, but keeps Classic's plus/minus
        -- collapse icon (the same atlases, 20x20) instead of the
        -- template's collapseExpand art.
        local header = CreateFrame("Button", nil, parent)
        header:SetSize(width, 25)
        local raised = ThemeMod.SurfaceRaised()
        header:SetNormalTexture(FLAT_STATE_ASSET)
        local normal = header:GetNormalTexture()
        normal:SetAllPoints(header)
        normal:SetColorTexture(raised[1], raised[2], raised[3], 1)
        local accent = ThemeMod.Accent()
        header:SetHighlightTexture(FLAT_STATE_ASSET)
        local highlight = header:GetHighlightTexture()
        highlight:SetAllPoints(header)
        highlight:SetColorTexture(accent[1], accent[2], accent[3], 0.12)
        header:SetPushedTexture(FLAT_STATE_ASSET)
        local pushed = header:GetPushedTexture()
        pushed:SetAllPoints(header)
        pushed:SetColorTexture(accent[1], accent[2], accent[3], 0.25)
        header:SetNormalFontObject("GameFontNormal")
        header:SetHighlightFontObject("GameFontHighlight")
        header.isCollapsible = true
        header.collapsed = false
        -- OVERLAY, above the state textures: an ARTWORK child can
        -- draw under the button's state fill and vanish until the
        -- pushed state shows.
        local collapseIcon = header:CreateTexture(nil, "OVERLAY")
        collapseIcon:SetSize(20, 20)
        collapseIcon:SetPoint("RIGHT", header, "RIGHT", -6, 0)
        header.collapseIcon = collapseIcon
        local gold = ThemeMod.Gold()
        function header:SetSectionText(text)
            self:SetText(text)
            self.text = text
            local fontString = self:GetFontString()
            if fontString then
                -- Match Classic's ButtonText: LEFT x=8, vertically
                -- centered. A plain Button's label is centered by
                -- default, so re-anchor and left-justify it.
                fontString:SetPoint("LEFT", self, "LEFT", 8, 0)
                fontString:SetJustifyH("LEFT")
                fontString:SetTextColor(gold[1], gold[2], gold[3])
            end
        end
        function header:SetCollapsed(collapsed)
            self.collapsed = collapsed
            self.collapseIcon:SetAtlas(collapsed and "common-button-list-plus"
                or "common-button-list-minus", true)
            self.collapseIcon:Show()
        end
        header:SetScript("OnClick", Widgets.SafeClick(function(self)
            self:SetCollapsed(not self.collapsed)
            if onToggle then onToggle(self) end
        end))
        header:SetCollapsed(false)
        return header
    end
    local header = CreateFrame("Button", nil, parent, "ListHeaderVisualTemplate")
    header:SetSize(width, 25)
    for key, value in pairs(CreateFromMixins(ListHeaderMixin)) do
        header[key] = value
    end
    header.isCollapsible = true
    header.collapsed = false
    header:SetScript("OnLoad", function(self) ListHeaderMixin.OnLoad(self) end)
    header:SetScript("OnEnter", function(self) ListHeaderMixin.OnEnter(self) end)
    header:SetScript("OnLeave", function(self) ListHeaderMixin.OnLeave(self) end)
    header:SetScript("OnMouseDown", function(self) ListHeaderMixin.OnMouseDown(self) end)
    header:SetScript("OnMouseUp", function(self) ListHeaderMixin.OnMouseUp(self) end)
    header:SetScript("OnClick", Widgets.SafeClick(function(self, button)
        ListHeaderMixin.OnClick(self, button)
        self.collapsed = not self.collapsed
        self:UpdateCollapsedState(self.collapsed)
        if onToggle then onToggle(self) end
    end))
    -- Match the column headers (Widgets.AddHeader): GameFontNormal
    -- instead of the template's Game15Font_Shadow, theme gold in
    -- both hover states. The mixin reads title colors through
    -- GetRGB(); Theme.Gold is a plain {r, g, b} table, so wrap it
    -- in the one-method shape the mixin calls instead of depending
    -- on a Color constructor.
    -- Both font objects: the template sets the highlight font to
    -- Game15Font_Shadow too, so changing only the normal font lets
    -- hover swap the label back to the Blizzard default.
    header:SetNormalFontObject("GameFontNormal")
    header:SetHighlightFontObject("GameFontNormal")
    header.ButtonText:SetFontObject("GameFontNormal")
    local gold = ThemeMod.Gold()
    local goldColor = { GetRGB = function() return gold[1], gold[2], gold[3] end }
    header:SetTitleColor(false, goldColor)
    header:SetTitleColor(true, goldColor)
    function header:SetSectionText(text) self:SetHeaderText(text) end
    function header:SetCollapsed(collapsed)
        self.collapsed = collapsed
        self:UpdateCollapsedState(collapsed)
    end
    header:UpdateCollapsedState(false)
    return header
end

-- Rating star: the Auction House lit/off atlas pair. No second
-- argument, so each caller's explicit SetSize stands (useAtlasSize
-- would resize the icon to the atlas's 40x36). The vertex color
-- resets to white so a pooled icon never keeps a stale tint.
function Widgets.SetStar(tex, lit)
    tex:SetAtlas(lit and ConstantsMod.StarAtlasLit or ConstantsMod.StarAtlasUnlit)
    tex:SetVertexColor(1, 1, 1, 1)
end

-- ScrollBox + MinimalScrollBar pair for the tab lists. The scrollable
-- child keeps the rows' existing parenting (rows anchor to it), the
-- managed visibility behavior hides the bar when the content fits,
-- and a 100px pan extent keeps one wheel notch from jumping to the
-- end of a long list. ScrollUtil and the templates are SharedXML
-- globals, not API-index entries, so every use is type-guarded: a
-- client without them gets the box and child, just without scrolling.
function Widgets.CreateScrollBox(parent, width, height, x, y, initialChildHeight)
    local scrollBox = CreateFrame("Frame", nil, parent, "WowScrollBox")
    scrollBox:SetSize(width, height)
    scrollBox:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    if type(scrollBox.EnableMouseWheel) == "function" then scrollBox:EnableMouseWheel(true) end
    local scrollBar = CreateFrame("EventFrame", nil, parent, "MinimalScrollBar")
    scrollBar:SetSize(8, height)
    scrollBar:SetPoint("TOPLEFT", scrollBox, "TOPRIGHT", 2, 0)
    local scrollChild = CreateFrame("Frame", nil, scrollBox)
    scrollChild.scrollable = true
    scrollChild:SetSize(width, initialChildHeight or height)
    scrollBox.ScrollBar = scrollBar
    scrollBox.ScrollChild = scrollChild
    if type(ScrollUtil) == "table" and type(ScrollUtil.InitScrollBoxWithScrollBar) == "function"
        and type(CreateScrollBoxLinearView) == "function" then
        ScrollUtil.InitScrollBoxWithScrollBar(scrollBox, scrollBar, CreateScrollBoxLinearView())
        if type(scrollBox.SetPanExtent) == "function" then scrollBox:SetPanExtent(100) end
        if type(ScrollUtil.AddManagedScrollBarVisibilityBehavior) == "function" then
            ScrollUtil.AddManagedScrollBarVisibilityBehavior(scrollBox, scrollBar)
        end
    end
    return scrollBox, scrollChild, scrollBar
end

-- Re-layout a scroll box after its scrollable child was resized, so
-- the range and bar visibility track the new extent. The child
-- resize already triggers this in the client; calling it explicitly
-- keeps the order deterministic in refresh.
function Widgets.RefreshScrollBox(scrollBox)
    scrollBox:FullUpdate(ScrollBoxConstants.UpdateImmediately)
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
    if tooltip then Widgets.SetControlTooltip(edit, tooltip) end
    return edit
end

-- Search input on SearchBoxTemplate: the shared template draws the
-- magnifier, the clear button and the placeholder inside the box, so
-- there is no hover tooltip. The template's handlers drive that
-- chrome; the factory captures them at build time and chains the
-- caller's onChanged after them, so a client-side template change
-- keeps working. Focus loss and Enter take the same single path:
-- apply the text, then release focus. The placeholder is written into both the
-- template's instructionText and its Instructions child: the client's
-- OnLoad may already have run by the time CreateFrame returns, so the
-- child write is the one that lands. A client without the template
-- still gets a working box, minus the chrome.
function Widgets.CreateSearchBox(parent, width, placeholder, onChanged)
    local edit = CreateFrame("EditBox", nil, parent, "SearchBoxTemplate")
    edit.instructionText = placeholder
    if edit.Instructions then edit.Instructions:SetText(placeholder) end
    edit:SetSize(width, 24)
    edit:SetAutoFocus(false)
    edit:SetMaxLetters(48)
    local templateOnTextChanged = edit:GetScript("OnTextChanged")
    edit:SetScript("OnTextChanged", Widgets.SafeClick(function(self, ...)
        if templateOnTextChanged then templateOnTextChanged(self, ...) end
        if onChanged then onChanged(self) end
    end))
    -- Chain the template's focus-lost handler too: it hides the
    -- clear button (and dims the icon) when the box is empty, so
    -- replacing it outright leaves the "x" showing after a focus
    -- that entered nothing.
    local templateOnEditFocusLost = edit:GetScript("OnEditFocusLost")
    edit:SetScript("OnEditFocusLost", Widgets.SafeClick(function(self)
        if templateOnEditFocusLost then templateOnEditFocusLost(self) end
        if onChanged then onChanged(self) end
    end))
    edit:SetScript("OnEnterPressed", Widgets.SafeClick(function(self)
        if onChanged then onChanged(self) end
        self:ClearFocus()
    end))
    return edit
end

-- Standard action button: UIPanelButtonTemplate at (x, y) with the click
-- wrapped in SafeClick and a tooltip. Used for every plain button in the
-- window (tabs' actions, request answers, the favorites Remove). In
-- Modern the same factory builds a plain Button whose state textures
-- carry the SetColorTexture states: the enabled fill is the
-- button's base color dimmed (Accent for a primary, Surface for a
-- secondary) with a contrast-picked label, hover and pushed tint
-- the fill toward the Accent, and a 1px Border outline delineates
-- the button on any background. The disabled state is a
-- deliberately different ghost: a translucent Border fill, Dim
-- text and a dimmed outline, so enabled and disabled can never be
-- mistaken for each other. The states go through the Button
-- state-texture APIs with the shipped white8x8 asset, recolored
-- via Get*Texture(): "PUSHED" is not a frame draw layer, so a
-- child CreateTexture with that layer errors on the client.
-- A primary button (the 9th argument, for the primary action of a
-- form) dims the Accent instead of the Surface.

-- Black or white, whichever contrasts a fill: the shipped Accent
-- palettes are all bright, so a fixed white label washed out on
-- the blue and amber accents. Luminance 0.5 is the split.
local function ContrastText(rgb)
    local luminance = 0.299 * rgb[1] + 0.587 * rgb[2] + 0.114 * rgb[3]
    if luminance > 0.5 then return { 0, 0, 0 } else return { 1, 1, 1 } end
end

local function Dimmed(rgb, factor)
    return { rgb[1] * factor, rgb[2] * factor, rgb[3] * factor }
end
function Widgets.CreateButton(parent, text, x, y, width, height, callback, tooltip, primary)
    local button
    if modern() then
        button = CreateFrame("Button", nil, parent)
        local surface = ThemeMod.Surface()
        local accent = ThemeMod.Accent()
        button:SetNormalTexture(FLAT_STATE_ASSET)
        button:SetHighlightTexture(FLAT_STATE_ASSET)
        button:SetPushedTexture(FLAT_STATE_ASSET)
        local normal = button:GetNormalTexture()
        normal:SetAllPoints(button)
        -- The enabled fill is the base color dimmed (Accent for the
        -- primary, Surface for the secondary): dark enough to read
        -- as a button against both the window background and a
        -- SurfaceRaised card, with a contrast-picked label.
        local normalFill = primary and Dimmed(accent, 0.45) or Dimmed(surface, 0.55)
        normal:SetColorTexture(normalFill[1], normalFill[2], normalFill[3], 1)
        local hover = button:GetHighlightTexture()
        hover:SetAllPoints(button)
        hover:SetColorTexture(accent[1], accent[2], accent[3], primary and 0.45 or 0.30)
        local pushed = button:GetPushedTexture()
        pushed:SetAllPoints(button)
        pushed:SetColorTexture(accent[1], accent[2], accent[3], primary and 0.65 or 0.45)
        -- A plain Button is a SimpleButton on this client: without a
        -- template its label has no font object, so SetText alone
        -- renders nothing. Give the label its fonts up front (the
        -- template sets the same trio for UIPanelButtonTemplate).
        if type(button.SetNormalFontObject) == "function" then
            button:SetNormalFontObject("GameFontNormal")
            button:SetHighlightFontObject("GameFontHighlight")
        end
        -- Disabled state: without a disabled texture the client falls
        -- back to the normal texture, so a disabled Modern button
        -- looks enabled. The disabled look is a ghost, not a dimmer
        -- version of enabled: a translucent Border fill, Dim text
        -- and a dimmed outline. The outline strips are created after
        -- SetText, so the handlers recolor self.borderStrips when
        -- they fire, not at build time.
        local border = ThemeMod.Border()
        local dim = ThemeMod.DimRGB()
        if type(button.SetDisabledTexture) == "function" then
            button:SetDisabledTexture(FLAT_STATE_ASSET)
            local disabled = button:GetDisabledTexture()
            if disabled then
                disabled:SetAllPoints(button)
                disabled:SetColorTexture(border[1], border[2], border[3], 0.25)
            end
        end
        local function setOutline(self, rgb, alpha)
            if self.borderStrips then
                for _, strip in ipairs(self.borderStrips) do
                    strip:SetColorTexture(rgb[1], rgb[2], rgb[3], alpha)
                end
            end
        end
        button:SetScript("OnDisable", function(self)
            local fs = type(self.GetFontString) == "function" and self:GetFontString() or nil
            if fs then fs:SetTextColor(dim[1], dim[2], dim[3]) end
            setOutline(self, dim, 0.6)
        end)
        button:SetScript("OnEnable", function(self)
            local fs = type(self.GetFontString) == "function" and self:GetFontString() or nil
            if fs then
                local textColor = ContrastText(normalFill)
                fs:SetTextColor(textColor[1], textColor[2], textColor[3])
            end
            setOutline(self, border, 1)
        end)
    else
        button = CreateFrame("Button", nil, parent, "UIPanelButtonTemplate")
    end
    button:SetSize(width, height)
    button:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
    button:SetText(text)
    if modern() then
        -- Buttons carry no SetTextColor of their own: the text color
        -- lives on the button's FontString (SimpleButtonAPI). Color it
        -- only after SetText: the client creates the FontString on the
        -- first SetText, so GetFontString() before that returns nil
        -- and the color silently lands nowhere. Every Modern button
        -- gets the contrast color for its dimmed enabled fill, or
        -- the flat text reads as the client's light default and
        -- vanishes on bright surfaces.
        local fontString = type(button.GetFontString) == "function" and button:GetFontString() or nil
        if fontString then
            local base = primary and ThemeMod.Accent() or ThemeMod.Surface()
            local textColor = ContrastText(Dimmed(base, primary and 0.45 or 0.55))
            fontString:SetTextColor(textColor[1], textColor[2], textColor[3])
        end
        -- A 1px Border outline: the fill alone cannot delineate a
        -- button whose normal color matches the window background
        -- behind it. Decorative children on the BORDER layer, drawn
        -- after the state textures.
        local edge = ThemeMod.Border()
        local function outlineStrip(w, h, point, x, y)
            local tex = button:CreateTexture(nil, "BORDER")
            tex:SetSize(w, h)
            tex:SetPoint(point, button, point, x, y)
            tex:SetColorTexture(edge[1], edge[2], edge[3], 1)
            return tex
        end
        button.borderStrips = {
            outlineStrip(width, 1, "TOPLEFT", 0, 0),
            outlineStrip(width, 1, "BOTTOMLEFT", 0, 0),
            outlineStrip(1, height, "TOPLEFT", 0, 0),
            outlineStrip(1, height, "TOPRIGHT", 0, 0),
        }
    end
    button:SetScript("OnClick", Widgets.SafeClick(callback))
    if tooltip then Widgets.SetControlTooltip(button, tooltip) end
    return button
end

-- Yellow column header for a table-like layout: the selection-border gold
-- (#ffd100) at the font size of the "Portal Service:" status label, so a
-- header reads at the size of the status line. The caller draws the hairline
-- divider below the header row, 6px clear of the first data row.
function Widgets.AddHeader(parent, text, x, y, width)
    if modern() then
        -- Modern headers keep the shared gold (the Classic skin's
        -- header color) and the same Title Case as Classic; the
        -- flat look comes from the shell and controls, not from
        -- shouting headings. The Accent stays for interactive
        -- controls, not for headings.
        local label = Widgets.CreateLabel(parent, text or "", x, y, width, "GameFontNormal")
        local gold = ThemeMod.Gold()
        label:SetTextColor(gold[1], gold[2], gold[3])
        return label
    end
    local label = Widgets.CreateLabel(parent, text, x, y, width, "GameFontNormal")
    local gold = ThemeMod.Gold()
    label:SetTextColor(gold[1], gold[2], gold[3])
    return label
end

-- Shared dropdown on Blizzard's native WowStyle1DropdownTemplate: a
-- DropdownButton whose menu is a MenuUtil radio menu (MenuStyle1, the
-- default MenuVariants mixin). The Menu manager owns the open/close
-- behavior, so re-clicking the button, clicking away and ESC close
-- natively, and the selected row wears the menu's own radio tick.
-- Setup is guarded: without MenuUtil the button still builds and
-- refresh still drives its label, the menu just does not register.
-- opts: position (x, y) for a free-placed button. Returns
-- { button, refresh, open, close, toggle, select, entries }.
local dropdownCounter = 0

function Widgets.CloseOpenDropdown()
    if type(Menu) == "table" and type(Menu.GetManager) == "function" then
        local manager = Menu.GetManager()
        if manager and type(manager.CloseMenus) == "function" then
            manager:CloseMenus()
        end
    end
end

function Widgets.CreateDropdown(parent, anchor, gap, y, width, options, getKey, setKey, tooltip, opts)
    opts = opts or {}
    dropdownCounter = dropdownCounter + 1
    local button = CreateFrame("DropdownButton", "MuberXDropdown" .. dropdownCounter, parent, "WowStyle1DropdownTemplate")
    button:SetSize(width, 25)
    if opts.position then
        button:SetPoint("TOPLEFT", parent, "TOPLEFT", opts.position[1], opts.position[2])
    else
        button:SetPoint("LEFT", anchor, "RIGHT", gap, 0)
        button:SetPoint("TOP", parent, "TOP", 0, y)
    end
    if tooltip and type(button.SetTooltip) == "function" then
        button:SetTooltip(function(menuTooltip)
            if type(GameTooltip_SetTitle) == "function" then
                GameTooltip_SetTitle(menuTooltip, tooltip)
            end
        end)
    end

    local dropdown = { button = button, entries = options }
    local function Refresh()
        local current = getKey()
        local label = options[1] and options[1].label
        for _, option in ipairs(options) do
            if option.key == current then label = option.label end
        end
        button:SetText(label or "")
    end
    dropdown.refresh = Refresh
    -- MenuUtil invokes the setSelected callback as a plain function,
    -- setSelected(data), not as a method; the wrapper also accepts a
    -- method-style call (dropdown:select(key)) for tests and callers.
    local function Select(first, second)
        setKey(second or first)
        Refresh()
    end
    dropdown.select = Select
    local function Close()
        if type(button.CloseMenu) == "function" then button:CloseMenu() end
    end
    dropdown.close = Close
    local function Open()
        if type(button.OpenMenu) == "function" then button:OpenMenu() end
    end
    dropdown.open = Open
    local function Toggle()
        if type(button.IsMenuOpen) == "function" and button:IsMenuOpen() then
            Close()
        else
            Open()
        end
    end
    dropdown.toggle = Toggle

    if type(MenuUtil) == "table" and type(MenuUtil.CreateRadioMenu) == "function" then
        local entries = {}
        for _, option in ipairs(options) do
            entries[#entries + 1] = { option.label, option.key }
        end
        MenuUtil.CreateRadioMenu(button,
            function(data) return data == getKey() end,
            function(data) Select(data) end,
            unpack(entries))
    end
    Refresh()
    return dropdown
end

-- Gold selection border: four 1px strips around the control. Used for the
-- selected tab underline alternative, the listing rows, the destination
-- buttons and the destination filter buttons. Returns { Show, Hide }.
function Widgets.AddSelectionBorder(control, width, height)
    local parts = {}
    if modern() then
        -- Selected backing under the Accent border, so a selected row or
        -- filter chip reads as filled, not only outlined.
        local backing = control:CreateTexture(nil, "BACKGROUND")
        backing:SetSize(width, height)
        backing:SetPoint("TOPLEFT", control, "TOPLEFT")
        local raised = ThemeMod.SurfaceRaised()
        backing:SetColorTexture(raised[1], raised[2], raised[3], 1)
        backing:Hide()
        parts[#parts + 1] = backing
    end
    local function strip(w, h, point, relPoint, x, y)
        local tex = control:CreateTexture(nil, "BORDER")
        tex:SetSize(w, h)
        tex:SetPoint(point, control, relPoint or point, x or 0, y or 0)
        if modern() then
            local accent = ThemeMod.Accent()
            tex:SetColorTexture(accent[1], accent[2], accent[3], 1)
        else
            -- Index the gold components explicitly: a non-tail unpack(GoldColor)
            -- truncates to one value, which SetColorTexture rejects on the client.
            local gold = ThemeMod.Gold()
            tex:SetColorTexture(gold[1], gold[2], gold[3], 1)
        end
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

-- Hover highlight for a data row: the Request a Ride tab driver-row pattern, a white
-- 0.12-alpha HIGHLIGHT texture shown while the mouse is over the row and
-- hidden when it leaves. Every selectable data row carries it so the lists
-- read the same way; the row keeps its own name for the texture
-- (row.highlightTex). The caller sizes the row first, and the row must take
-- the mouse (EnableMouse) for the scripts to fire.
function Widgets.AddRowHover(row)
    -- Persistent panel fill under the hover: the theme's RowFill, at the
    -- spec's card alpha (0.35) in every theme (Classic in a dark neutral),
    -- so the list body itself carries the theme instead of only lighting
    -- up under the mouse.
    local fill = row:CreateTexture(nil, "BACKGROUND")
    fill:SetSize(row:GetWidth(), row:GetHeight())
    fill:SetPoint("TOPLEFT", row, "TOPLEFT")
    if modern() then
        local raised = ThemeMod.SurfaceRaised()
        fill:SetColorTexture(raised[1], raised[2], raised[3], 1)
    else
        local rowFill = ThemeMod.RowFill()
        fill:SetColorTexture(rowFill[1], rowFill[2], rowFill[3], rowFill[4])
    end
    fill:Show()
    row.fillTex = fill
    local highlight = row:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetSize(row:GetWidth(), row:GetHeight())
    highlight:SetPoint("TOPLEFT", row, "TOPLEFT")
    if modern() then
        local accent = ThemeMod.Accent()
        highlight:SetColorTexture(accent[1], accent[2], accent[3], 0.12)
    else
        local hover = ThemeMod.Hover()
        highlight:SetColorTexture(hover[1], hover[2], hover[3], hover[4])
    end
    highlight:Hide()
    row.highlightTex = highlight
    row:SetScript("OnEnter", function(self) self.highlightTex:Show() end)
    row:SetScript("OnLeave", function(self) self.highlightTex:Hide() end)
    return highlight
end

-- Panel box: an optional Theme.PanelFill fill plus four 1px border
-- strips in the given color ({ r, g, b, a }, 0..1), anchored TOPLEFT to
-- the parent at (x, y). The Request a Ride tab's request section uses it:
-- took the dark fill off Classic (its PanelFill alpha is 0, so no fill
-- texture is created and the box stays border-only), while themed
-- windows get the soft panel fill. The strips and fill stay visible,
-- so a caller that wants the box only sometimes shows and hides the
-- returned textures itself. Returns { fill = texture|nil,
-- borders = { four textures } }.
function Widgets.CreateBoxedPanel(parent, x, y, width, height, border)
    local box = {}
    if modern() then
        -- Raised card: opaque SurfaceRaised fill and a 1px Border strip,
        -- replacing the hairline-bordered panel Default draws.
        local raised = ThemeMod.SurfaceRaised()
        local fillTex = parent:CreateTexture(nil, "BACKGROUND")
        fillTex:SetSize(width, height)
        fillTex:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
        fillTex:SetColorTexture(raised[1], raised[2], raised[3], 1)
        fillTex:Show()
        box.fill = fillTex
        local edge = ThemeMod.Border()
        border = { edge[1], edge[2], edge[3], 1 }
    else
        local panelFill = ThemeMod.PanelFill()
        if panelFill[4] > 0 then
            local fillTex = parent:CreateTexture(nil, "BACKGROUND")
            fillTex:SetSize(width, height)
            fillTex:SetPoint("TOPLEFT", parent, "TOPLEFT", x, y)
            fillTex:SetColorTexture(panelFill[1], panelFill[2], panelFill[3], panelFill[4])
            fillTex:Show()
            box.fill = fillTex
        end
    end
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
    if tooltip then Widgets.SetControlTooltip(edit, tooltip) end
    return edit
end