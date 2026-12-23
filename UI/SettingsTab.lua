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

NS.Module("UI.SettingsTab", { "Core.Constants", "Core.Net.Transport", "Core.Net.Presence", "Core.Net.Discovery", "Core.Net.Diagnostics", "UI.Widgets", "UI.MainFrame" }, { "Core.Commands" })
local ConstantsMod = NS.Mod("Core.Constants")
local TransportMod = NS.Mod("Core.Net.Transport")
local PresenceMod = NS.Mod("Core.Net.Presence")
local DiscoveryMod = NS.Mod("Core.Net.Discovery")
local DiagnosticsMod = NS.Mod("Core.Net.Diagnostics")
local WidgetsMod = NS.Mod("UI.Widgets")
local UI = NS.UI
local CreateLabel = WidgetsMod.CreateLabel
local CreateButton = WidgetsMod.CreateButton
local SetControlTooltip = WidgetsMod.SetControlTooltip
local SafeClick = WidgetsMod.SafeClick
local UtilMod = NS.Mod("Core.Util")

-- Status line and footer width: the content width minus the 12px side
-- margins, the same rule as the Find list. Kept local like the other tab
-- geometry.
local SETTINGS_WIDTH = 1228

-- The settings switches (schema 18) persist per character in
-- MuberDB.settings; Database.Initialize coerces every value to a
-- boolean, so the refresh reads them with a plain ~= false test. The
-- checkbox rows are 28px apart; the sound row is a driver-only
-- affordance, so a non-mage never reserves its space and the remaining
-- rows move up (the class cannot change during a session, the same
-- precedent as the My Portals tab).
local SETTINGS_CHECK_SIZE = 24
local SETTINGS_ROW_PITCH = 28

-- Built once from UI:Show() through the addTab closure, which registers
-- the tab and returns its content frame.
function UI:BuildSettingsTab(addTab)
    local tabIcons = ConstantsMod.TabIcons
    -- The taller window lets the status lines breathe (24px pitch) and
    -- pushes the buttons and footer paragraph down with them.
    local settings = addTab("settings", "Settings", tabIcons.Network)
    self.networkLines = {}
    for index = 1, 3 do
        self.networkLines[index] = CreateLabel(settings, "", 12, -12 - (index - 1) * 24, SETTINGS_WIDTH, "GameFontHighlightSmall")
    end

    -- The settings switches. Each row is a checkbox with its label
    -- anchored LEFT to the checkbox's RIGHT edge so the vertical centers
    -- match (the My Portals free-portals pattern). The handlers write
    -- MuberDB.settings and let the refresh sync the check states; the
    -- minimap switch also applies its visibility immediately, and the
    -- auto-join switch joins at once when turned on (turning it off
    -- leaves an existing join alone - the switch gates automatic joins,
    -- it is not a disconnect).
    local y = -92
    if UtilMod.IsMage() then
        self.requestSoundCheck = CreateFrame("CheckButton", nil, settings, "UICheckButtonTemplate")
        self.requestSoundCheck:SetSize(SETTINGS_CHECK_SIZE, SETTINGS_CHECK_SIZE)
        self.requestSoundCheck:SetPoint("TOPLEFT", settings, "TOPLEFT", 14, y)
        self.requestSoundCheck:SetScript("OnClick", SafeClick(function()
            MuberDB.settings.requestSound = not MuberDB.settings.requestSound
            if NS.UI then NS.UI:Refresh() end
        end))
        SetControlTooltip(self.requestSoundCheck, "Play the party-invite chime whenever a new portal request arrives. Drivers only; the sound plays through your own client.")
        local label = CreateLabel(settings, "Play a sound whenever there is a new request", 42, y + 2, 560, "GameFontHighlightSmall")
        label:ClearAllPoints()
        label:SetPoint("LEFT", self.requestSoundCheck, "RIGHT", 4, 0)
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
    local autoJoinLabel = CreateLabel(settings, "Automatically join MuberNet on login", 42, y + 2, 560, "GameFontHighlightSmall")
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
    local minimapLabel = CreateLabel(settings, "Show Minimap Button", 42, y + 2, 560, "GameFontHighlightSmall")
    minimapLabel:ClearAllPoints()
    minimapLabel:SetPoint("LEFT", self.showMinimapCheck, "RIGHT", 4, 0)

    -- The buttons and the footer sit below the last switch row, whatever
    -- its count was.
    y = y - 34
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
        12, y - 48, SETTINGS_WIDTH, "GameFontDisableSmall")
    footer:SetWordWrap(true)
    self.networkFooter = footer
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
    end
    self.autoJoinCheck:SetChecked(not settings or settings.autoJoin ~= false)
    self.showMinimapCheck:SetChecked(not settings or settings.showMinimap ~= false)
end