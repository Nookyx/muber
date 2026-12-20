-- Minimap button: a toggle for the main window. Created on PLAYER_LOGIN and
-- draggable; the position is a per-character angle in degrees around the
-- minimap edge (LibDBIcon-1.0 convention: 0 = east, 90 = up), saved in
-- MuberDB.minimap. When LibDBIcon-1.0 is installed the button data is handed
-- to it for grouping with other addons' buttons; otherwise Muber draws and
-- drags its own button. The library is optional: every use is type-guarded
-- (hard rule 3: no dependencies).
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
    -- Toggling the window closed hides a frame, which combat lockdown blocks:
    -- skip silently while locked. Opening mirrors the ungated /muber path.
    local frame = UIMod.frame
    if frame and frame:IsShown() then
        if not UtilMod.CanMutateUI() then return end
        frame:Hide()
    else
        UIMod:Show()
    end
end

local function ShowTooltip(button)
    if not GameTooltip then return end
    GameTooltip:SetOwner(button, "ANCHOR_LEFT")
    GameTooltip:SetText("Muber - Mage portal services", 1, 1, 1, 1, true)
    GameTooltip:AddLine(MuberDB and MuberDB.online and "Offering portals - click to open." or "Not offering - click to open.", 0.8, 0.8, 0.8, 1)
    GameTooltip:Show()
end

-- Beta.5 playtest: the icon is always 100% visible; the "not
-- offering" alpha dimming is removed. The online state stays communicated by
-- the tooltip (ShowTooltip above) and the frame's status line. Refresh()
-- remains as a documented no-op hook: UI:SetMinimapButton and UI:Refresh call
-- it (UI:Refresh pcall-wraps it as a hardening), so the contract and the
-- hardening stay intact for any future refresh behavior.
function MinimapButton:Refresh()
end

-- The saved angle in degrees, normalized into [0, 360). Corrupt or missing
-- values fall back to the default.
function MinimapButton:SavedAngle()
    local db = MuberDB and MuberDB.minimap
    local angle = db and UtilMod.Num(db.minimapPos, 0, 360)
    return angle and (angle % 360) or layout.DefaultAngle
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

-- Restore the default angle (the /muber minimap reset command). Works on both
-- paths: the DB is written first, then the own button is re-anchored, or -
-- when the library owns the button - LibDBIcon repositions it through its
-- public SetButtonToPosition (verified against LibDBIcon-1.0 r56; the method
-- is type-guarded because older copies may not have it).
function MinimapButton:ResetPosition()
    if MuberDB and MuberDB.minimap then
        MuberDB.minimap.minimapPos = layout.DefaultAngle
    end
    if self.library and type(self.library.SetButtonToPosition) == "function" then
        pcall(self.library.SetButtonToPosition, self.library, NS.Name, layout.DefaultAngle)
    end
    if self.button and UtilMod.CanMutateUI() then
        self:ApplyPosition(layout.DefaultAngle)
    end
end

function MinimapButton:Ensure()
    if self.button or self.library then return self.button end
    -- The Minimap global only exists in-game; never assume it.
    if type(Minimap) ~= "table" then return nil end

    -- Optional LibDBIcon-1.0 grouping. Every step is guarded: no LibStub, no
    -- library, or a library that errors all fall through to the own-button
    -- path. The db table handed to the library is MuberDB.minimap itself, so
    -- library drags write straight into SavedVariables. The library applies
    -- its icon with SetTexture, which takes a texture path and not an atlas.
    if type(LibStub) == "function" then
        local ok, lib = pcall(LibStub, "LibDBIcon-1.0", true)
        if ok and type(lib) == "table" and type(lib.Register) == "function" then
            local registered = pcall(lib.Register, lib, NS.Name, {
                icon = ConstantsMod.MinimapButtonIcon,
                OnClick = function() ToggleWindow() end,
                OnEnter = function(button) ShowTooltip(button) end,
                OnLeave = function()
                    if GameTooltip then GameTooltip:Hide() end
                end,
            }, MuberDB and MuberDB.minimap)
            if registered then
                self.library = lib
                UIMod:SetMinimapButton(self)
                return nil
            end
        end
    end

    -- Beta.7 playtest: button-manager addons (e.g.
    -- MinimapButtonButton) only list minimap buttons whose frame has a name;
    -- an unnamed frame is invisible to them. The name is a plain string
    -- argument, not a Lua global.
    local button = CreateFrame("Button", "MuberMinimapButton", Minimap)
    button:SetSize(30, 30)
    button:RegisterForClicks("LeftButtonUp")
    button:RegisterForDrag("LeftButton")
    button:EnableMouse(true)

    -- Beta.5 playtest (LibDBIcon recipe): the MinimapCluster is LOW
    -- strata and MinimapBackdrop draws above the Minimap frame, so a default
    -- button parented to Minimap renders half-covered by the compass ring.
    -- MEDIUM strata escapes the cluster entirely; level 8 matches what
    -- LibDBIcon-1.0 applies to its own buttons. The library path above is
    -- deliberately untouched: when LibDBIcon is installed, its recipe governs.
    button:SetFrameStrata("MEDIUM")
    button:SetFrameLevel(8)

    -- Faction-specific portal atlas (32x32 minimap art); fall back to the
    -- Alliance icon for neutral or unknown factions.
    local atlas = ConstantsMod.MinimapIcons[UtilMod.Faction()] or ConstantsMod.MinimapIcons.Alliance
    button:SetNormalAtlas(atlas)

    -- MUB-13: the classic minimap tracking border ring, the 53x53
    -- Interface\Minimap\MiniMap-TrackingBorder art (FileDataID 136430), the
    -- ring Blizzard's own UI uses for the queue status frame, world map and
    -- spec rings. LibDBIcon-1.0 wraps its buttons in the same ring, so the
    -- own-button path now matches it instead of rendering bare art.
    -- TOPLEFT(0,0)-anchored on the button, exactly like LibDBIcon-1.0 r57's
    -- ResetButtonBorder and Blizzard's own ring placements: the 64x64 source
    -- art carries its visible ring up-left of the canvas centre, so a CENTER
    -- anchor pushed the ring ~9px off the icon (MUB-15 playtest). It inherits
    -- the button's strata and is not itself clickable. The library path above
    -- is deliberately untouched.
    local border = button:CreateTexture("MuberMinimapBorder", "OVERLAY")
    border:SetSize(53, 53)
    border:SetPoint("TOPLEFT", button, "TOPLEFT", 0, 0)
    border:SetTexture(136430)

    -- MUB-15: the hover glow every minimap-button addon shows, the exact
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

    UIMod:SetMinimapButton(self)
    self:Refresh()
    return button
end