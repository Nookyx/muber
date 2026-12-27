-- Appearance axis: Classic (the shipped Blizzard-template skin) or
-- Modern (the flat, token-skinned skin). An appearance changes skin
-- only; it owns no geometry and never changes which controls exist.
-- Layout geometry lives in Core/Layout.lua, color in Core/Theme.lua,
-- and the saved choice is sanitized by Database.Initialize against
-- Names() the same way the theme is.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local Appearance = NS.Module("Core.Appearance", { "Core.Constants" })
NS.Appearance = Appearance

local Appearances = {
    { name = "Classic" },
    { name = "Modern" },
}

function Appearance.Names()
    local names = {}
    for _, entry in ipairs(Appearances) do names[#names + 1] = entry.name end
    return names
end

-- The canonical name for a saved value: an unknown or missing value
-- reads as Classic, the shipped appearance. The pre-rename name
-- "Default" reads as Classic, so a save written before the rename
-- keeps working even if it slips past Database.Initialize.
function Appearance.Get(name)
    if name == "Default" then name = "Classic" end
    for _, entry in ipairs(Appearances) do
        if entry.name == name then return entry.name end
    end
    return Appearances[1].name
end

function Appearance.Current()
    local saved = MuberDB and MuberDB.settings and MuberDB.settings.appearance
    return Appearance.Get(saved)
end

function Appearance.CurrentName()
    return Appearance.Current()
end

-- True when the given appearance (or the saved one, when omitted)
-- is Modern. Build-time skin decisions read this once while a tab
-- is being built; it is never consulted on refresh.
function Appearance.IsModern(name)
    if name == nil then return Appearance.Current() == "Modern" end
    return name == "Modern"
end
