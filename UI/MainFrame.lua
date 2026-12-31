-- Main MuberX window: the tabbed shell. This file owns the frame, the tab
-- strip and its full-width layout pass, the tab dispatch (SelectTab,
-- Refresh, RefreshBadge) and the minimap wiring. Each tab's build and
-- refresh live in its own file (UI/RequestRideTab.lua, UI/FavoritesTab.lua,
-- UI/OfferRidesTab.lua, UI/StatisticsTab.lua, UI/SettingsTab.lua) with methods on
-- this UI table; the shared widget factories live in UI/Widgets.lua. UI
-- callbacks delegate to Services/Transport; no business logic lives here.

local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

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
local function CreateTabButton(parent, id, label, iconSpec, x, tabHeight, tabTop, shifted)
    tabHeight = tabHeight or TAB_HEIGHT
    tabTop = tabTop or TAB_TOP
    -- Shifted (Classic's first tab only): the portrait disc covers
    -- the button's left edge, so the icon and label move right by
    -- 32px to stay visible outside the circle; the button itself
    -- keeps its full width, and the highlight stays behind the disc.
    local iconOffset, labelOffset = shifted and 42 or 10, shifted and 68 or 36
    local button = CreateFrame("Button", nil, parent)
    -- One above the parent: the window frame is mouse-enabled, so a
    -- tab at the parent's own level loses hit tests to it and can
    -- never be clicked. The portrait disc sits one level higher
    -- still, so it draws over the highlight.
    button:SetFrameLevel(parent:GetFrameLevel() + 1)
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
    icon:SetPoint("LEFT", button, "LEFT", iconOffset, 0)
    if iconSpec.Texture then
        icon:SetTexture(iconSpec.Texture)
    end
    button.icon = icon

    local text = button:CreateFontString(nil, "OVERLAY", "GameFontHighlight")
    text:SetPoint("LEFT", button, "LEFT", labelOffset, 0)
    text:SetJustifyH("LEFT")
    text:SetText(label)
    if AppearanceMod.IsModern() then
        local primary = ThemeMod.TextPrimary()
        text:SetTextColor(primary[1], primary[2], primary[3])
    end
    -- The label rides on the button so tests (and any future reader)
    -- can pin the visible tab text without touching the FontString; the
    -- FontString itself anchors the Offer Rides pending counter.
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
        if active and active ~= "requestRide" and self.tabs and self.tabs[active] then
            self:SelectTab(active)
        end
    end
    if UtilMod.CanMutateUI() then rebuild() else UtilMod.AfterCombat("rebuild", rebuild) end
end

-- Gold "(N)" counter beside the Offer Rides tab label: the number of
-- incoming requests still open, pending plus accepted. Accepted rides
-- still need casting and payment, so both count as work to do.
-- Updated on every refresh; the only hint that a Mage has work to do,
-- since the window always opens on Request a Ride.
function UI:RefreshBadge()
    local tab = self.tabs and self.tabs.offerRides
    if not tab or not tab.countLabel then return end
    local count = #ServicesMod.PendingIncoming() + #ServicesMod.ActiveIncoming()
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
    requestRide = { name = "Request a Ride", method = "RefreshRequestRide" },
    offerRides = { name = "Offer Rides", method = "RefreshOfferRides" },
    favorites = { name = "Favorites", method = "RefreshFavorites" },
    statistics = { name = "Statistics", method = "RefreshStatistics" },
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
    -- Tab refreshes create rows and re-anchor frames (Request a Ride, Statistics), which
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
        UtilMod.Print("MuberX's tab counter refresh failed: " .. tostring(err))
    end
    -- Refresh EVERY built tab, not just the active one: a mutator event (or
    -- a seed script's trailing Refresh) must leave every tab current, so a
    -- data change is visible from whichever tab the user happens to be on
    -- instead of waiting for a tab switch. Iterate tabOrder, the list of
    -- tabs actually built (the Offer Rides tab exists for Mages only), so a
    -- tab that was never built is never refreshed. The per-tab pcall keeps
    -- one widget's failure from aborting the others.
    for _, id in ipairs(self.tabOrder or {}) do
        local tab = TAB_REFRESH[id]
        if tab then
            ok, err = pcall(self[tab.method], self)
            if not ok then
                UtilMod.Print("MuberX's " .. tab.name .. " tab refresh failed: " .. tostring(err))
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

-- The portal portrait frame, on PortraitFrameBaseTemplate's own
-- geometry: a 62px square at TOPLEFT -5, +7, barely hanging over
-- the top-left corner edge, with a mask inset by the template's
-- (2, 0) / (-2, 4) relative anchors. Three layers share that
-- center, drawn ring first, then black, then the portal art, each
-- with its own mask: the black layer covers the ring's interior,
-- leaving a 2px annulus, and the art stays inside the black
-- circle. Masks use CLAMPTOBLACKADDITIVE wrap modes, as every
-- shipped portrait mask does; without them the mask repeats
-- outside its rect and shows edge artifacts. The disc is two
-- levels above its parent, over the Classic tab buttons, so the
-- portrait covers their highlight; the Classic NineSlice sits
-- one level higher still, so the metal portrait border draws
-- over the icon instead of behind it. Classic passes black for
-- a solid disc; Modern passes the flat Border token for a thin
-- ring, with no textured border art.
local function BuildPortalPortrait(frame, ringColor, upLeft)
    local disc = CreateFrame("Frame", nil, frame)
    disc:SetSize(62, 62)
    -- Classic uses the template's -5, +7 barely over the corner.
    -- Modern moves up and left 6px so the mask circle (center on
    -- the disc, radius 29) covers the window's top-left corner
    -- point instead of leaving the square corner showing.
    disc:SetPoint("TOPLEFT", frame, "TOPLEFT", upLeft and -11 or -5, upLeft and 13 or 7)
    disc:SetFrameLevel(frame:GetFrameLevel() + 2)
    local function circleMask(tex)
        local mask = disc:CreateMaskTexture(nil, "BACKGROUND")
        mask:SetPoint("TOPLEFT", tex, "TOPLEFT", 2, 0)
        mask:SetPoint("BOTTOMRIGHT", tex, "BOTTOMRIGHT", -2, 4)
        mask:SetTexture("Interface\\CharacterFrame\\TempPortraitAlphaMask",
            "CLAMPTOBLACKADDITIVE", "CLAMPTOBLACKADDITIVE")
        mask:SetTexCoord(0, 1, 0, 1)
        tex:AddMaskTexture(mask)
    end
    local outer = disc:CreateTexture(nil, "BACKGROUND")
    outer:SetAllPoints(disc)
    outer:SetColorTexture(ringColor[1], ringColor[2], ringColor[3], 1)
    circleMask(outer)
    local inner = disc:CreateTexture(nil, "ARTWORK")
    inner:SetSize(58, 58)
    inner:SetPoint("TOPLEFT", disc, "TOPLEFT", 2, -2)
    inner:SetColorTexture(0, 0, 0, 1)
    circleMask(inner)
    -- OVERLAY, above the black ARTWORK layer, so the art draws
    -- over the black disc and under the Classic NineSlice border.
    local icon = disc:CreateTexture(nil, "OVERLAY")
    icon:SetSize(54, 54)
    icon:SetPoint("TOPLEFT", disc, "TOPLEFT", 4, -4)
    icon:SetTexture(ConstantsMod.HeaderIcon)
    circleMask(icon)
    frame.portraitFrame = disc
    frame.portraitRing = outer
    frame.portraitBg = inner
    frame.portraitIcon = icon
    return disc
end

-- The Classic shell is composed on a plain frame from a selectable
-- background, the portrait-metal NineSlice border and the portal
-- portrait frame. Every piece is a shipped template, shipped
-- NineSlice layout or shipped texture; the tiling backgrounds tile
-- and the flat panel nine-slices, so nothing ever stretches. The
-- border child sits three levels above the parent, above the portrait disc,
-- so the metal edge pieces draw over the icon.
local function BuildClassicSkin(frame)
    local background = AppearanceMod.ClassicBackground()
    if background == "Flat" then
        local panel = CreateFrame("Frame", nil, frame, "FlatPanelBackgroundTemplate")
        -- A child frame defaults above its parent, unlike the
        -- Rock/Marble textures drawn on the frame itself: pin the
        -- panel at the parent's level so the portrait draws over
        -- it, as it does over the tiling fills.
        panel:SetFrameLevel(frame:GetFrameLevel())
        panel:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -20)
        panel:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 3)
        frame.classicFlatPanel = panel
    else
        -- Points, then the tile flags, then the texture, exactly as
        -- Blizzard's own tiling backgrounds do it: the client takes
        -- the tile size when the texture is set, so setting the
        -- flags after SetTexture tiles at 1px and stretches after
        -- the first tile.
        local bg = frame:CreateTexture(nil, "BACKGROUND")
        if background == "Rock" then
            bg:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -21)
            bg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 2)
        else
            bg:SetPoint("TOPLEFT", frame, "TOPLEFT", 2, -2)
            bg:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT", -2, 2)
        end
        bg:SetVertTile(true)
        bg:SetHorizTile(true)
        if background == "Rock" then
            bg:SetTexture("Interface\\FrameGeneral\\UI-Background-Rock", true, true)
        else
            bg:SetTexture("Interface\\FrameGeneral\\UI-Background-Marble", true, true)
        end
        frame.classicBg = bg
    end
    -- The portrait-metal border: the same shipped layout the
    -- profession window uses, applied to a setAllPoints child.
    local slice = CreateFrame("Frame", nil, frame, "NineSlicePanelTemplate")
    slice:SetPoint("TOPLEFT", frame, "TOPLEFT")
    slice:SetPoint("BOTTOMRIGHT", frame, "BOTTOMRIGHT")
    -- Three above the parent, one above the portrait disc (parent
    -- level + 2), so the metal border draws over the icon at any
    -- base level the window itself lands on.
    slice:SetFrameLevel(frame:GetFrameLevel() + 3)
    if NineSliceUtil and type(NineSliceUtil.ApplyLayoutByName) == "function" then
        NineSliceUtil.ApplyLayoutByName(slice, "PortraitFrameTemplate")
    end
    frame.classicNineSlice = slice
    -- The portal portrait frame, shared with Modern: a solid black
    -- disc in Classic, a flat Border ring in Modern.
    BuildPortalPortrait(frame, { 0, 0, 0 })
    -- The composed frame ships no CloseButton; the default-anchored
    -- template button takes the slot the template families used to.
    local close = CreateFrame("Button", nil, frame, "UIPanelCloseButtonDefaultAnchors")
    frame.CloseButton = close
end

-- Recolor the composed Classic skin per theme: background pieces take
-- the window tint and the NineSlice border the border tint, both
-- multiplying the shipped textures. A theme pick rebuilds the window,
-- so this runs on the fresh frame.
local function TintClassicSkin(frame)
    local function tint(tex, color)
        if tex then tex:SetVertexColor(color[1], color[2], color[3]) end
    end
    if frame.classicBg then
        tint(frame.classicBg, ThemeMod.WindowTint())
    elseif frame.classicFlatPanel then
        -- The flat panel is tinted like Blizzard's own
        -- SetBackgroundColor, but with the theme's window tint
        -- multiplied over the template's own PANEL_BACKGROUND_COLOR:
        -- the multiplication keeps the dark shipped base on every
        -- theme (WindowTint is a multiplier everywhere else too),
        -- and the template's alpha survives instead of being forced
        -- to 1. The corners carry atlas art and take a vertex tint;
        -- BottomEdge and TopSection are solid-color pieces and take
        -- a direct color, exactly as the mixin does it.
        local windowTint = ThemeMod.WindowTint()
        local r, g, b = windowTint[1], windowTint[2], windowTint[3]
        local pr, pg, pb, pa = PANEL_BACKGROUND_COLOR:GetRGBA()
        local a = pa
        r, g, b = r * pr, g * pg, b * pb
        for _, key in ipairs({ "BottomLeft", "BottomRight" }) do
            local tex = frame.classicFlatPanel[key]
            if tex then tex:SetVertexColor(r, g, b, a) end
        end
        for _, key in ipairs({ "BottomEdge", "TopSection" }) do
            local tex = frame.classicFlatPanel[key]
            if tex then tex:SetColorTexture(r, g, b, a) end
        end
    end
    if frame.classicNineSlice then
        tint(frame.classicNineSlice, ThemeMod.BorderTint())
    end
end

function UI:Show()
    -- Opening builds and shows frames, which lockdown blocks: defer it
    -- to combat end and say so, instead of failing silently.
    if not UtilMod.CanMutateUI() then
        UtilMod.Print("MuberX will open when combat ends.")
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
            frame = CreateFrame("Frame", "MuberXMainFrame" .. frameCounter, UIParent)
        else
            -- Plain frame: BuildClassicSkin composes the background,
            -- border and portrait from shipped pieces. The frame
            -- inherits the default MEDIUM strata, so other addons'
            -- frames covered the panel; DIALOG below sits above addon
            -- frames and their own raised strata, matching the Blizzard
            -- popup layer the window should not hide under.
            frame = CreateFrame("Frame", "MuberXMainFrame" .. frameCounter, UIParent)
            BuildClassicSkin(frame)
            TintClassicSkin(frame)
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
        frame:SetPoint("CENTER")
        frame:SetMovable(true)
        frame:EnableMouse(true)
        frame:RegisterForDrag("LeftButton")
        frame:SetScript("OnDragStart", SafeClick(function(self) self:StartMoving() end))
        frame:SetScript("OnDragStop", SafeClick(function(self) self:StopMovingOrSizing() end))

        -- Classic header carrier: a zero-area frame one level above
        -- the portrait-metal NineSlice (parent+4, against the disc's
        -- +2 and the NineSlice's +3), mirroring Blizzard's
        -- TitleContainer at 510 above its NineSlice at 500. The
        -- NineSlice TopEdge stretches across the top band, so a
        -- title or bubble parented to the main frame draws under
        -- it; both ride this carrier instead, while keeping their
        -- anchors on the main frame. Modern has no NineSlice and
        -- keeps both as direct children.
        local headerParent = frame
        if not modern then
            local header = CreateFrame("Frame", nil, frame)
            header:SetSize(1, 1)
            header:SetPoint("TOPLEFT", frame, "TOPLEFT")
            header:SetFrameLevel(frame:GetFrameLevel() + 4)
            headerParent = header
        end
        -- Title: GameFontNormal, the PortraitFrameBaseTemplate
        -- title font (NORMAL_FONT_COLOR), on both appearances.
        -- x 72 leaves the 62px portrait frame hanging over the
        -- corner plus a gap on the left. Classic keeps the title
        -- in the top row texture (y -5); Modern centers it on the
        -- portrait frame (midpoint -18: 24px font box at y -6).
        -- Classic builds its portrait frame in BuildClassicSkin;
        -- Modern builds the flat-ring version here, above the
        -- header bar.
        local title = headerParent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
        title:SetPoint("TOPLEFT", frame, "TOPLEFT", 72, modern and -6 or -5)
        if modern then
            BuildPortalPortrait(frame, ThemeMod.Border(), true)
        end
        title:SetText("MuberX - Mage Uber")
        self.titleText = title
        -- Status bubble: the single connection indicator for both
        -- appearances, top right, with the presence dot inside it.
        -- RefreshRequestRide repaints the dot and the text from the channel
        -- state. For mages the text also carries the offering state
        -- ("Connected - Offering"), so the bubble widens to hold the
        -- longest mage line; the right edge stays at 1216 either way,
        -- so the close button position is shared.
        -- Modern gets the raised, bordered bubble on the 52px header
        -- bar; Classic keeps the template's 24px title band, so its
        -- bubble is borderless (dot + text only) and 22 tall at -1,
        -- fitting the band instead of spilling into the inset.
        local isMage = UtilMod.IsMage()
        local pillHeight, pillY = modern and 28 or 22, modern and -12 or -1
        local pillWidth, pillX, pillTextWidth = isMage and 216 or 176, isMage and 1000 or 1040, isMage and 196 or 146
        local pill = CreateFrame("Frame", nil, headerParent)
        pill:SetSize(pillWidth, pillHeight)
        pill:SetPoint("TOPLEFT", frame, "TOPLEFT", pillX, pillY)
        if modern then
            local raised = ThemeMod.SurfaceRaised()
            local pillFill = pill:CreateTexture(nil, "BACKGROUND")
            pillFill:SetSize(pillWidth, pillHeight)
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
                pillStrip(pillWidth, 1, "TOPLEFT", 0, 0),
                pillStrip(pillWidth, 1, "BOTTOMLEFT", 0, 0),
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
        pillText:SetWidth(pillTextWidth)
        pillText:SetJustifyH("LEFT")
        local pillTextColor = modern and ThemeMod.TextPrimary() or { 1, 1, 1 }
        pillText:SetTextColor(pillTextColor[1], pillTextColor[2], pillTextColor[3])
        pillText:SetText("Disconnected")
        self.statusPill = pill
        self.statusPillText = pillText
        -- Rune of Portals count, mages only, immediately left of the
        -- bubble on its vertical centre: the item's own icon, a
        -- "Rune of Portals:" name label and the bag count, right-
        -- aligned as a chain so the block stays put at any count.
        -- The count auto-sizes with its right edge pinned 8px left
        -- of the bubble; the name and icon track the count's left
        -- edge. The icon is 20px, inside the Classic pill height
        -- instead of the 24px the tab rows use, and centred on the
        -- pill by the (pillHeight - 20) / 2 offset. The icon hides
        -- when the item art cannot be resolved; RefreshRequestRide
        -- repaints the count and icon like the bubble itself.
        if isMage then
            local runeNameColor = modern and ThemeMod.TextPrimary() or { 1, 1, 1 }
            local function centreVertically(label)
                label:SetHeight(pillHeight)
                if type(label.SetJustifyV) == "function" then label:SetJustifyV("MIDDLE") end
            end
            local runeCountLabel = headerParent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            runeCountLabel:SetPoint("TOPRIGHT", pill, "TOPLEFT", -8, 0)
            centreVertically(runeCountLabel)
            runeCountLabel:SetText("0")
            runeCountLabel:SetTextColor(runeNameColor[1], runeNameColor[2], runeNameColor[3])
            self.runeCountLabel = runeCountLabel
            local runeNameLabel = headerParent:CreateFontString(nil, "OVERLAY", "GameFontNormal")
            runeNameLabel:SetPoint("TOPRIGHT", runeCountLabel, "TOPLEFT", -6, 0)
            centreVertically(runeNameLabel)
            runeNameLabel:SetText("Rune of Portals:")
            runeNameLabel:SetTextColor(runeNameColor[1], runeNameColor[2], runeNameColor[3])
            self.runeNameLabel = runeNameLabel
            local runeIcon = headerParent:CreateTexture(nil, "ARTWORK")
            runeIcon:SetSize(20, 20)
            runeIcon:SetPoint("TOPRIGHT", runeNameLabel, "TOPLEFT", -4, -(pillHeight - 20) / 2)
            runeIcon:Hide()
            self.runeIcon = runeIcon
        end
        -- The Connect/Disconnect toggle lives in Settings (Network
        -- section) in both appearances; the header bubble is the
        -- read-only status mirror only.
        if modern then
            -- Flat x close button, built through the same flat factory.
            self.closeButton = WidgetsMod.CreateButton(frame, "x", 1224, -12, 28, 28, function()
                -- Closing hides a plain non-secure frame, which is not a
                -- protected call: allowed even in combat lockdown.
                frame:Hide()
            end, "Close the MuberX window")
        end

        -- The composed Classic skin ships its own CloseButton
        -- (UIPanelCloseButtonDefaultAnchors: RedButton-Exit art, sized
        -- and TOPRIGHT-anchored by its own OnLoad mixin). The addon
        -- wires the button: OnClick is replaced with the combat-gated
        -- hide - the template default calls HideUIPanel, which MuberX's
        -- plain frame is not registered with and which carries no
        -- lockdown gate - and the button's own anchors and art stay as
        -- the template placed them. The guard keeps this safe on
        -- clients whose template never defines a CloseButton.
        if not modern then
            local closeButton = frame.CloseButton
            if closeButton then
                closeButton:SetScript("OnClick", SafeClick(function()
                    -- Closing hides a plain non-secure frame, which is not
                    -- a protected call: allowed even in combat lockdown.
                    frame:Hide()
                end))
                SetControlTooltip(closeButton, "Close the MuberX window")
            end
            self.closeButton = closeButton
        end

        -- Tab shell. One content frame per tab, built below the tab
        -- strip; the Offer Rides tab exists for Mages only (class cannot
        -- change during a session, so this stays a build-time branch).
        self.tabs = {}
        self.tabOrder = {}
        self.activeTab = "requestRide"
        local tabIcons = ConstantsMod.TabIcons
        local function AddTab(id, label, iconSpec)
            local x = contentLeft + #self.tabOrder * (TAB_WIDTH + TAB_GAP)
            local button, selectedBar = CreateTabButton(frame, id, label, iconSpec, x, tabHeight, tabTop,
                not modern and #self.tabOrder == 0)
            local content = CreateFrame("Frame", nil, frame)
            content:SetSize(contentWidth, contentHeight)
            content:SetPoint("TOPLEFT", frame, "TOPLEFT", contentLeft, contentTop)
            content:Hide()
            self.tabs[id] = { button = button, content = content, selectedBar = selectedBar }
            self.tabOrder[#self.tabOrder + 1] = id
            return content
        end

        -- ----- Request a Ride tab -----
        -- Built in UI/RequestRideTab.lua: the driver list, the destination filter,
        -- the request panel and the rate row. -----
        self:BuildRequestRideTab(AddTab)

        -- ----- Offer Rides tab (Mages only) -----
        -- Built in UI/OfferRidesTab.lua; the Mage branch stays a build-time
        -- branch there (class cannot change during a session). -----
        self:BuildOfferRidesTab(AddTab)

        -- ----- Favorites tab (everyone: riders favorite drivers, and a
        -- mage may favorite other drivers too). Built in
        -- UI/FavoritesTab.lua; local-only, the list never rides the wire.
        -- moved it after Offer Rides, so the strip reads find,
        -- portals, favorites, stats, settings. -----
        self:BuildFavoritesTab(AddTab)

        -- ----- Statistics tab -----
        -- Built in UI/StatisticsTab.lua: the driver and rider counter rows. -----
        self:BuildStatisticsTab(AddTab)

        -- ----- Settings tab -----
        -- Built in UI/SettingsTab.lua: the status lines, the settings
        -- switches and the self-test and help buttons. -----
        self:BuildSettingsTab(AddTab)

        -- Full-width tab strip: every tab shares the content width
        -- evenly, so the strip always spans CONTENT_WIDTH whether there are
        -- four tabs (non-mage: Request a Ride, Favorites, Statistics, Settings) or five
        -- (mage adds Offer Rides). The count is only final after the last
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
    -- The window always opens on Request a Ride: the last
    -- tab is not remembered and pending requests do not switch a Mage to
    -- Offer Rides; the tab counter is the only hint. Under lockdown the tab switch
    -- is skipped silently and only the text refresh runs.
    if UtilMod.CanMutateUI() then
        self:SelectTab("requestRide")
    else
        self:Refresh()
    end
end