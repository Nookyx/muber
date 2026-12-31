-- Settings tab: the MuberXMesh status lines, the persisted settings
-- switches, the network self-test and the help footer. Split out of
-- UI/MainFrame.lua so each tab owns its build and refresh in one file;
-- the methods live on the UI table (NS.UI) so the Refresh dispatch and
-- the tests see them like every other tab's methods. The
-- Connect/Disconnect toggle lives in the Network section here (the
-- header bubble is the read-only status mirror).

local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

NS.Module("UI.SettingsTab", { "Core.Constants", "Core.Layout", "Core.Theme", "Core.Appearance", "Services.PortalServices", "Core.Mesh.Transport", "Core.Mesh.Presence", "Core.Mesh.Discovery", "Core.Mesh.Diagnostics", "UI.Widgets", "UI.MainFrame" }, { "Core.Commands" })
local ConstantsMod = NS.Mod("Core.Constants")
local LayoutMod = NS.Mod("Core.Layout")
local ThemeMod = NS.Mod("Core.Theme")
local AppearanceMod = NS.Mod("Core.Appearance")
local ServicesMod = NS.Mod("Services.PortalServices")
local TransportMod = NS.Mod("Core.Mesh.Transport")
local ChannelMod = NS.Mod("Core.Mesh.Channel")
local PresenceMod = NS.Mod("Core.Mesh.Presence")
local DiscoveryMod = NS.Mod("Core.Mesh.Discovery")
local DiagnosticsMod = NS.Mod("Core.Mesh.Diagnostics")
local WidgetsMod = NS.Mod("UI.Widgets")
local UI = NS.UI
local CreateLabel = WidgetsMod.CreateLabel
local AddHeader = WidgetsMod.AddHeader
local CreateButton = WidgetsMod.CreateButton
local SetControlTooltip = WidgetsMod.SetControlTooltip
local SafeClick = WidgetsMod.SafeClick
local UtilMod = NS.Mod("Core.Util")

-- Status line and footer width: the content width minus the 12px side
-- margins, the same rule as the Request a Ride list. Kept local like the other tab
-- geometry.
local SETTINGS_WIDTH = 1228

-- Sound picker width: the native menu button is 168px wide,
-- the kit menu itself is sized by the Menu manager from its rows.
local SOUND_ITEM_W, SOUND_ITEM_PAD = 160, 4

-- The settings switches (schema 18) persist per character in
-- MuberXDB.settings; Database.Initialize coerces every value to a
-- boolean, so the refresh reads them with a plain ~= false test. The
-- rows are 28px apart; the sound switch and its kit picker are
-- driver-only affordances, so a non-mage never reserves their space and
-- the remaining rows move up (the class cannot change during a session,
-- the same precedent as the Offer Rides tab).
local SETTINGS_CHECK_SIZE = 24
local SETTINGS_ROW_PITCH = 28

-- Built once from UI:Show() through the addTab closure, which registers
-- the tab and returns its content frame.
function UI:BuildSettingsTab(addTab)
    local tabIcons = ConstantsMod.TabIcons
    -- The taller window lets the status lines breathe (24px pitch) and
    -- pushes the buttons and footer paragraph down with them.
    local settings = addTab("settings", "Settings", tabIcons.settings)
    -- The whole tab scrolls: every control below anchors to the
    -- scroll child at the same relative coordinates it used to use
    -- on the content frame, so the layout cursor is unchanged and
    -- future rows need no space reclaiming. The viewport fills the content
    -- height for the appearance; the child is sized to the final
    -- extent at the end of the build.
    local geo = LayoutMod.CurrentGeometry()
    local settingsScroll, settingsScrollChild = WidgetsMod.CreateScrollBox(
        settings, SETTINGS_WIDTH, geo.ContentHeight, 0, 0, SETTINGS_ROW_PITCH)
    self.settingsScroll = settingsScroll
    self.settingsScrollChild = settingsScrollChild
    settings = settingsScrollChild
    -- Gold section headers, like the other tabs' table headers, in
    -- day-to-day order: Behavior first (the switches users touch),
    -- then Network (connect, auto-join), then Appearance, and
    -- Diagnostics always last. Layout is a cursor, not a chain of
    -- absolute offsets: y is the top of the next row to place, each
    -- row advances it by its pitch, and sectionHeader places a heading
    -- one section gap below the last row, then steps the cursor one
    -- bottom gap below the heading. Reordering a section is moving
    -- its block; adding a row is one advance, not new arithmetic.
    -- Section gaps: 36px of top spacing separates a heading from the
    -- previous section, 20px of bottom spacing keeps the heading close
    -- to its first row.
    local SECTION_TOP_GAP, SECTION_BOTTOM_GAP = 36, 20
    self.settingsSectionHeaders = {}
    local y = -12
    local firstHeader = true
    local function sectionHeader(key, text)
        -- After the first header, y already sits one row pitch below
        -- the last row, so the heading takes the remaining difference.
        local headerY = firstHeader and y or y - (SECTION_TOP_GAP - SETTINGS_ROW_PITCH)
        firstHeader = false
        self.settingsSectionHeaders[key] = AddHeader(settings, text, 12, headerY, SETTINGS_WIDTH)
        y = headerY - SECTION_BOTTOM_GAP
        return headerY
    end
    local firstHeaderY = sectionHeader("Behavior", "Behavior")

    -- The settings switches. Each row is a checkbox with its label
    -- anchored LEFT to the checkbox's RIGHT edge so the vertical centers
    -- match (the Offer Rides free-portals pattern). The handlers write
    -- MuberXDB.settings and let the refresh sync the check states; the
    -- minimap switch also applies its visibility immediately.
    if UtilMod.IsMage() then
        self.requestSoundCheck = CreateFrame("CheckButton", nil, settings, "UICheckButtonTemplate")
        self.requestSoundCheck:SetSize(SETTINGS_CHECK_SIZE, SETTINGS_CHECK_SIZE)
        self.requestSoundCheck:SetPoint("TOPLEFT", settings, "TOPLEFT", 14, y)
        self.requestSoundCheck:SetScript("OnClick", SafeClick(function()
            MuberXDB.settings.requestSound = not MuberXDB.settings.requestSound
            if NS.UI then NS.UI:Refresh() end
        end))
        SetControlTooltip(self.requestSoundCheck, "Play a chime whenever a new portal request arrives, using the sound chosen below. Drivers only; the sound plays through your own client.")
        local label = CreateLabel(settings, "Play a sound whenever there is a new request", 42, y + 2, 560, "GameFontHighlight")
        label:ClearAllPoints()
        label:SetPoint("LEFT", self.requestSoundCheck, "RIGHT", 4, 0)
        y = y - SETTINGS_ROW_PITCH

        -- The kit picker: the menu button reads the saved kit's
        -- label and toggles the menu below it; Play auditions the saved
        -- kit. Both sit on their own row, indented to the switch label,
        -- and push the remaining rows down for the mage only.
        self.soundButtonX, self.soundButtonY = 42, y
        -- The menu button itself is built by BuildSoundPopup below
        -- (shared dropdown); only its position is recorded here.
        self.soundPlayButton = CreateButton(settings, "Play", 250, y, 70, 24, function()
            ServicesMod.PlaySoundTest()
        end)
        -- No reserved footprint: the native menu opens above the rows
        -- and the Menu manager closes it on select, re-click, click-away
        -- and ESC, so the next row keeps the normal pitch.
        y = y - SETTINGS_ROW_PITCH
    end

    -- The response-sound rows: unlike the driver request chime, a
    -- rider can be any class, so these build for everyone. The
    -- switch owns the accept and decline kit pickers below it.
    self.responseSoundCheck = CreateFrame("CheckButton", nil, settings, "UICheckButtonTemplate")
    self.responseSoundCheck:SetSize(SETTINGS_CHECK_SIZE, SETTINGS_CHECK_SIZE)
    self.responseSoundCheck:SetPoint("TOPLEFT", settings, "TOPLEFT", 14, y)
    self.responseSoundCheck:SetScript("OnClick", SafeClick(function()
        MuberXDB.settings.responseSound = not MuberXDB.settings.responseSound
        if NS.UI then NS.UI:Refresh() end
    end))
    SetControlTooltip(self.responseSoundCheck, "Play a sound when a driver accepts or declines your portal request, using the sounds chosen below. The sound plays through your own client.")
    local responseLabel = CreateLabel(settings, "Play a sound when a request is accepted or declined", 42, y + 2, 560, "GameFontHighlight")
    responseLabel:ClearAllPoints()
    responseLabel:SetPoint("LEFT", self.responseSoundCheck, "RIGHT", 4, 0)

    -- The accept kit picker on its own subrow under the toggle:
    -- an "accepted:" label indented to the toggle label, the menu
    -- at 140..308 and Play at 320, inside the 1228px content width.
    self.acceptSoundLabel = CreateLabel(settings, "accepted:", 42, y - SETTINGS_ROW_PITCH + 2, 80, "GameFontHighlight")
    self.acceptSoundButtonX, self.acceptSoundButtonY = 140, y - SETTINGS_ROW_PITCH
    self.acceptSoundPlayButton = CreateButton(settings, "Play", 320, y - SETTINGS_ROW_PITCH, 70, 24, function()
        ServicesMod.PlayResponseSoundTest(ServicesMod.ResolveAcceptSoundKit())
    end)
    y = y - 2 * SETTINGS_ROW_PITCH

    -- The decline kit picker on the next subrow, same shape.
    self.declineSoundLabel = CreateLabel(settings, "declined:", 42, y + 2, 80, "GameFontHighlight")
    self.declineSoundButtonX, self.declineSoundButtonY = 140, y
    self.declineSoundPlayButton = CreateButton(settings, "Play", 320, y, 70, 24, function()
        ServicesMod.PlayResponseSoundTest(ServicesMod.ResolveDeclineSoundKit())
    end)
    y = y - SETTINGS_ROW_PITCH

    self.showMinimapCheck = CreateFrame("CheckButton", nil, settings, "UICheckButtonTemplate")
    self.showMinimapCheck:SetSize(SETTINGS_CHECK_SIZE, SETTINGS_CHECK_SIZE)
    self.showMinimapCheck:SetPoint("TOPLEFT", settings, "TOPLEFT", 14, y)
    self.showMinimapCheck:SetScript("OnClick", SafeClick(function()
        MuberXDB.settings.showMinimap = not MuberXDB.settings.showMinimap
        if NS.MinimapButton then NS.MinimapButton:UpdateVisibility() end
        if NS.UI then NS.UI:Refresh() end
    end))
    SetControlTooltip(self.showMinimapCheck, "Show the minimap button that opens this window. Hiding it keeps your saved drag position for when you show it again.")
    local minimapLabel = CreateLabel(settings, "Show Minimap Button", 42, y + 2, 560, "GameFontHighlight")
    minimapLabel:ClearAllPoints()
    minimapLabel:SetPoint("LEFT", self.showMinimapCheck, "RIGHT", 4, 0)
    y = y - SETTINGS_ROW_PITCH

    if UtilMod.IsMage() then
        self.runeGuardCheck = CreateFrame("CheckButton", nil, settings, "UICheckButtonTemplate")
        self.runeGuardCheck:SetSize(SETTINGS_CHECK_SIZE, SETTINGS_CHECK_SIZE)
        self.runeGuardCheck:SetPoint("TOPLEFT", settings, "TOPLEFT", 14, y)
        self.runeGuardCheck:SetScript("OnClick", SafeClick(function()
            MuberXDB.settings.runeGuard = not MuberXDB.settings.runeGuard
            -- Apply at once: turning it off resumes a paused driver,
            -- turning it on pauses one already at zero.
            ServicesMod.EvaluateRuneGuard()
            if NS.UI then NS.UI:Refresh() end
        end))
        SetControlTooltip(self.runeGuardCheck, "Pause portal advertising when you have no Runes of Portals, so riders are not sent to a driver who cannot cast. You stay connected to MuberXMesh. Offering resumes automatically when you buy more runes, and you are warned once when your count drops to 3 or fewer. Turn this off to keep advertising with no runes.")
        local runeGuardLabel = CreateLabel(settings, "Pause offering when out of Runes of Portals", 42, y + 2, 560, "GameFontHighlight")
        runeGuardLabel:ClearAllPoints()
        runeGuardLabel:SetPoint("LEFT", self.runeGuardCheck, "RIGHT", 4, 0)
        y = y - SETTINGS_ROW_PITCH

        self.autoInviteCheck = CreateFrame("CheckButton", nil, settings, "UICheckButtonTemplate")
        self.autoInviteCheck:SetSize(SETTINGS_CHECK_SIZE, SETTINGS_CHECK_SIZE)
        self.autoInviteCheck:SetPoint("TOPLEFT", settings, "TOPLEFT", 14, y)
        self.autoInviteCheck:SetScript("OnClick", SafeClick(function()
            MuberXDB.settings.autoInvite = not MuberXDB.settings.autoInvite
            if NS.UI then NS.UI:Refresh() end
        end))
        SetControlTooltip(self.autoInviteCheck, "Invite a rider to your party when you accept their request. With this off, accept still sends the terms whisper but no invite goes out; use the Invite button on the Accepted row to invite by hand. Casting remains manual.")
        local autoInviteLabel = CreateLabel(settings, "Invite the requester automatically when accepting", 42, y + 2, 560, "GameFontHighlight")
        autoInviteLabel:ClearAllPoints()
        autoInviteLabel:SetPoint("LEFT", self.autoInviteCheck, "RIGHT", 4, 0)
        y = y - SETTINGS_ROW_PITCH
    end

    -- The connection controls: the Connect/Disconnect toggle, then
    -- the auto-join switch (a network control, kept with them rather
    -- than among the Behavior switches).
    sectionHeader("Network", "Network")
    self.connectButton = CreateButton(settings, "Connect", 12, y, 130, 24, function()
        if ChannelMod.OnNetwork() then
            NS.Mod("Core.Commands").Disconnect()
        else
            NS.Mod("Core.Commands").Connect()
        end
    end)
    -- 8px of breathing room below the 24px Connect button.
    y = y - 32
    self.autoJoinCheck = CreateFrame("CheckButton", nil, settings, "UICheckButtonTemplate")
    self.autoJoinCheck:SetSize(SETTINGS_CHECK_SIZE, SETTINGS_CHECK_SIZE)
    self.autoJoinCheck:SetPoint("TOPLEFT", settings, "TOPLEFT", 14, y)
    self.autoJoinCheck:SetScript("OnClick", SafeClick(function()
        MuberXDB.settings.autoJoin = not MuberXDB.settings.autoJoin
        -- Apply at once: on joins MuberXMesh now; off keeps an existing
        -- join and only stops the automatic attempts.
        ChannelMod.CheckChannel(MuberXDB.settings.autoJoin)
        if NS.UI then NS.UI:Refresh() end
    end))
    SetControlTooltip(self.autoJoinCheck, "Join MuberXMesh automatically when you log in. With this off, use the Connect button above (or /muberx connect) to join yourself.")
    local autoJoinLabel = CreateLabel(settings, "Automatically join MuberXMesh on login", 42, y + 2, 560, "GameFontHighlight")
    autoJoinLabel:ClearAllPoints()
    autoJoinLabel:SetPoint("LEFT", self.autoJoinCheck, "RIGHT", 4, 0)
    y = y - SETTINGS_ROW_PITCH

    sectionHeader("Appearance", "Appearance")
    -- Appearance picker: the menu button reads the saved
    -- appearance and toggles a menu of Classic and Modern. The button
    -- sits at x 120 so its label, anchored 108px left of it, starts
    -- on the 12px margin with room for "Appearance" in full.
    self.appearanceButtonX, self.appearanceButtonY = 120, y
    -- The menu button itself is built by BuildAppearancePopup below
    -- (shared dropdown); only its position is recorded here. The
    -- label anchors to the button there, once the button exists.
    self.appearanceLabel = CreateLabel(settings, "Appearance", 14, y + 2, 42, "GameFontHighlight")
    y = y - SETTINGS_ROW_PITCH
    if not AppearanceMod.IsModern() then
        -- Classic frame background (prototype): one picker row below
        -- Appearance. The menu builds below with the other pickers;
        -- only its position is recorded here.
        self.classicBackgroundButtonX, self.classicBackgroundButtonY = 120, y
        self.classicBackgroundLabel = CreateLabel(settings, "Frame background", 14, y + 2, 42, "GameFontHighlight")
        y = y - SETTINGS_ROW_PITCH
    end
    -- Theme picker: the menu button reads the saved theme's label and
    -- toggles a menu of the built-in themes.
    self.themeButtonX, self.themeButtonY = 120, y
    -- The menu button itself is built by BuildThemePopup below
    -- (shared dropdown); only its position is recorded here. The label
    -- anchors to the button there, once the button exists.
    self.themeLabel = CreateLabel(settings, "Theme", 14, y + 2, 42, "GameFontHighlight")
    y = y - SETTINGS_ROW_PITCH
    sectionHeader("Diagnostics", "Diagnostics")
    -- The three status lines are readouts (presence, transport,
    -- discovery), so they live here with the other diagnostic tools
    -- rather than above the switches. 24px pitch, like the row pitch
    -- their labels breathe at.
    self.networkLines = {}
    for index = 1, 3 do
        self.networkLines[index] = CreateLabel(settings, "", 12, y, SETTINGS_WIDTH, "GameFontHighlight")
        y = y - 24
    end
    -- The buttons and the footer sit below the status lines: Help,
    -- Network Test, Peers and Debug, each 8px right of its neighbour,
    -- same row and height (the row ends at x 386, well inside the
    -- 1228px content width).
    self.networkHelpButton = CreateButton(settings, "Help", 12, y, 80, 26, function() NS.Mod("Core.Commands").Help() end,
        "Show the slash-command help in chat: window, connect, pricing, scan, peers and status commands.")
    self.networkTestButton = CreateButton(settings, "Network Test", 100, y, 110, 26, function() DiagnosticsMod.Run() end,
        "Run the local network self-test.")
    self.peersButton = CreateButton(settings, "Peers", 218, y, 80, 26, function() DiagnosticsMod.ReportPeers() end,
        "Show the players MuberX knows about in chat: drivers, contacts and unverified suggestions, and who is offline. The same report as /muberx peers.")
    self.debugButton = CreateButton(settings, "Debug", 306, y, 80, 26, function() NS.Mod("Core.Commands").Debug() end,
        "Print the diagnostic report in chat: version, realm and region, discovery, presence and transport counters. The same report as /muberx debug.")

    -- The installed version first, directly under the Diagnostics
    -- buttons, then the grey presence explanation below it. The
    -- footer wraps to two lines at SETTINGS_WIDTH; the Modern card
    -- bottom (y - 88) still clears its end.
    self.versionLabel = CreateLabel(settings, "Installed version: " .. ConstantsMod.Version, 12, y - 36, 300, "GameFontHighlight")
    self.versionLabel:SetWordWrap(false)
    -- The old footer paragraph, moved here as wrapped grey help text.
    -- It explains the network concepts once, on the tab about them.
    -- moved the "Portal casting, grouping, and payment remain
    -- manual." sentence to the bottom of the Request a Ride tab, where a rider reads
    -- it right after the request flow.
    local footer = CreateLabel(settings,
        "MuberX network presence is separate from portal advertising: you can connect and help peer discovery without knowing any Portal spells. A Network Test checks local protocol handling and outgoing API acceptance; a second MuberX client is required to confirm remote delivery.",
        12, y - 56, SETTINGS_WIDTH, "GameFontDisable")
    footer:SetWordWrap(true)
    self.networkFooter = footer

    -- The kit menus are built last so they stack above every sibling
    -- (the network test buttons sit inside their footprint). The
    -- request menu is Mage-only, like its row; the response menus
    -- build for every class. The sync seeds each menu label.
    if UtilMod.IsMage() then
        self:BuildSoundPopup(settings, self.soundButtonX, self.soundButtonY)
        self:UpdateSoundPopup()
    end
    self:BuildAcceptSoundPopup(settings, self.acceptSoundButtonX, self.acceptSoundButtonY)
    self:UpdateAcceptSoundPopup()
    self:BuildDeclineSoundPopup(settings, self.declineSoundButtonX, self.declineSoundButtonY)
    self:UpdateDeclineSoundPopup()
    self:BuildAppearancePopup(settings, self.appearanceButtonX, self.appearanceButtonY)
    self:UpdateAppearancePopup()
    self:BuildThemePopup(settings, self.themeButtonX, self.themeButtonY)
    self:UpdateThemePopup()
    if not AppearanceMod.IsModern() then
        self:BuildClassicBackgroundPopup(settings, self.classicBackgroundButtonX, self.classicBackgroundButtonY)
    end
    if AppearanceMod.IsModern() then
        -- One raised card for the whole tab: 8px above the first
        -- header so the heading sits clearly inside it (the header
        -- is only 12px below the content top, so the card stays
        -- inside the content frame), ending 32px below the footer
        -- label's top so both footer lines clear the bottom strip,
        -- inset
        -- 4px on the left and right of the content so no text or
        -- control sits on the border. No inter-section dividers:
        -- the section headers carry the grouping. Drawn last on
        -- the BACKGROUND layer so controls stay above the fill.
        -- CreateBoxedPanel takes a positive height measured
        -- downward from the top. The card fits the scroll child
        -- (SETTINGS_WIDTH wide) with a 4px inset on each side.
        local cardTop = firstHeaderY + 8
        local cardBottom = y - 88
        self.settingsCard = WidgetsMod.CreateBoxedPanel(settings, 4, cardTop, SETTINGS_WIDTH - 8, cardTop - cardBottom, nil)
    end
    -- Size the scroll child to the full extent (8px below the
    -- footer/card bottom) so the bar tracks the real content and
    -- the last rows stay reachable on both appearances.
    settingsScrollChild:SetSize(SETTINGS_WIDTH, -(y - 88) + 8)
    WidgetsMod.RefreshScrollBox(settingsScroll)
end

-- The theme menu: the native WowStyle1 dropdown in UI/Widgets.lua,
-- one radio row per built-in theme. Picking one saves
-- MuberXDB.settings.theme and rebuilds the window (UI:Rebuild),
-- because build-time colors cannot repaint through a plain refresh.
-- One builder for the Settings dropdowns: the native WowStyle1
-- menu, the button, and the label repositioning that pairs the
-- label's midpoint with the button's. Callers supply the options
-- and the saved-value accessors; the dropdown, button and label
-- fields are stored under the given names.
function UI:BuildSettingsDropdown(settings, x, y, width, options, getKey, setKey, tooltip, dropdownField, buttonField, labelField, labelOffset)
    local dropdown = WidgetsMod.CreateDropdown(settings, nil, 0, 0, width, options, getKey, setKey, tooltip,
        { position = { x, y } })
    self[dropdownField] = dropdown
    self[buttonField] = dropdown.button
    if labelField then
        -- Center the label on the button by midpoint: a LEFT anchor
        -- takes its vertical center from the control's vertical
        -- center, with no hand-computed font offset (the rule for
        -- every control+label pair). The default offset leaves room
        -- for the longer "Appearance" word; short subrow labels sit
        -- closer to their menu.
        self[labelField]:ClearAllPoints()
        self[labelField]:SetWidth(100)
        self[labelField]:SetPoint("LEFT", dropdown.button, "LEFT", labelOffset or -108, 0)
    end
end

function UI:RefreshSettingsDropdown(dropdownField)
    local dropdown = self[dropdownField]
    if dropdown then dropdown:refresh() end
end

function UI:BuildThemePopup(settings, x, y)
    local options = {}
    for _, name in ipairs(ThemeMod.Names()) do
        options[#options + 1] = { key = name, label = ThemeMod.Label(name) }
    end
    self:BuildSettingsDropdown(settings, x, y, 200, options,
        function()
            local saved = MuberXDB and MuberXDB.settings and MuberXDB.settings.theme
            for _, name in ipairs(ThemeMod.Names()) do
                if name == saved then return saved end
            end
            -- Names() is alphabetical, so the default is named
            -- explicitly rather than taken as the first entry.
            return "Default"
        end,
        function(name) MuberXDB.settings.theme = name; UI:Rebuild() end,
        "Themes change colors only",
        "themeDropdown", "themeMenuButton", "themeLabel")
end

function UI:UpdateThemePopup()
    self:RefreshSettingsDropdown("themeDropdown")
end

-- The appearance menu: one radio row per appearance. Picking one
-- saves MuberXDB.settings.appearance and rebuilds the window
-- (UI:Rebuild), because build-time skin cannot repaint through a
-- plain refresh.
function UI:BuildAppearancePopup(settings, x, y)
    local options = {}
    for _, name in ipairs(AppearanceMod.Names()) do
        options[#options + 1] = { key = name, label = name }
    end
    self:BuildSettingsDropdown(settings, x, y, 200, options,
        function() return AppearanceMod.Current() end,
        function(name) MuberXDB.settings.appearance = name; UI:Rebuild() end,
        "Modern is the flat skin; Classic keeps the Blizzard skin. Themes work with either",
        "appearanceDropdown", "appearanceMenuButton", "appearanceLabel")
end

function UI:UpdateAppearancePopup()
    self:RefreshSettingsDropdown("appearanceDropdown")
end

-- The Classic frame background picker: one radio row per shipped
-- option. Picking one saves the setting and rebuilds the window,
-- because build-time skin cannot repaint through a plain refresh.
function UI:BuildClassicBackgroundPopup(settings, x, y)
    local options = {}
    for _, name in ipairs(AppearanceMod.ClassicBackgroundNames()) do
        options[#options + 1] = { key = name, label = name }
    end
    self:BuildSettingsDropdown(settings, x, y, 200, options,
        function() return AppearanceMod.ClassicBackground() end,
        function(name) MuberXDB.settings.classicBackground = name; UI:Rebuild() end,
        "Rock and Marble tile; Flat is the panel fill",
        "classicBackgroundDropdown", "classicBackgroundMenuButton", "classicBackgroundLabel")
end

-- A kit menu: the native WowStyle1 dropdown in UI/Widgets.lua,
-- one grounded kit per row. Picking one saves it and auditions it:
-- hearing the chime is how the choice lands. The Menu manager
-- closes it on select, re-click, click-away and ESC.
local function BuildKitPopup(self, settings, x, y, dropdownField, buttonField, getKey, setKey, tooltip, labelField, labelOffset)
    local options = {}
    for _, entry in ipairs(ConstantsMod.RequestSounds) do
        options[#options + 1] = { key = entry.kit, label = entry.label }
    end
    -- Sorted by label, so adding a kit keeps every sound picker
    -- alphabetical regardless of list order.
    table.sort(options, function(a, b) return a.label < b.label end)
    self:BuildSettingsDropdown(settings, x, y, SOUND_ITEM_W + 2 * SOUND_ITEM_PAD, options,
        getKey,
        function(kit)
            setKey(kit)
            if NS.UI then NS.UI:Refresh() end
        end,
        tooltip, dropdownField, buttonField, labelField, labelOffset)
end

function UI:BuildSoundPopup(settings, x, y)
    BuildKitPopup(self, settings, x, y, "soundDropdown", "soundMenuButton",
        function() return ServicesMod.ResolveRequestSoundKit() end,
        function(kit)
            MuberXDB.settings.requestSoundKit = kit
            ServicesMod.PlaySoundTest(kit)
        end,
        "Chime for new requests")
end

function UI:BuildAcceptSoundPopup(settings, x, y)
    BuildKitPopup(self, settings, x, y, "acceptSoundDropdown", "acceptSoundMenuButton",
        function() return ServicesMod.ResolveAcceptSoundKit() end,
        function(kit)
            MuberXDB.settings.acceptSoundKit = kit
            ServicesMod.PlayResponseSoundTest(kit)
        end,
        "Chime when accepted",
        "acceptSoundLabel", -88)
end

function UI:BuildDeclineSoundPopup(settings, x, y)
    BuildKitPopup(self, settings, x, y, "declineSoundDropdown", "declineSoundMenuButton",
        function() return ServicesMod.ResolveDeclineSoundKit() end,
        function(kit)
            MuberXDB.settings.declineSoundKit = kit
            ServicesMod.PlayResponseSoundTest(kit)
        end,
        "Chime when declined",
        "declineSoundLabel", -88)
end

-- Sync a picker to the saved kit: the menu button reads the resolved
-- kit's label and the chosen item wears the checkmark. Runs on every
-- settings refresh and before the menu opens.
function UI:UpdateSoundPopup()
    self:RefreshSettingsDropdown("soundDropdown")
end

function UI:UpdateAcceptSoundPopup()
    self:RefreshSettingsDropdown("acceptSoundDropdown")
end

function UI:UpdateDeclineSoundPopup()
    self:RefreshSettingsDropdown("declineSoundDropdown")
end

function UI:RefreshSettings()
    self.networkLines[1]:SetText(PresenceMod.StatusText())
    self.networkLines[2]:SetText(TransportMod.StatusText())
    self.networkLines[3]:SetText(DiscoveryMod.StatusText())
    -- Sync the check states from the saved settings; the handlers write
    -- the database and this reads it back, so the checks and the saved
    -- state can never drift apart.
    local settings = MuberXDB and MuberXDB.settings
    if self.requestSoundCheck then
        self.requestSoundCheck:SetChecked(not settings or settings.requestSound ~= false)
        -- The picker follows the same saved state: the menu label and the
        -- gold border move with the chosen kit.
        self:UpdateSoundPopup()
    end
    if self.responseSoundCheck then
        self.responseSoundCheck:SetChecked(not settings or settings.responseSound ~= false)
        self:UpdateAcceptSoundPopup()
        self:UpdateDeclineSoundPopup()
    end
    self.autoJoinCheck:SetChecked(not settings or settings.autoJoin ~= false)
    self.showMinimapCheck:SetChecked(not settings or settings.showMinimap ~= false)
    if self.runeGuardCheck then
        self.runeGuardCheck:SetChecked(not settings or settings.runeGuard ~= false)
    end
    if self.autoInviteCheck then
        self.autoInviteCheck:SetChecked(not settings or settings.autoInvite ~= false)
    end
    self:UpdateAppearancePopup()
    self:UpdateThemePopup()
end