-- Settings tab: the MuberNet status lines, the persisted settings
-- switches, the network self-test and the help footer. Split out of
-- UI/MainFrame.lua so each tab owns its build and refresh in one file;
-- the methods live on the UI table (NS.UI) so the Refresh dispatch and
-- the tests see them like every other tab's methods. The tab was the
-- Network tab until the settings switches joined it (MUB-68). The
-- connect/leave toggle lives on the Find status row (MUB-63).

local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

NS.Module("UI.SettingsTab", { "Core.Constants", "Core.Theme", "Core.Appearance", "Core.Layout", "Services.PortalServices", "Core.Net.Transport", "Core.Net.Presence", "Core.Net.Discovery", "Core.Net.Diagnostics", "UI.Widgets", "UI.MainFrame" }, { "Core.Commands" })
local ConstantsMod = NS.Mod("Core.Constants")
local ThemeMod = NS.Mod("Core.Theme")
local AppearanceMod = NS.Mod("Core.Appearance")
local LayoutMod = NS.Mod("Core.Layout")
local ServicesMod = NS.Mod("Services.PortalServices")
local TransportMod = NS.Mod("Core.Net.Transport")
local PresenceMod = NS.Mod("Core.Net.Presence")
local DiscoveryMod = NS.Mod("Core.Net.Discovery")
local DiagnosticsMod = NS.Mod("Core.Net.Diagnostics")
local WidgetsMod = NS.Mod("UI.Widgets")
local UI = NS.UI
local CreateLabel = WidgetsMod.CreateLabel
local AddHeader = WidgetsMod.AddHeader
local CreateButton = WidgetsMod.CreateButton
local SetControlTooltip = WidgetsMod.SetControlTooltip
local SafeClick = WidgetsMod.SafeClick
local UtilMod = NS.Mod("Core.Util")

-- Status line and footer width: the content width minus the 12px side
-- margins, the same rule as the Find list. Kept local like the other tab
-- geometry.
local SETTINGS_WIDTH = 1228

-- Sound picker width (MUB-68): the native menu button is 168px wide,
-- the kit menu itself is sized by the Menu manager from its rows.
local SOUND_ITEM_W, SOUND_ITEM_PAD = 160, 4

-- The settings switches (schema 18) persist per character in
-- MuberDB.settings; Database.Initialize coerces every value to a
-- boolean, so the refresh reads them with a plain ~= false test. The
-- rows are 28px apart; the sound switch and its kit picker (MUB-68) are
-- driver-only affordances, so a non-mage never reserves their space and
-- the remaining rows move up (the class cannot change during a session,
-- the same precedent as the My Portals tab).
local SETTINGS_CHECK_SIZE = 24
local SETTINGS_ROW_PITCH = 28

-- Built once from UI:Show() through the addTab closure, which registers
-- the tab and returns its content frame.
function UI:BuildSettingsTab(addTab)
    local tabIcons = ConstantsMod.TabIcons
    -- The taller window lets the status lines breathe (24px pitch) and
    -- pushes the buttons and footer paragraph down with them.
    local settings = addTab("settings", "Settings", tabIcons.Network)
    -- Gold section headers, like the other tabs' table headers: Network,
    -- Behavior, Appearance, Diagnostics. Each header owns its band and
    -- the rows under it step down from the header by one row pitch, and
    -- each header sits one row pitch below the last row above it.
    -- Section gaps: 36px of top spacing separates a heading from the
    -- previous section, 20px of bottom spacing keeps the heading close
    -- to its first row. The Network header has no previous section.
    local SECTION_TOP_GAP, SECTION_BOTTOM_GAP = 36, 20
    self.settingsSectionHeaders = {}
    local networkHeaderY = -12
    self.settingsSectionHeaders.Network = AddHeader(settings, "Network", 12, networkHeaderY, SETTINGS_WIDTH)
    self.networkLines = {}
    for index = 1, 3 do
        self.networkLines[index] = CreateLabel(settings, "", 12, -12 - SECTION_BOTTOM_GAP - (index - 1) * 24, SETTINGS_WIDTH, "GameFontHighlight")
    end

    -- The settings switches. Each row is a checkbox with its label
    -- anchored LEFT to the checkbox's RIGHT edge so the vertical centers
    -- match (the My Portals free-portals pattern). The handlers write
    -- MuberDB.settings and let the refresh sync the check states; the
    -- minimap switch also applies its visibility immediately, and the
    -- auto-join switch joins at once when turned on (turning it off
    -- leaves an existing join alone - the switch gates automatic joins,
    -- it is not a disconnect).
    local behaviorHeaderY = -12 - SECTION_BOTTOM_GAP - 2 * 24 - SECTION_TOP_GAP
    self.settingsSectionHeaders.Behavior = AddHeader(settings, "Behavior", 12, behaviorHeaderY, SETTINGS_WIDTH)
    local y = -12 - SECTION_BOTTOM_GAP - 2 * 24 - SECTION_TOP_GAP - SECTION_BOTTOM_GAP
    if UtilMod.IsMage() then
        self.requestSoundCheck = CreateFrame("CheckButton", nil, settings, "UICheckButtonTemplate")
        self.requestSoundCheck:SetSize(SETTINGS_CHECK_SIZE, SETTINGS_CHECK_SIZE)
        self.requestSoundCheck:SetPoint("TOPLEFT", settings, "TOPLEFT", 14, y)
        self.requestSoundCheck:SetScript("OnClick", SafeClick(function()
            MuberDB.settings.requestSound = not MuberDB.settings.requestSound
            if NS.UI then NS.UI:Refresh() end
        end))
        SetControlTooltip(self.requestSoundCheck, "Play a chime whenever a new portal request arrives, using the sound chosen below. Drivers only; the sound plays through your own client.")
        local label = CreateLabel(settings, "Play a sound whenever there is a new request", 42, y + 2, 560, "GameFontHighlight")
        label:ClearAllPoints()
        label:SetPoint("LEFT", self.requestSoundCheck, "RIGHT", 4, 0)
        y = y - SETTINGS_ROW_PITCH

        -- The kit picker (MUB-68): the menu button reads the saved kit's
        -- label and toggles the menu below it; Play auditions the saved
        -- kit. Both sit on their own row, indented to the switch label,
        -- and push the remaining rows down for the mage only.
        self.soundButtonX, self.soundButtonY = 42, y
        -- The menu button itself is built by BuildSoundPopup below
        -- (shared dropdown); only its position is recorded here.
        self.soundPlayButton = CreateButton(settings, "Play", 250, y, 70, 24, function()
            ServicesMod.PlaySoundTest()
        end, "Play the chosen chime now.")
        -- No reserved footprint: the native menu opens above the rows
        -- and the Menu manager closes it on select, re-click, click-away
        -- and ESC, so the next row keeps the normal pitch.
        y = y - SETTINGS_ROW_PITCH
    end

    self.autoJoinCheck = CreateFrame("CheckButton", nil, settings, "UICheckButtonTemplate")
    self.autoJoinCheck:SetSize(SETTINGS_CHECK_SIZE, SETTINGS_CHECK_SIZE)
    self.autoJoinCheck:SetPoint("TOPLEFT", settings, "TOPLEFT", 14, y)
    self.autoJoinCheck:SetScript("OnClick", SafeClick(function()
        MuberDB.settings.autoJoin = not MuberDB.settings.autoJoin
        -- Apply at once: on joins MuberNet now; off keeps an existing
        -- join and only stops the automatic attempts.
        TransportMod.CheckChannel(MuberDB.settings.autoJoin)
        if NS.UI then NS.UI:Refresh() end
    end))
    SetControlTooltip(self.autoJoinCheck, "Join MuberNet automatically when you log in. With this off, use the Connect button on the Find tab (or /muber connect) to join yourself.")
    local autoJoinLabel = CreateLabel(settings, "Automatically join MuberNet on login", 42, y + 2, 560, "GameFontHighlight")
    autoJoinLabel:ClearAllPoints()
    autoJoinLabel:SetPoint("LEFT", self.autoJoinCheck, "RIGHT", 4, 0)
    y = y - SETTINGS_ROW_PITCH

    self.showMinimapCheck = CreateFrame("CheckButton", nil, settings, "UICheckButtonTemplate")
    self.showMinimapCheck:SetSize(SETTINGS_CHECK_SIZE, SETTINGS_CHECK_SIZE)
    self.showMinimapCheck:SetPoint("TOPLEFT", settings, "TOPLEFT", 14, y)
    self.showMinimapCheck:SetScript("OnClick", SafeClick(function()
        MuberDB.settings.showMinimap = not MuberDB.settings.showMinimap
        if NS.MinimapButton then NS.MinimapButton:UpdateVisibility() end
        if NS.UI then NS.UI:Refresh() end
    end))
    SetControlTooltip(self.showMinimapCheck, "Show the minimap button that opens this window. Hiding it keeps your saved drag position for when you show it again.")
    local minimapLabel = CreateLabel(settings, "Show Minimap Button", 42, y + 2, 560, "GameFontHighlight")
    minimapLabel:ClearAllPoints()
    minimapLabel:SetPoint("LEFT", self.showMinimapCheck, "RIGHT", 4, 0)
    y = y - SETTINGS_ROW_PITCH

    -- y already stepped one row pitch below the last switch row; the
    -- heading needs SECTION_TOP_GAP below it, so step the difference.
    local appearanceHeaderY = y - (SECTION_TOP_GAP - SETTINGS_ROW_PITCH)
    self.settingsSectionHeaders.Appearance = AddHeader(settings, "Appearance", 12, appearanceHeaderY, SETTINGS_WIDTH)
    y = y - (SECTION_TOP_GAP - SETTINGS_ROW_PITCH) - SECTION_BOTTOM_GAP
    -- Appearance picker: the menu button reads the saved
    -- appearance and toggles a menu of Default and Modern.
    self.appearanceButtonX, self.appearanceButtonY = 60, y
    -- The menu button itself is built by BuildAppearancePopup below
    -- (shared dropdown); only its position is recorded here. The
    -- label anchors to the button there, once the button exists.
    self.appearanceLabel = CreateLabel(settings, "Appearance", 14, y + 2, 42, "GameFontHighlight")
    y = y - SETTINGS_ROW_PITCH
    -- Theme picker: the menu button reads the saved theme's label and
    -- toggles a menu of the built-in themes.
    self.themeButtonX, self.themeButtonY = 60, y
    -- The menu button itself is built by BuildThemePopup below
    -- (shared dropdown); only its position is recorded here. The label
    -- anchors to the button there, once the button exists.
    self.themeLabel = CreateLabel(settings, "Theme", 14, y + 2, 42, "GameFontHighlight")
    y = y - SETTINGS_ROW_PITCH
    -- Layout picker: the menu button reads the saved layout and
    -- toggles a menu of Standard, Sidebar, Cards and Split.
    self.layoutButtonX, self.layoutButtonY = 60, y
    -- The menu button itself is built by BuildLayoutPopup below
    -- (shared dropdown); only its position is recorded here. The label
    -- anchors to the button there, once the button exists.
    self.layoutLabel = CreateLabel(settings, "Layout", 14, y + 2, 42, "GameFontHighlight")

    local diagnosticsHeaderY = y - SECTION_TOP_GAP
    self.settingsSectionHeaders.Diagnostics = AddHeader(settings, "Diagnostics", 12, diagnosticsHeaderY, SETTINGS_WIDTH)
    -- The buttons and the footer sit below the last switch row, whatever
    -- its count was.
    y = y - SECTION_TOP_GAP - SECTION_BOTTOM_GAP
    self.networkTestButton = CreateButton(settings, "Network Test", 12, y, 110, 26, function() DiagnosticsMod.Run() end,
        "Run the local network self-test.")
    self.networkHelpButton = CreateButton(settings, "Help", 130, y, 80, 26, function() NS.Mod("Core.Commands").Help() end,
        "Show the slash-command help in chat: window, connect, pricing, scan, peers and status commands.")

    -- The old footer paragraph, moved here as wrapped grey help text.
    -- It explains the network concepts once, on the tab about them.
    -- MUB-54 moved the "Portal casting, grouping, and payment remain
    -- manual." sentence to the bottom of the Find tab, where a rider reads
    -- it right after the request flow.
    local footer = CreateLabel(settings,
        "Muber network presence is separate from portal advertising: you can connect and help peer discovery without knowing any Portal spells. A Network Test checks local protocol handling and outgoing API acceptance; a second Muber client is required to confirm remote delivery.",
        12, y - 48, SETTINGS_WIDTH, "GameFontDisable")
    footer:SetWordWrap(true)
    self.networkFooter = footer
    -- The installed version, at the bottom of the Diagnostics
    -- section, below the footer. The footer wraps to two lines at
    -- SETTINGS_WIDTH, so the label sits a full line below its end
    -- with no clipping against it.
    self.versionLabel = CreateLabel(settings, "Installed version: " .. ConstantsMod.Version, 12, y - 88, 300, "GameFontHighlight")
    self.versionLabel:SetWordWrap(false)

    -- The kit menu is built last so it stacks above every sibling (the
    -- network test buttons sit inside its footprint), and only for a mage,
    -- the class that owns the sound row. The sync seeds the menu label.
    if UtilMod.IsMage() then
        self:BuildSoundPopup(settings, self.soundButtonX, self.soundButtonY)
        self:UpdateSoundPopup()
    end
    self:BuildAppearancePopup(settings, self.appearanceButtonX, self.appearanceButtonY)
    self:UpdateAppearancePopup()
    self:BuildThemePopup(settings, self.themeButtonX, self.themeButtonY)
    self:UpdateThemePopup()
    self:BuildLayoutPopup(settings, self.layoutButtonX, self.layoutButtonY)
    self:UpdateLayoutPopup()
    if AppearanceMod.IsModern() then
        -- Four raised cards, each 12px above its section header and
        -- 12px above the next header (the last ends below the version
        -- label). Drawn last on the BACKGROUND layer so controls stay
        -- above the fills; the Appearance card takes an Accent border.
        local function card(top, bottom)
            return WidgetsMod.CreateBoxedPanel(settings, 12, top, SETTINGS_WIDTH, bottom - top, nil)
        end
        card(networkHeaderY - 12, behaviorHeaderY - 12)
        card(behaviorHeaderY - 12, appearanceHeaderY - 12)
        card(appearanceHeaderY - 12, diagnosticsHeaderY - 12)
        card(diagnosticsHeaderY - 12, y - 88 + 24)
        local accent = ThemeMod.Accent()
        local cardH = (diagnosticsHeaderY - 12) - (appearanceHeaderY - 12)
        local function accentStrip(w, hh, point, x, yy)
            local tex = settings:CreateTexture(nil, "BORDER")
            tex:SetSize(w, hh)
            tex:SetPoint(point, settings, "TOPLEFT", x, yy)
            tex:SetColorTexture(accent[1], accent[2], accent[3], 1)
        end
        accentStrip(SETTINGS_WIDTH, 1, "TOPLEFT", 12, appearanceHeaderY - 12)
        accentStrip(SETTINGS_WIDTH, 1, "TOPLEFT", 12, appearanceHeaderY - 12 + cardH - 1)
        accentStrip(1, cardH, "TOPLEFT", 12, appearanceHeaderY - 12)
        accentStrip(1, cardH, "TOPLEFT", 12 + SETTINGS_WIDTH - 1, appearanceHeaderY - 12)
    end
end

-- The theme menu: the native WowStyle1 dropdown in UI/Widgets.lua,
-- one radio row per built-in theme. Picking one saves
-- MuberDB.settings.theme and rebuilds the window (UI:Rebuild),
-- because build-time colors cannot repaint through a plain refresh.
function UI:BuildThemePopup(settings, x, y)
    local options = {}
    for _, name in ipairs(ThemeMod.Names()) do
        options[#options + 1] = { key = name, label = ThemeMod.Label(name) }
    end
    local dropdown = WidgetsMod.CreateDropdown(settings, nil, 0, 0, 200, options,
        function() return ThemeMod.CurrentName() end,
        function(name) MuberDB.settings.theme = name; UI:Rebuild() end,
        "Choose the built-in color theme. Themes change colors only, never layout.",
        { position = { x, y } })
    self.themeDropdown = dropdown
    self.themeMenuButton = dropdown.button
    -- Center the label on the button by midpoint: a LEFT anchor takes
    -- its vertical center from the control's vertical center, with no
    -- hand-computed font offset (the rule for every control+label pair).
    self.themeLabel:ClearAllPoints()
    self.themeLabel:SetPoint("LEFT", dropdown.button, "LEFT", -46, 0)
end

function UI:ToggleThemePopup()
    if self.themeDropdown then self.themeDropdown:toggle() end
end

function UI:HideThemePopup()
    if self.themeDropdown then self.themeDropdown:close() end
end

function UI:UpdateThemePopup()
    if self.themeDropdown then self.themeDropdown:refresh() end
end

-- The appearance menu: one radio row per appearance. Picking one
-- saves MuberDB.settings.appearance and rebuilds the window
-- (UI:Rebuild), because build-time skin cannot repaint through a
-- plain refresh.
function UI:BuildAppearancePopup(settings, x, y)
    local options = {}
    for _, name in ipairs(AppearanceMod.Names()) do
        options[#options + 1] = { key = name, label = name }
    end
    local dropdown = WidgetsMod.CreateDropdown(settings, nil, 0, 0, 200, options,
        function() return AppearanceMod.CurrentName() end,
        function(name) MuberDB.settings.appearance = name; UI:Rebuild() end,
        "Choose the overall look. Modern is the flat app skin; Default keeps the Blizzard template skin. Layouts and themes work with either.",
        { position = { x, y } })
    self.appearanceDropdown = dropdown
    self.appearanceMenuButton = dropdown.button
    self.appearanceLabel:ClearAllPoints()
    self.appearanceLabel:SetPoint("LEFT", dropdown.button, "LEFT", -46, 0)
end

function UI:ToggleAppearancePopup()
    if self.appearanceDropdown then self.appearanceDropdown:toggle() end
end

function UI:HideAppearancePopup()
    if self.appearanceDropdown then self.appearanceDropdown:close() end
end

function UI:UpdateAppearancePopup()
    if self.appearanceDropdown then self.appearanceDropdown:refresh() end
end

-- The layout menu: one radio row per layout. Picking one saves
-- MuberDB.settings.layout and rebuilds the window (UI:Rebuild),
-- because geometry is decided once at build time.
function UI:BuildLayoutPopup(settings, x, y)
    local options = {}
    for _, name in ipairs(LayoutMod.Names()) do
        options[#options + 1] = { key = name, label = name }
    end
    local dropdown = WidgetsMod.CreateDropdown(settings, nil, 0, 0, 200, options,
        function() return LayoutMod.CurrentName() end,
        function(name) MuberDB.settings.layout = name; UI:Rebuild() end,
        "Choose how the lists are arranged. Every layout offers the same controls and behavior.",
        { position = { x, y } })
    self.layoutDropdown = dropdown
    self.layoutMenuButton = dropdown.button
    self.layoutLabel:ClearAllPoints()
    self.layoutLabel:SetPoint("LEFT", dropdown.button, "LEFT", -46, 0)
end

function UI:ToggleLayoutPopup()
    if self.layoutDropdown then self.layoutDropdown:toggle() end
end

function UI:HideLayoutPopup()
    if self.layoutDropdown then self.layoutDropdown:close() end
end

function UI:UpdateLayoutPopup()
    if self.layoutDropdown then self.layoutDropdown:refresh() end
end

-- The kit menu (MUB-68): the native WowStyle1 dropdown in
-- UI/Widgets.lua, one grounded kit per row. Picking one saves it
-- and auditions it: hearing the chime is how the choice lands.
-- The Menu manager closes it on select, re-click, click-away
-- and ESC.
function UI:BuildSoundPopup(settings, x, y)
    local options = {}
    for _, entry in ipairs(ConstantsMod.RequestSounds) do
        options[#options + 1] = { key = entry.kit, label = entry.label }
    end
    local dropdown = WidgetsMod.CreateDropdown(settings, nil, 0, 0, SOUND_ITEM_W + 2 * SOUND_ITEM_PAD, options,
        function() return ServicesMod.ResolveRequestSoundKit() end,
        function(kit)
            MuberDB.settings.requestSoundKit = kit
            ServicesMod.PlaySoundTest(kit)
            if NS.UI then NS.UI:Refresh() end
        end,
        "Choose the chime that plays for a new portal request.",
        { position = { x, y } })
    self.soundDropdown = dropdown
    self.soundMenuButton = dropdown.button
end

function UI:ToggleSoundPopup()
    if self.soundDropdown then self.soundDropdown:toggle() end
end

function UI:HideSoundPopup()
    if self.soundDropdown then self.soundDropdown:close() end
end

-- Sync the picker to the saved kit: the menu button reads the resolved
-- kit's label and the chosen item wears the checkmark. Runs on every
-- settings refresh and before the menu opens.
function UI:UpdateSoundPopup()
    if self.soundDropdown then self.soundDropdown:refresh() end
end

function UI:RefreshSettings()
    self.networkLines[1]:SetText(PresenceMod.StatusText())
    self.networkLines[2]:SetText(TransportMod.StatusText())
    self.networkLines[3]:SetText(DiscoveryMod.StatusText())
    -- Sync the check states from the saved settings; the handlers write
    -- the database and this reads it back, so the checks and the saved
    -- state can never drift apart.
    local settings = MuberDB and MuberDB.settings
    if self.requestSoundCheck then
        self.requestSoundCheck:SetChecked(not settings or settings.requestSound ~= false)
        -- The picker follows the same saved state: the menu label and the
        -- gold border move with the chosen kit.
        self:UpdateSoundPopup()
    end
    self.autoJoinCheck:SetChecked(not settings or settings.autoJoin ~= false)
    self.showMinimapCheck:SetChecked(not settings or settings.showMinimap ~= false)
    self:UpdateAppearancePopup()
    self:UpdateThemePopup()
    self:UpdateLayoutPopup()
end