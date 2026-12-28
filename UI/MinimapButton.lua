-- Minimap button: a toggle for the main window. Created on PLAYER_LOGIN and
-- draggable; the position is a per-character angle in degrees around the
-- minimap edge (0 = east, 90 = up), saved in MuberDB.minimap. Muber always
-- draws and drags its own button and never depends on LibStub/LibDBIcon or any
-- other addon (hard rule 3: dependency-free); the FDJ background/icon/ring
-- composition, the LibDBIcon-style press shrink, glow and placement recipes
-- below mirror the shipped addons by reference only, nothing is loaded.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local MinimapButton = NS.Module("UI.MinimapButton", { "Core.Constants", "Core.Util", "UI.MainFrame" })
NS.MinimapButton = MinimapButton
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local UIMod = NS.Mod("UI.MainFrame")

local layout = ConstantsMod.MinimapLayout

local function ToggleWindow()
    -- Closing hides a plain non-secure frame, which is not a protected
    -- call: allowed even in combat lockdown. Opening goes through
    -- UI:Show, which defers (with a chat line) while locked.
    local frame = UIMod.frame
    if frame and frame:IsShown() then
        frame:Hide()
    else
        UIMod:Show()
    end
end

local function ShowTooltip(button)
    if not GameTooltip then return end
    GameTooltip:SetOwner(button, "ANCHOR_LEFT")
    GameTooltip:SetText("Muber - Mage Uber", 1, 1, 1, 1, true)
    GameTooltip:AddLine(MuberDB and MuberDB.online and "Offering portals - click to open." or "Not offering - click to open.", 0.8, 0.8, 0.8, 1)
    local pending, accepted = 0, 0
    for _, request in ipairs(MuberDB and MuberDB.outgoing or {}) do
        if request.status == "Pending" or request.status == "Queued" then
            pending = pending + 1
        elseif request.status == "Accepted" then
            accepted = accepted + 1
        end
    end
    if pending > 0 then GameTooltip:AddLine(pending .. " pending", 1, 0.82, 0, 1) end
    if accepted > 0 then GameTooltip:AddLine(accepted .. " accepted", 0.4, 1, 0.4, 1) end
    GameTooltip:Show()
end

-- The icon stays 100% visible; the "not offering" alpha dimming is
-- removed and the online state stays communicated by the tooltip and
-- the frame's status line. The response badge mirrors the outgoing
-- lifecycle: an amber clock while a request waits (Pending or
-- Queued), a green checkmark while a ride is Accepted, and nothing
-- once the record leaves those states (Declined, Cancelled, Expired,
-- or Completed). Both badges draw at their badge size, never at
-- either atlas's natural size, which would cover the button and
-- leak past the ring; the checkmark anchors 2px left of center
-- for optical centering, the clock stays centered. The state is derived from MuberDB.outgoing on every
-- Refresh, so a completion or cancel clears the badge with no extra
-- bookkeeping. Refresh runs from UI:Refresh before its lockdown
-- deferral, so the badge mutation gates on CanMutateUI and defers
-- while locked.
function MinimapButton:Refresh()
    local badge = self.badge
    if not badge then return end
    local pending, accepted = false, false
    for _, request in ipairs(MuberDB and MuberDB.outgoing or {}) do
        if request.status == "Pending" or request.status == "Queued" then
            pending = true
        elseif request.status == "Accepted" then
            accepted = true
        end
    end
    local state = accepted and "accepted" or (pending and "pending" or nil)
    if state == self.badgeState and (state == nil) == (not badge:IsShown()) then return end
    if not UtilMod.CanMutateUI() then
        UtilMod.AfterCombat("minimap-badge", function() MinimapButton:Refresh() end)
        return
    end
    self.badgeState = state
    if not state then
        badge:Hide()
        return
    end
    local layout = ConstantsMod.MinimapLayout
    -- Size first, then the atlas without useAtlasSize so the size
    -- stays put; either atlas's natural size would cover the button.
    local size = state == "accepted" and layout.AcceptedBadgeSize or layout.BadgeSize
    if type(badge.SetSize) == "function" then
        badge:SetSize(size, size)
    end
    -- The checkmark anchors 2px left of center; the pending clock
    -- stays centered. Re-anchor on every state change, since the
    -- size above does not move the anchor.
    if type(badge.SetPoint) == "function" and self.button then
        badge:ClearAllPoints()
        badge:SetPoint("CENTER", self.button, "CENTER",
            state == "accepted" and (layout.AcceptedBadgeXOffset or 0) or 0, 0)
    end
    if state == "accepted" then
        if type(badge.SetAtlas) == "function" then
            badge:SetAtlas(layout.AcceptedAtlas, false)
        end
        if type(badge.SetVertexColor) == "function" then
            badge:SetVertexColor(0.4, 1, 0.4, 1)
        end
    else
        if type(badge.SetAtlas) == "function" then
            badge:SetAtlas(layout.PendingAtlas, false)
        end
        if type(badge.SetVertexColor) == "function" then
            badge:SetVertexColor(1, 0.82, 0, 1)
        end
    end
    badge:Show()
end

-- The saved angle in degrees, normalized into [0, 360). Corrupt or missing
-- values fall back to the default.
function MinimapButton:SavedAngle()
    local db = MuberDB and MuberDB.minimap
    local angle = db and UtilMod.Num(db.minimapPos, 0, 360)
    return angle and (angle % 360) or layout.DefaultAngle
end

-- The press shrink, LibDBIcon-1.0's held-button behavior (its
-- UpdateCoord draws an inset coord region at idle and the raw region while
-- held, so the held icon renders slightly smaller). Muber's icon is drawn
-- with SetTexture, which fills the texture with the whole image and
-- leaves no room to zoom back out, so the same visible effect comes from the
-- texture size: layout.IconSize at idle, layout.PressedIconSize while held.
-- Texture:SetSize is a region operation, not a protected frame operation
-- (the protected list is SetPoint/SetOwner/SetParent/EnableMouse/
-- RegisterForDrag and secure-frame Show/Hide), so this runs ungated, like
-- LibDBIcon's own OnMouseDown/OnMouseUp handlers.
function MinimapButton:SetPressed(pressed)
    self.pressed = pressed and true or false
    local icon = self.icon
    if not icon or type(icon.SetSize) ~= "function" then return end
    local size = self.pressed and layout.PressedIconSize or layout.IconSize
    icon:SetSize(size, size)
end

-- Place the button at an angle around the minimap edge. Mirrors
-- LibDBIcon-1.0's own placement: CENTER to CENTER with cos/sin offsets and a
-- small radius beyond the frame edge. ClearAllPoints first so repeated drag
-- updates replace the anchor instead of stacking new ones. SetPoint and
-- ClearAllPoints are lockdown-sensitive, so callers gate with
-- Util.CanMutateUI() (rule 6); the DB write is never gated.
function MinimapButton:ApplyPosition(angle, button)
    button = button or self.button
    if not button or type(Minimap) ~= "table" then return end
    local mw = (type(Minimap.GetWidth) == "function" and Minimap:GetWidth()) or 0
    local mh = (type(Minimap.GetHeight) == "function" and Minimap:GetHeight()) or 0
    local rad = math.rad(angle or self:SavedAngle())
    local w = mw / 2 + layout.Radius
    local h = mh / 2 + layout.Radius
    button:ClearAllPoints()
    button:SetPoint("CENTER", Minimap, "CENTER", math.cos(rad) * w, math.sin(rad) * h)
end

-- Cursor angle in degrees around the minimap center, LibDBIcon's drag math:
-- the cursor position over the minimap's effective scale, atan2 against the
-- minimap center, y up. Returns nil when any required API is missing (rule 5:
-- never assume an API exists).
function MinimapButton:CursorAngle()
    if type(GetCursorPosition) ~= "function" then return nil end
    if type(Minimap) ~= "table" then return nil end
    if type(Minimap.GetCenter) ~= "function" or type(Minimap.GetEffectiveScale) ~= "function" then return nil end
    local mx, my = Minimap:GetCenter()
    local px, py = GetCursorPosition()
    if type(mx) ~= "number" or type(px) ~= "number" then return nil end
    local scale = Minimap:GetEffectiveScale()
    if type(scale) ~= "number" or scale <= 0 then scale = 1 end
    px, py = px / scale, py / scale
    return math.deg(math.atan2(py - my, px - mx)) % 360
end

-- Save the cursor angle into the DB (always allowed, even under lockdown) and
-- return it, or nil when the angle cannot be computed.
local function SaveCursorAngle()
    local angle = MinimapButton:CursorAngle()
    if angle and MuberDB and MuberDB.minimap then
        MuberDB.minimap.minimapPos = angle
    end
    return angle
end

-- Restore the default angle (the /muber minimap reset command): the DB is
-- written first, then the own button is re-anchored (gated on CanMutateUI
-- because SetPoint is lockdown-sensitive, rule 6).
function MinimapButton:ResetPosition()
    if MuberDB and MuberDB.minimap then
        MuberDB.minimap.minimapPos = layout.DefaultAngle
    end
    if self.button and UtilMod.CanMutateUI() then
        self:ApplyPosition(layout.DefaultAngle)
    end
end

-- the Show Minimap Button switch. Creates the button when the
-- switch is on (the login refresh and the Settings-tab toggle both call
-- this), hides it when off. The button frame is not combat-protected, but
-- the mutation still goes through the shared lockdown gate like every
-- other UI change here. Hiding never destroys the frame: the saved drag
-- angle survives, and showing again restores the button as it was.
function MinimapButton:UpdateVisibility()
    local settings = MuberDB and MuberDB.settings
    local show = not settings or settings.showMinimap ~= false
    if not show then
        if self.button and UtilMod.CanMutateUI() then self.button:Hide() end
        return
    end
    if not self.button and UtilMod.CanMutateUI() then self:Ensure() end
    if self.button and UtilMod.CanMutateUI() then self.button:Show() end
end

function MinimapButton:Ensure()
    if self.button then return self.button end
    -- The Minimap global only exists in-game; never assume it.
    if type(Minimap) ~= "table" then return nil end

    -- Button-manager addons (e.g.
    -- MinimapButtonButton) only list minimap buttons whose frame has a name;
    -- an unnamed frame is invisible to them. The name is a plain string
    -- argument, not a Lua global.
    local button = CreateFrame("Button", "MuberMinimapButton", Minimap)
    -- 31x31, the ForeverDungeonJournal button size; the copied ring
    -- offsets below are tuned for it.
    button:SetSize(31, 31)
    button:RegisterForClicks("LeftButtonUp")
    button:RegisterForDrag("LeftButton")
    button:EnableMouse(true)

    -- LibDBIcon recipe: the MinimapCluster is LOW
    -- strata and MinimapBackdrop draws above the Minimap frame, so a default
    -- button parented to Minimap renders half-covered by the compass ring.
    -- HIGH strata (with the main frame) so addon frames that climbed
    -- cannot cover it; level 8 matches what LibDBIcon-1.0 applies to its own
    -- buttons.
    button:SetFrameStrata("HIGH")
    button:SetFrameLevel(8)

    -- The ForeverDungeonJournal composition, copied from
    -- CreateFallbackMinimap in ForeverDungeonJournal/Core/Journal.lua
    -- (the Forever-native addon): a 20x20 background disc and a 20x20 icon
    -- centered on the button, inside the 54x54 ring below, so the art stays
    -- inside the ring like every other minimap addon on the client.
    local bg = button:CreateTexture(nil, "BACKGROUND")
    bg:SetTexture(136467) -- Interface\Minimap\UI-Minimap-Background
    bg:SetSize(20, 20)
    bg:SetPoint("CENTER", button, "CENTER")

    -- The bundled portal texture (the same file as the header icon),
    -- drawn at the explicit layout size (20px, the FDJ recipe size;
    -- the ring is an OVERLAY, so its stroke clips the glyph's edge,
    -- accepted).
    local icon = button:CreateTexture(nil, "ARTWORK")
    icon:SetSize(layout.IconSize, layout.IconSize)
    -- The ring reads centered and the enlarged glyph
    -- reads good, but the icon mass still sits 1px low inside the hole, so the
    -- icon anchors 1px up (the user retests; 2px is the fallback step).
    icon:SetPoint("CENTER", button, "CENTER", 0, 1)
    icon:SetTexture(ConstantsMod.HeaderIcon)
    self.icon = icon
    self.background = bg

    -- The classic minimap tracking border ring, the
    -- Interface\Minimap\MiniMap-TrackingBorder art (FileDataID 136430), the
    -- ring Blizzard's own UI uses for the queue status frame, world map and
    -- spec rings. The ring art is genuinely off-center in its 64x64 canvas
    -- (measured: visible ring center (21,20) vs canvas center (31.5,31.5));
    -- FDJ's own TOPLEFT(-1, 1) lands the hole 1.2px right of the button
    -- center, and the glyph's mass centroid sits further bottom-left inside
    -- the hole, so the x offset is -2, which centers the hole to within
    -- 0.2px. The ring inherits the button's strata and is not itself
    -- clickable.
    local border = button:CreateTexture("MuberMinimapBorder", "OVERLAY")
    border:SetSize(54, 54)
    border:SetPoint("TOPLEFT", button, "TOPLEFT", -2, 1)
    border:SetTexture(136430)

    -- The response badge: a decorative center indicator, not a
    -- control, so it overlaps the ring and icon by design. Refresh()
    -- swaps it between the pending clock and the accepted checkmark
    -- and hides it when no ride is waiting or accepted.
    local badge = button:CreateTexture(nil, "OVERLAY")
    badge:SetSize(layout.BadgeSize, layout.BadgeSize)
    badge:SetPoint("CENTER", button, "CENTER", 0, 0)
    badge:Hide()
    self.badge = badge
    self.badgeState = nil

    -- The hover glow every minimap-button addon shows, the exact
    -- LibDBIcon-1.0 r57 ResetButtonHighlightTexture call: the 32x32
    -- Interface\Minimap\UI-Minimap-ZoomButton-Highlight art (FileDataID
    -- 136477), centered on the button, shown on mouseover.
    button:SetHighlightTexture(136477)

    -- Position from the saved angle; the button is created outside combat
    -- (PLAYER_LOGIN), like every other frame here.
    self.button = button
    self:ApplyPosition()

    -- Drag: live cursor tracking like LibDBIcon (no StartMoving; the button
    -- stays anchored to the minimap and follows via OnUpdate). The angle is
    -- saved every frame; the re-anchor is gated because SetPoint is
    -- lockdown-sensitive (rule 6). A drag suppresses the click, so dragging
    -- never toggles the window.
    button:SetScript("OnDragStart", function(self)
        self:SetScript("OnUpdate", function(frame)
            local angle = SaveCursorAngle()
            if angle and UtilMod.CanMutateUI() then
                MinimapButton:ApplyPosition(angle, frame)
            end
        end)
    end)
    button:SetScript("OnDragStop", function(self)
        self:SetScript("OnUpdate", nil)
        -- A drag can end off-button, where OnMouseUp never fires: reset the
        -- press shrink here too (LibDBIcon does the same in onDragStop).
        MinimapButton:SetPressed(false)
        local angle = SaveCursorAngle()
        if angle and UtilMod.CanMutateUI() then
            MinimapButton:ApplyPosition(angle, self)
        end
    end)

    button:SetScript("OnEnter", function(self)
        ShowTooltip(self)
    end)
    button:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    button:SetScript("OnClick", function()
        ToggleWindow()
    end)

    -- The LibDBIcon press behavior, its exact handler shape
    -- (OnMouseDown/OnMouseUp flip the state and re-apply the icon). No
    -- RegisterForClicks needed: raw mouse handlers fire on any button.
    button:SetScript("OnMouseDown", function()
        MinimapButton:SetPressed(true)
    end)
    button:SetScript("OnMouseUp", function()
        MinimapButton:SetPressed(false)
    end)

    UIMod:SetMinimapButton(self)
    self:Refresh()
    return button
end