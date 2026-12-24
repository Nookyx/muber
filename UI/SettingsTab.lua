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

NS.Module("UI.SettingsTab", { "Core.Constants", "Core.Theme", "Services.PortalServices", "Core.Net.Transport", "Core.Net.Presence", "Core.Net.Discovery", "Core.Net.Diagnostics", "UI.Widgets", "UI.MainFrame" }, { "Core.Commands" })
local ConstantsMod = NS.Mod("Core.Constants")
local ThemeMod = NS.Mod("Core.Theme")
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

-- Sound picker geometry (MUB-68): the kit popup lists every grounded kit
-- two per row in 160x20 items on a 22px vertical / 164px horizontal pitch,
-- with 4px padding inside the popup box.
local SOUND_ITEM_W, SOUND_ITEM_H, SOUND_ITEM_PAD = 160, 20, 4
local SOUND_COL_PITCH = SOUND_ITEM_W + SOUND_ITEM_PAD
local SOUND_ROW_PITCH = SOUND_ITEM_H + 2
local SOUND_COLS = 2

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
    -- the rows under it step down from the header by one row pitch.
    self.settingsSectionHeaders = {}
    self.settingsSectionHeaders.Network = AddHeader(settings, "Network", 12, -12, SETTINGS_WIDTH)
    self.networkLines = {}
    for index = 1, 3 do
        self.networkLines[index] = CreateLabel(settings, "", 12, -36 - (index - 1) * 24, SETTINGS_WIDTH, "GameFontHighlight")
    end

    -- The settings switches. Each row is a checkbox with its label
    -- anchored LEFT to the checkbox's RIGHT edge so the vertical centers
    -- match (the My Portals free-portals pattern). The handlers write
    -- MuberDB.settings and let the refresh sync the check states; the
    -- minimap switch also applies its visibility immediately, and the
    -- auto-join switch joins at once when turned on (turning it off
    -- leaves an existing join alone - the switch gates automatic joins,
    -- it is not a disconnect).
    self.settingsSectionHeaders.Behavior = AddHeader(settings, "Behavior", 12, -110, SETTINGS_WIDTH)
    local y = -138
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
        -- label and toggles the popup below it; Play auditions the saved
        -- kit. Both sit on their own row, indented to the switch label,
        -- and push the remaining rows down for the mage only.
        self.soundMenuButton = CreateButton(settings, "", 42, y, 200, 24, function()
            UI:ToggleSoundPopup()
        end, "Choose the chime that plays for a new portal request.")
        self.soundPlayButton = CreateButton(settings, "Play", 250, y, 70, 24, function()
            ServicesMod.PlaySoundTest()
        end, "Play the chosen chime now.")
        -- Reserve the kit popup's footprint under the picker: the popup
        -- opens downward from the menu button and is 202px tall, so the
        -- next row must start a full popup height below the picker or
        -- the popup covers it. The gap reads as section breathing room
        -- when the popup is closed.
        y = y - SETTINGS_ROW_PITCH - 202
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

    self.settingsSectionHeaders.Appearance = AddHeader(settings, "Appearance", 12, y, SETTINGS_WIDTH)
    y = y - SETTINGS_ROW_PITCH
    -- Theme picker: the menu button reads the saved theme's label and
    -- toggles a popup of the built-in themes (palette tokens only).
    self.themeMenuButton = CreateButton(settings, "", 56, y, 200, 24, function()
        UI:ToggleThemePopup()
    end, "Choose the built-in color theme. Themes change colors only, never layout.")
    local themeLabel = CreateLabel(settings, "Theme", 14, y + 2, 38, "GameFontHighlight")

    self.settingsSectionHeaders.Diagnostics = AddHeader(settings, "Diagnostics", 12, y - 34, SETTINGS_WIDTH)
    -- The buttons and the footer sit below the last switch row, whatever
    -- its count was.
    y = y - 34 - SETTINGS_ROW_PITCH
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

    -- The kit popup is built last so it stacks above every sibling (the
    -- network test buttons sit inside its footprint), and only for a mage,
    -- the class that owns the sound row. The sync seeds the menu label.
    if UtilMod.IsMage() then
        self:BuildSoundPopup(settings)
        self:UpdateSoundPopup()
    end
    self:BuildThemePopup(settings)
    self:UpdateThemePopup()
end

-- The theme popup: one row per built-in theme, anchored below the
-- theme menu button. The saved theme wears the gold selection border.
-- Picking one saves MuberDB.settings.theme and rebuilds the window
-- (UI:Rebuild), because build-time colors cannot repaint through a
-- plain refresh.
function UI:BuildThemePopup(settings)
    local names = ThemeMod.Names()
    local width, height = 200, #names * 24 + 8
    local popup = CreateFrame("Frame", nil, settings)
    popup:SetSize(width, height)
    popup:SetPoint("TOPLEFT", self.themeMenuButton, "BOTTOMLEFT", 0, -4)
    local fill = popup:CreateTexture(nil, "BACKGROUND")
    fill:SetSize(width, height)
    fill:SetPoint("TOPLEFT", popup, "TOPLEFT")
    local panelFill = ThemeMod.PanelFill()
    fill:SetColorTexture(panelFill[1], panelFill[2], panelFill[3], panelFill[4])
    WidgetsMod.CreateBoxedPanel(popup, 0, 0, width, height, ThemeMod.Hairline())
    self.themeItems = {}
    for index, name in ipairs(names) do
        local item = CreateFrame("Button", nil, popup)
        item:SetSize(192, 20)
        item:SetPoint("TOPLEFT", popup, "TOPLEFT", 4, -4 - (index - 1) * 24)
        item:RegisterForClicks("LeftButtonUp")
        local text = item:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        text:SetPoint("LEFT", item, "LEFT", 6, 0)
        text:SetJustifyH("LEFT")
        text:SetText(ThemeMod.Label(name))
        item.themeName = name
        item.goldBorder = WidgetsMod.AddSelectionBorder(item, 192, 20)
        item:SetScript("OnClick", SafeClick(function()
            MuberDB.settings.theme = name
            UI:HideThemePopup()
            UI:Rebuild()
        end))
        self.themeItems[index] = item
    end
    popup:SetShown(false)
    self.themePopup = popup
end

function UI:ToggleThemePopup()
    if not self.themePopup then return end
    if self.themePopup.shown then
        self.themePopup:Hide()
    else
        self:UpdateThemePopup()
        self.themePopup:Show()
    end
end

function UI:HideThemePopup()
    if self.themePopup then self.themePopup:Hide() end
end

function UI:UpdateThemePopup()
    if not self.themeMenuButton then return end
    self.themeMenuButton:SetText(ThemeMod.Label(ThemeMod.CurrentName()))
    for _, item in ipairs(self.themeItems or {}) do
        if item.themeName == ThemeMod.CurrentName() then item.goldBorder:Show() else item.goldBorder:Hide() end
    end
end

-- The kit popup (MUB-68): a black 0.75 fill with a hairline border,
-- anchored below the menu button. One 160x20 item per grounded kit, two
-- per row in Constants order; the saved kit wears the gold selection
-- border. The popup is a child of the tab content, so it hides with the
-- tab when another tab is selected: no stale open state outlives the tab.
function UI:BuildSoundPopup(settings)
    local sounds = ConstantsMod.RequestSounds
    local rows = math.ceil(#sounds / SOUND_COLS)
    local width = SOUND_COLS * SOUND_ITEM_W + (SOUND_COLS + 1) * SOUND_ITEM_PAD
    local height = rows * SOUND_ROW_PITCH + SOUND_ITEM_PAD
    local popup = CreateFrame("Frame", nil, settings)
    popup:SetSize(width, height)
    popup:SetPoint("TOPLEFT", self.soundMenuButton, "BOTTOMLEFT", 0, -4)

    local fill = popup:CreateTexture(nil, "BACKGROUND")
    fill:SetSize(width, height)
    fill:SetPoint("TOPLEFT", popup, "TOPLEFT")
    fill:SetColorTexture(0, 0, 0, 0.75)
    WidgetsMod.CreateBoxedPanel(popup, 0, 0, width, height, { 1, 1, 1, 0.25 })

    self.soundItems = {}
    for index, entry in ipairs(sounds) do
        local col = ((index - 1) % SOUND_COLS) + 1
        local row = math.floor((index - 1) / SOUND_COLS) + 1
        local item = CreateFrame("Button", nil, popup)
        item:SetSize(SOUND_ITEM_W, SOUND_ITEM_H)
        item:SetPoint("TOPLEFT", popup, "TOPLEFT",
            SOUND_ITEM_PAD + (col - 1) * SOUND_COL_PITCH,
            -(SOUND_ITEM_PAD + (row - 1) * SOUND_ROW_PITCH))
        item:RegisterForClicks("LeftButtonUp")

        local itemFill = item:CreateTexture(nil, "BACKGROUND")
        itemFill:SetSize(SOUND_ITEM_W, SOUND_ITEM_H)
        itemFill:SetPoint("TOPLEFT", item, "TOPLEFT")
        itemFill:SetColorTexture(0, 0, 0, 0.75)
        local text = item:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        text:SetPoint("LEFT", item, "LEFT", 6, 0)
        text:SetJustifyH("LEFT")
        text:SetText(entry.label)
        item.label = text
        item.kit = entry.kit
        item.goldBorder = WidgetsMod.AddSelectionBorder(item, SOUND_ITEM_W, SOUND_ITEM_H)
        item:SetScript("OnClick", SafeClick(function()
            MuberDB.settings.requestSoundKit = entry.kit
            -- Audition on pick: hearing the chime is how the choice lands.
            ServicesMod.PlaySoundTest(entry.kit)
            UI:HideSoundPopup()
            if NS.UI then NS.UI:Refresh() end
        end))
        self.soundItems[index] = item
    end
    popup:SetShown(false)
    self.soundPopup = popup
end

-- The menu button toggles the popup; opening re-syncs the selection so a
-- kit chosen on another session (or a sanitized fallback) shows correctly.
function UI:ToggleSoundPopup()
    if not self.soundPopup then return end
    if self.soundPopup.shown then
        self.soundPopup:Hide()
    else
        self:UpdateSoundPopup()
        self.soundPopup:Show()
    end
end

function UI:HideSoundPopup()
    if self.soundPopup then self.soundPopup:Hide() end
end

-- Sync the picker to the saved kit: the menu button reads the resolved
-- kit's label and the chosen item wears the gold border. Runs on every
-- settings refresh and before the popup opens.
function UI:UpdateSoundPopup()
    if not self.soundMenuButton then return end
    local kit = ServicesMod.ResolveRequestSoundKit()
    local label = ""
    for _, entry in ipairs(ConstantsMod.RequestSounds) do
        if entry.kit == kit then label = entry.label; break end
    end
    self.soundMenuButton:SetText(label)
    for _, item in ipairs(self.soundItems or {}) do
        if item.kit == kit then item.goldBorder:Show() else item.goldBorder:Hide() end
    end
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
    self:UpdateThemePopup()
end