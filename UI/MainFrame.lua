-- Main Muber window: the tabbed shell. This file owns the frame, the tab
-- strip and its full-width layout pass, the tab dispatch (SelectTab,
-- Refresh, RefreshBadge) and the minimap wiring. Each tab's build and
-- refresh live in its own file (UI/FindTab.lua, UI/FavoritesTab.lua,
-- UI/PortalsTab.lua, UI/StatsTab.lua, UI/SettingsTab.lua) with methods on
-- this UI table; the shared widget factories live in UI/Widgets.lua. UI
-- callbacks delegate to Services/Transport; no business logic lives here.

local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local UI = NS.Module("UI.MainFrame", { "Core.Constants", "Core.Layout", "Core.Appearance", "Core.Util", "Services.PortalServices", "UI.Widgets" })
NS.UI = UI
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local LayoutMod = NS.Mod("Core.Layout")
local AppearanceMod = NS.Mod("Core.Appearance")
local ThemeMod = NS.Mod("Core.Theme")
local ServicesMod = NS.Mod("Services.PortalServices")
local WidgetsMod = NS.Mod("UI.Widgets")
-- Local aliases keep the widget factories at their existing call sites;
-- the definitions live in UI/Widgets.lua.
local SafeClick = WidgetsMod.SafeClick
local SetControlTooltip = WidgetsMod.SetControlTooltip

-- ---------------------------------------------------------------------------
-- Geometry. Fixed sizes live here as named constants; the build code below
-- anchors everything to the content frames with these values.
-- ---------------------------------------------------------------------------

-- The window is 1280x720: the 860x600 frame crowded every column
-- once the favorites list and the request box arrived. The content frames
-- below scale with these two numbers.
local FRAME_WIDTH, FRAME_HEIGHT = LayoutMod.FrameWidth, LayoutMod.FrameHeight
local TAB_WIDTH, TAB_HEIGHT, TAB_GAP = LayoutMod.TabWidth, LayoutMod.TabHeight, LayoutMod.TabGap
local TAB_TOP = LayoutMod.TabTop
local CONTENT_LEFT, CONTENT_TOP = LayoutMod.ContentLeft, LayoutMod.ContentTop
local CONTENT_WIDTH = FRAME_WIDTH - 2 * CONTENT_LEFT
local CONTENT_HEIGHT = FRAME_HEIGHT + CONTENT_TOP - 12

-- One tab button: plain Button (no Blizzard tab template, so no template
-- risk on Forever), 20x20 icon, label, hover highlight and a gold selected
-- underline. The icon spec comes from Constants.TabIcons: a texture path or
-- the per-faction portal atlas.
local function CreateTabButton(parent, id, label, iconSpec, x, tabHeight, tabTop)
    tabHeight = tabHeight or TAB_HEIGHT
    tabTop = tabTop or TAB_TOP
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(TAB_WIDTH, tabHeight)
    button:SetPoint("TOPLEFT", parent, "TOPLEFT", x, tabTop)
    button:RegisterForClicks("LeftButtonUp")

    local highlight = button:CreateTexture(nil, "HIGHLIGHT")
    highlight:SetSize(TAB_WIDTH, tabHeight)
    highlight:SetPoint("TOPLEFT", button, "TOPLEFT")
    if AppearanceMod.IsModern() then
        local accent = ThemeMod.Accent()
        highlight:SetColorTexture(accent[1], accent[2], accent[3], 0.12)
    else
        local hoverColor = ThemeMod.Hover()
        highlight:SetColorTexture(hoverColor[1], hoverColor[2], hoverColor[3], hoverColor[4])
    end
    -- Exposed so the full-width layout pass (after the last tab is added)
    -- can resize the highlight with the button.
    button.highlight = highlight

    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(20, 20)
    icon:SetPoint("LEFT", button, "LEFT", 10, 0)
    if iconSpec.Texture then
        icon:SetTexture(iconSpec.Texture)
    elseif iconSpec.Atlas then
        icon:SetAtlas(ConstantsMod.MinimapIcons[UtilMod.Faction()] or ConstantsMod.MinimapIcons.Alliance)
    end

    local text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("LEFT", button, "LEFT", 36, 0)
    text:SetJustifyH("LEFT")
    text:SetText(label)
    if AppearanceMod.IsModern() then
        local primary = ThemeMod.TextPrimary()
        text:SetTextColor(primary[1], primary[2], primary[3])
    end
    -- The label rides on the button so tests (and any future reader)
    -- can pin the visible tab text without touching the FontString; the
    -- FontString itself anchors the My Portals pending counter.
    button.label = label
    button.labelText = text

    local selectedBar = button:CreateTexture(nil, "ARTWORK")
    selectedBar:SetSize(TAB_WIDTH, 2)
    selectedBar:SetPoint("BOTTOMLEFT", button, "BOTTOMLEFT")
    if AppearanceMod.IsModern() then
        local accent = ThemeMod.Accent()
        selectedBar:SetColorTexture(accent[1], accent[2], accent[3], 1)
    else
        -- Index the gold components explicitly: an unpack(GoldColor) in a non-tail
        -- position truncates to one value, which would hand SetColorTexture only
        -- (gold[1], 1) and crash the window open on the client.
        selectedBar:SetColorTexture(ThemeMod.Gold()[1], ThemeMod.Gold()[2], ThemeMod.Gold()[3], 1)
    end
    selectedBar:Hide()

    button:SetScript("OnClick", SafeClick(function() UI:SelectTab(id) end))
    SetControlTooltip(button, "Show the " .. label .. " tab.")
    return button, selectedBar
end

-- The minimap button mirrors the same online state as this frame. It is
-- registered by UI/MinimapButton.lua and refreshed from Refresh() below.
function UI:SetMinimapButton(button)
    self.minimapButton = button
    if button and type(button.Refresh) == "function" then button:Refresh() end
end

-- ESC closes this window: the client hides shown frames named in
-- UISpecialFrames before opening the game menu. Registration is by
-- name and idempotent; a hidden entry is harmless because the client
-- only hides frames that are shown.
local function RegisterForEscapeClose(frame)
    if type(UISpecialFrames) ~= "table" then return end
    local name = frame:GetName()
    if not name then return end
    for _, entry in ipairs(UISpecialFrames) do
        if entry == name then return end
    end
    UISpecialFrames[#UISpecialFrames + 1] = name
end

-- Show the given tab and hide the others. Combat lockdown blocks the switch
-- silently, exactly like the close button.
function UI:SelectTab(id)
    local tab = self.tabs and self.tabs[id]
    if not tab then return end
    if not UtilMod.CanMutateUI() then return end
    self.activeTab = id
    -- An open menu is parented outside the tab, so hiding its tab
    -- would leave it floating; close it on every tab switch.
    if WidgetsMod.CloseOpenDropdown then WidgetsMod.CloseOpenDropdown() end
    for tabId, entry in pairs(self.tabs) do
        local active = (tabId == id)
        entry.content:SetShown(active)
        if entry.selectedBar then entry.selectedBar:SetShown(active) end
    end
    self:Refresh()
end

-- Rebuild the whole window so build-time colors (header gold, panel
-- fills, divider tints) re-read the theme tokens: a Refresh alone
-- cannot repaint colors baked in at build time, which is why a theme
-- switch used to look dead until a /reload. The active tab is
-- preserved; under lockdown the rebuild defers to combat end.
function UI:Rebuild()
    local active = self.activeTab
    local function rebuild()
        if self.frame then self.frame:Hide() end
        self.frame = nil
        self:Show()
        if active and active ~= "find" and self.tabs and self.tabs[active] then
            self:SelectTab(active)
        end
    end
    if UtilMod.CanMutateUI() then rebuild() else UtilMod.AfterCombat("rebuild", rebuild) end
end

-- Gold "(N)" counter beside the My Portals tab label: the number of
-- pending incoming requests. Updated on every refresh; the only hint that a
-- Mage has work to do, since the window always opens on Find.
function UI:RefreshBadge()
    local tab = self.tabs and self.tabs.portals
    if not tab or not tab.countLabel then return end
    local count = #ServicesMod.PendingIncoming()
    if count > 0 then
        tab.countLabel:SetText("(" .. count .. ")")
        tab.countLabel:Show()
    else
        tab.countLabel:Hide()
    end
end

-- The tab dispatch: the display name for diagnostics plus the refresh method
-- each tab file owns. : Refresh() runs the tab counter and the tab refresh
-- under separate pcalls, so one widget's failure can never abort the panel or
-- surface from the control the user happened to click; the diagnostic names
-- the tab that failed.
local TAB_REFRESH = {
    find = { name = "Find a Portal", method = "RefreshFind" },
    portals = { name = "My Portals", method = "RefreshPortals" },
    favorites = { name = "Favorites", method = "RefreshFavorites" },
    stats = { name = "Statistics", method = "RefreshStats" },
    settings = { name = "Settings", method = "RefreshSettings" },
}

-- Coalesced refresh entry for burst sources (channel events, packet
-- handlers, the maintenance ticker): at most one flush per 0.2s window,
-- however many requests arrive. Direct UI:Refresh() calls from user
-- actions and Services mutators stay synchronous; RequestRefresh is
-- the storm-proof front door, and the deferred flush keeps the
-- every-built-tab semantics of Refresh().
function UI:RequestRefresh()
    if self.refreshScheduled then return end
    self.refreshScheduled = true
    local ok = UtilMod.After(0.2, function()
        self.refreshScheduled = false
        self:Refresh()
    end, "refresh")
    if not ok then
        self.refreshScheduled = false
        self:Refresh()
    end
end

function UI:Refresh()
    if self.refreshing then return end
    -- Refresh the minimap button before the frame-shown early return: every
    -- Services mutator calls Refresh() directly, so this is the single update
    -- chokepoint, and the icon must stay accurate while the frame is hidden.
    -- pcall so one widget's failure can never abort the whole panel again: a
    -- SetVertexColor error once took the location label down with it.
    if self.minimapButton and type(self.minimapButton.Refresh) == "function" then
        pcall(self.minimapButton.Refresh, self.minimapButton)
    end
    if not self.frame or not self.frame:IsShown() then return end
    -- Tab refreshes create rows and re-anchor frames (Find, Stats), which
    -- are structural mutations. In combat lockdown defer the whole pass
    -- to PLAYER_REGEN_ENABLED; the after-combat queue collapses a burst
    -- into one deferred refresh. Text-only updates wait with it: the
    -- coalesced flush is the only position both the AGENTS lockdown rule
    -- and the measured-behaviour reference support.
    if not UtilMod.CanMutateUI() then
        UtilMod.AfterCombat("ui-refresh", function() self:Refresh() end)
        return
    end
    self.refreshing = true

    local ok, err = pcall(self.RefreshBadge, self)
    if not ok then
        UtilMod.Print("Muber's tab counter refresh failed: " .. tostring(err))
    end
    -- Refresh EVERY built tab, not just the active one: a mutator event (or
    -- a seed script's trailing Refresh) must leave every tab current, so a
    -- data change is visible from whichever tab the user happens to be on
    -- instead of waiting for a tab switch. Iterate tabOrder, the list of
    -- tabs actually built (the My Portals tab exists for Mages only), so a
    -- tab that was never built is never refreshed. The per-tab pcall keeps
    -- one widget's failure from aborting the others.
    for _, id in ipairs(self.tabOrder or {}) do
        local tab = TAB_REFRESH[id]
        if tab then
            ok, err = pcall(self[tab.method], self)
            if not ok then
                UtilMod.Print("Muber's " .. tab.name .. " tab refresh failed: " .. tostring(err))
            end
        end
    end
    self.refreshing = false
end

-- ---------------------------------------------------------------------------

-- Each build takes a fresh frame name: the client returns the existing
-- frame for a reused name, so a rebuild (theme switch) must name its
-- frame uniquely or the new tab content would layer on the old window.
local frameCounter = 0

-- Recolor the window frame's own art per theme: the template's named
-- textures (rock Bg, marble InsetBg, title band and every border
-- piece) take SetVertexColor, which multiplies the shipped textures.
-- Classic tints are white, so the default look is unchanged; a theme
-- pick rebuilds the window, so this runs on the fresh frame.
local function TintWindow(frame)
    local function tint(keys, color)
        for _, key in ipairs(keys) do
            local tex = frame[key]
            if tex and type(tex.SetVertexColor) == "function" then
                tex:SetVertexColor(color[1], color[2], color[3])
            end
        end
    end
    tint({ "Bg", "TitleBg", "TopTileStreaks" }, ThemeMod.WindowTint())
    tint({ "InsetBg" }, ThemeMod.InsetTint())
    tint({
        "TopLeftCorner", "TopRightCorner", "TopBorder",
        "BotLeftCorner", "BotRightCorner", "BottomBorder",
        "LeftBorder", "RightBorder",
        "InsetBorderTopLeft", "InsetBorderTopRight",
        "InsetBorderBottomLeft", "InsetBorderBottomRight",
        "InsetBorderTop", "InsetBorderBottom",
        "InsetBorderLeft", "InsetBorderRight",
    }, ThemeMod.BorderTint())
end

function UI:Show()
    -- Opening builds and shows frames, which lockdown blocks: defer it
    -- to combat end and say so, instead of failing silently.
    if not UtilMod.CanMutateUI() then
        UtilMod.Print("Muber will open when combat ends.")
        UtilMod.AfterCombat("show", function() self:Show() end)
        return
    end
    if not self.frame then
        frameCounter = frameCounter + 1
        -- Geometry for this build: Modern moves the content frame and
        -- tab row; Classic keeps the locals above.
        local modern = AppearanceMod.IsModern()
        local geo = LayoutMod.CurrentGeometry()
        local contentLeft, contentTop = geo.ContentLeft, geo.ContentTop
        local contentWidth, contentHeight = geo.ContentWidth, geo.ContentHeight
        local tabHeight, tabTop = geo.TabRowHeight, (modern and -56 or TAB_TOP)
        local frame
        if modern then
            -- Plain frame, no Blizzard template: an opaque Surface fill,
            -- a SurfaceBar header bar with a 1px Border foot, and the
            -- flat status pill and x button built below.
            frame = CreateFrame("Frame", "MuberMainFrame" .. frameCounter, UIParent)
        else
            frame = CreateFrame("Frame", "MuberMainFrame" .. frameCounter, UIParent, "BasicFrameTemplateWithInset")
            -- The template inherits the default MEDIUM
            -- strata, so other addons' frames covered the panel. DIALOG sits
            -- above addon frames and their own raised strata, matching the
            -- Blizzard popup layer the window should not hide under.
            TintWindow(frame)
        end
        frame:SetFrameStrata("DIALOG")
        frame:SetSize(FRAME_WIDTH, FRAME_HEIGHT)
        if modern then
            local surface = ThemeMod.Surface()
            local surfaceFill = frame:CreateTexture(nil, "BACKGROUND")
            surfaceFill:SetSize(FRAME_WIDTH, FRAME_HEIGHT)
            surfaceFill:SetPoint("TOPLEFT", frame, "TOPLEFT")
            surfaceFill:SetColorTexture(surface[1], surface[2], surface[3], 1)
            self.surfaceFill = surfaceFill
            local bar = ThemeMod.SurfaceBar()
            local headerBar = frame:CreateTexture(nil, "BACKGROUND")
            headerBar:SetSize(FRAME_WIDTH, 52)
            headerBar:SetPoint("TOPLEFT", frame, "TOPLEFT")
            headerBar:SetColorTexture(bar[1], bar[2], bar[3], 1)
            self.modernHeaderBar = headerBar
        end
        -- Drop shadow: a full-size black texture offset 2px down-right.
        -- Only the overhang peeks out past the frame art, the only shadow
        -- technique that works with plain textures. Theme-independent.
        local shadow = frame:CreateTexture(nil, "BACKGROUND")
        shadow:SetSize(FRAME_WIDTH, FRAME_HEIGHT)
        shadow:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
        shadow:SetColorTexture(0, 0, 0, 0.35)
        shadow:Show()
        self.shadowTex = shadow
        -- Rune motif behind the tab content, from the bundled star
        -- texture. The theme owns its tint, and the layer stays ARTWORK
        -- (a BACKGROUND child draws under the template's InsetBg art).
        -- Built and themed but hidden: the motif is not wanted on the
        -- window for now, yet the build and theme tokens stay in place
        -- so it can be drawn again without new plumbing. Show() here
        -- re-enables it.
        if modern then
            self.runeTex = nil
        else
            local runeSize = math.floor(FRAME_WIDTH * 0.5)
            local rune = frame:CreateTexture(nil, "ARTWORK")
            rune:SetSize(runeSize, runeSize)
            rune:SetPoint("CENTER", frame, "CENTER")
            rune:SetTexture(ConstantsMod.StarIcon)
            local runeColor = ThemeMod.Rune()
            if type(rune.SetVertexColor) == "function" then
                rune:SetVertexColor(runeColor[1], runeColor[2], runeColor[3])
            end
            rune:SetAlpha(runeColor[4])
            rune:Hide()
            self.runeTex = rune
        end
        frame:SetPoint("CENTER")
        frame:SetMovable(true)
        frame:EnableMouse(true)
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", SafeClick(function(self) self:StartMoving() end))
        frame:SetScript("OnDragStop", SafeClick(function(self) self:StopMovingOrSizing() end))

        -- One title placement for both appearances: TOPLEFT at x 46,
        -- leaving 16px + 24px swirl + 6px gap on the left. (A TOPLEFT
        -- at x 16 pushed the swirl off the left edge of the window in
        -- Modern.) Modern vertically centers the title in the 52px
        -- header bar (midpoint -26: 24px font box at y -19); Classic
        -- keeps the template header band at -5.
        local title = frame:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
        title:SetPoint("TOPLEFT", frame, "TOPLEFT", 46, modern and -19 or -5)
        if modern then
            local primary = ThemeMod.TextPrimary()
            title:SetTextColor(primary[1], primary[2], primary[3])
        end
        title:SetText("Muber - Mage Uber")
        self.titleText = title
        -- The dungeon swirl in front of the title: the same atlas the TOC
        -- names as the addon-list IconAtlas. Its right edge anchors to the
        -- title's left edge with a 0 y offset, so its vertical centre rides
        -- the title's centre whatever the font metrics are. The SetAtlas
        -- call is guarded: clients without Texture:SetAtlas draw
        -- nothing instead of erroring the window build.
        local headerIcon = frame:CreateTexture(nil, "OVERLAY")
        headerIcon:SetSize(24, 24)
        headerIcon:SetPoint("RIGHT", title, "LEFT", -6, 0)
        if headerIcon.SetAtlas then
            pcall(headerIcon.SetAtlas, headerIcon, ConstantsMod.HeaderIcon, false)
        end
        headerIcon:Show()
        self.headerIcon = headerIcon
        -- Status bubble: the single connection indicator for both
        -- appearances, top right, with the presence dot inside it.
        -- RefreshFind repaints the dot and the text from the channel
        -- state. The Connect/Disconnect toggle chains left of it, in
        -- the header, so it is one click away from every tab.
        -- Modern gets the raised, bordered bubble on the 52px header
        -- bar; Classic keeps the template's 24px title band, so its
        -- bubble is borderless (dot + text only) and 22 tall at -1,
        -- fitting the band instead of spilling into the inset.
        local pillHeight, pillY = modern and 28 or 22, modern and -12 or -1
        local pill = CreateFrame("Frame", nil, frame)
        pill:SetSize(176, pillHeight)
        pill:SetPoint("TOPLEFT", frame, "TOPLEFT", 1040, pillY)
        if modern then
            local raised = ThemeMod.SurfaceRaised()
            local pillFill = pill:CreateTexture(nil, "BACKGROUND")
            pillFill:SetSize(176, pillHeight)
            pillFill:SetPoint("TOPLEFT", pill, "TOPLEFT")
            pillFill:SetColorTexture(raised[1], raised[2], raised[3], 1)
            self.statusPillFill = pillFill
            local edge = ThemeMod.Border()
            local function pillStrip(w, h, point, x, y)
                local tex = pill:CreateTexture(nil, "BORDER")
                tex:SetSize(w, h)
                tex:SetPoint(point, pill, point, x, y)
                tex:SetColorTexture(edge[1], edge[2], edge[3], 1)
                return tex
            end
            self.statusPillStrips = {
                pillStrip(176, 1, "TOPLEFT", 0, 0),
                pillStrip(176, 1, "BOTTOMLEFT", 0, 0),
                pillStrip(1, pillHeight, "TOPLEFT", 0, 0),
                pillStrip(1, pillHeight, "TOPRIGHT", 0, 0),
            }
        end
        local statusDot = pill:CreateTexture(nil, "ARTWORK")
        statusDot:SetSize(12, 12)
        statusDot:SetPoint("LEFT", pill, "LEFT", 6, 0)
        self.statusDot = statusDot
        local pillText = pill:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        pillText:SetPoint("LEFT", statusDot, "RIGHT", 6, 0)
        pillText:SetWidth(146)
        pillText:SetJustifyH("LEFT")
        local pillTextColor = modern and ThemeMod.TextPrimary() or { 1, 1, 1 }
        pillText:SetTextColor(pillTextColor[1], pillTextColor[2], pillTextColor[3])
        pillText:SetText("Disconnected")
        self.statusPill = pill
        self.statusPillText = pillText
        -- The Connect/Disconnect toggle lives in Settings (Network
        -- section) in both appearances; the header bubble is the
        -- read-only status mirror only.
        if modern then
            -- Flat x close button, built through the same flat factory.
            self.closeButton = WidgetsMod.CreateButton(frame, "x", 1224, -12, 28, 28, function()
                -- Closing hides a plain non-secure frame, which is not a
                -- protected call: allowed even in combat lockdown.
                frame:Hide()
            end, "Close the Muber window.")
        end

        -- The BasicFrameTemplateWithInset family ships its
        -- own CloseButton (UIPanelCloseButtonDefaultAnchors: RedButton-Exit
        -- art, sized and TOPRIGHT-anchored by its own OnLoad mixin, see
        -- Blizzard_SharedXML/SharedUIPanelTemplates.lua). The addon wires the
        -- template's button: OnClick is replaced with the combat-gated hide -
        -- the template default calls HideUIPanel, which Muber's plain frame
        -- is not registered with and which carries no lockdown gate - and the
        -- which carries no lockdown gate - and the template's own anchors
        -- and art stay as the template placed them. The guard keeps this safe
        -- on clients whose template never defines a CloseButton.
        if not modern then
            local closeButton = frame.CloseButton
            if closeButton then
                closeButton:SetScript("OnClick", SafeClick(function()
                    -- Closing hides a plain non-secure frame, which is not
                    -- a protected call: allowed even in combat lockdown.
                    frame:Hide()
                end))
                SetControlTooltip(closeButton, "Close the Muber window.")
            end
            self.closeButton = closeButton
        end

        -- Tab shell. One content frame per tab, built below the tab
        -- strip; the My Portals tab exists for Mages only (class cannot
        -- change during a session, so this stays a build-time branch).
        self.tabs = {}
        self.tabOrder = {}
        self.activeTab = "find"
        local tabIcons = ConstantsMod.TabIcons
        local function AddTab(id, label, iconSpec)
            local x = contentLeft + #self.tabOrder * (TAB_WIDTH + TAB_GAP)
            local button, selectedBar = CreateTabButton(frame, id, label, iconSpec, x, tabHeight, tabTop)
            local content = CreateFrame("Frame", nil, frame)
            content:SetSize(contentWidth, contentHeight)
            content:SetPoint("TOPLEFT", frame, "TOPLEFT", contentLeft, contentTop)
            content:Hide()
            self.tabs[id] = { button = button, content = content, selectedBar = selectedBar }
            self.tabOrder[#self.tabOrder + 1] = id
            return content
        end

        -- ----- Find a Portal tab -----
        -- Built in UI/FindTab.lua: the driver list, the destination filter,
        -- the request panel and the rate row. -----
        self:BuildFindTab(AddTab)

        -- ----- My Portals tab (Mages only) -----
        -- Built in UI/PortalsTab.lua; the Mage branch stays a build-time
        -- branch there (class cannot change during a session). -----
        self:BuildPortalsTab(AddTab)

        -- ----- Favorites tab (everyone: riders favorite drivers, and a
        -- mage may favorite other drivers too). Built in
        -- UI/FavoritesTab.lua; local-only, the list never rides the wire.
        -- moved it after My Portals, so the strip reads find,
        -- portals, favorites, stats, settings. -----
        self:BuildFavoritesTab(AddTab)

        -- ----- Statistics tab -----
        -- Built in UI/StatsTab.lua: the driver and rider counter rows. -----
        self:BuildStatsTab(AddTab)

        -- ----- Settings tab -----
        -- Built in UI/SettingsTab.lua: the status lines, the settings
        -- switches and the self-test and help buttons. -----
        self:BuildSettingsTab(AddTab)

        -- Full-width tab strip: every tab shares the content width
        -- evenly, so the strip always spans CONTENT_WIDTH whether there are
        -- four tabs (non-mage: Find, Favorites, Statistics, Settings) or five
        -- (mage adds My Portals). The count is only final after the last
        -- AddTab, so this runs once here: each button is resized and
        -- repositioned to an equal share, left-aligned from CONTENT_LEFT.
        -- ClearAllPoints first because the button was provisionally anchored
        -- in CreateTabButton; a plain Button carries no template anchors, so
        -- clearing drops nothing needed. The icon, label and selection bar
        -- anchor to the button itself and follow automatically; only the
        -- button's own frame-relative anchor and the two full-width textures
        -- (highlight, selection bar) are set here.
        do
            local count = #self.tabOrder
            if count > 0 then
                local tabWidth = math.floor((contentWidth - (count - 1) * TAB_GAP) / count)
                for index, id in ipairs(self.tabOrder) do
                    local entry = self.tabs[id]
                    local x = contentLeft + (index - 1) * (tabWidth + TAB_GAP)
                    entry.button:ClearAllPoints()
                    entry.button:SetPoint("TOPLEFT", frame, "TOPLEFT", x, tabTop)
                    entry.button:SetSize(tabWidth, tabHeight)
                    entry.button.highlight:SetSize(tabWidth, tabHeight)
                    entry.selectedBar:SetSize(tabWidth, 2)
                end
            end
        end

        self.frame = frame
    end

    RegisterForEscapeClose(self.frame)
    self.frame:Show()
    -- The window always opens on Find: the last
    -- tab is not remembered and pending requests do not switch a Mage to
    -- My Portals; the tab counter is the only hint. Under lockdown the tab switch
    -- is skipped silently and only the text refresh runs.
    if UtilMod.CanMutateUI() then
        self:SelectTab("find")
    else
        self:Refresh()
    end
end