-- Minimap button: a fixed-position toggle for the main window. Created on
-- PLAYER_LOGIN; never dragged, never repositioned, no saved coordinates.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local MinimapButton = NS.Module("UI.MinimapButton", { "Core.Constants", "Core.Util", "UI.MainFrame" })
NS.MinimapButton = MinimapButton
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local UIMod = NS.Mod("UI.MainFrame")

-- Mirrors the frame's online state: full alpha while offering, dimmed
-- otherwise. Alpha dimming is not lockdown-sensitive, so this is ungated.
-- SetAlpha is core frame API on every client; SetVertexColor is not available
-- on Button (SimpleRegionAPI only), which errored in the beta.4 playtest.
function MinimapButton:Refresh()
    if not self.button then return end
    if MuberDB and MuberDB.online then
        self.button:SetAlpha(1)
    else
        self.button:SetAlpha(0.4)
    end
end

function MinimapButton:Ensure()
    if self.button then return self.button end
    -- The Minimap global only exists in-game; never assume it.
    if type(Minimap) ~= "table" then return nil end

    local button = CreateFrame("Button", nil, Minimap)
    button:SetSize(30, 30)
    button:SetPoint("TOPRIGHT", Minimap, "TOPRIGHT", -2, -2)
    button:RegisterForClicks("LeftButtonUp")
    button:EnableMouse(true)

    -- Faction-specific portal atlas (32x32 minimap art); fall back to the
    -- Alliance icon for neutral or unknown factions.
    local atlas = ConstantsMod.MinimapIcons[UtilMod.Faction()] or ConstantsMod.MinimapIcons.Alliance
    button:SetNormalAtlas(atlas)

    button:SetScript("OnEnter", function(self)
        if not GameTooltip then return end
        GameTooltip:SetOwner(self, "ANCHOR_LEFT")
        GameTooltip:SetText("Muber - Mage portal services", 1, 1, 1, 1, true)
        GameTooltip:AddLine(MuberDB and MuberDB.online and "Offering portals - click to open." or "Not offering - click to open.", 0.8, 0.8, 0.8, 1)
        GameTooltip:Show()
    end)
    button:SetScript("OnLeave", function()
        if GameTooltip then GameTooltip:Hide() end
    end)

    -- Toggling the window closed hides a frame, which combat lockdown blocks:
    -- skip silently while locked. Opening mirrors the ungated /muber path.
    button:SetScript("OnClick", function()
        local frame = UIMod.frame
        if frame and frame:IsShown() then
            if not UtilMod.CanMutateUI() then return end
            frame:Hide()
        else
            UIMod:Show()
        end
    end)

    self.button = button
    UIMod:SetMinimapButton(self)
    self:Refresh()
    return button
end