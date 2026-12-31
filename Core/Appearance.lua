-- Appearance axis: Classic (the shipped Blizzard-template skin) or
-- Modern (the flat, token-skinned skin). An appearance changes skin
-- only; it owns no geometry and never changes which controls exist.
-- Layout geometry lives in Core/Layout.lua, color in Core/Theme.lua,
-- and the saved choice is sanitized by Database.Initialize against
-- Names() the same way the theme is.
local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

local Appearance = NS.Module("Core.Appearance", { "Core.Constants" })
NS.Appearance = Appearance

local Appearances = {
    { name = "Classic" },
    { name = "Modern" },
}

function Appearance.Names()
    local names = {}
    for _, entry in ipairs(Appearances) do names[#names + 1] = entry.name end
    -- Sorted, so adding an appearance keeps the picker alphabetical
    -- regardless of definition order.
    table.sort(names)
    return names
end

-- The canonical name for a saved value: an unknown or missing value
-- reads as Classic, the shipped appearance.
function Appearance.Get(name)
    for _, entry in ipairs(Appearances) do
        if entry.name == name then return entry.name end
    end
    return Appearances[1].name
end

function Appearance.Current()
    local saved = MuberXDB and MuberXDB.settings and MuberXDB.settings.appearance
    return Appearance.Get(saved)
end

-- Classic frame composition (prototype): the Classic shell is a plain
-- frame composed of a background (the one selectable axis), the
-- portrait-metal NineSlice border and the portal portrait frame. Every
-- piece is a shipped template, shipped NineSlice layout or shipped
-- texture; the tiling backgrounds tile and the flat panel nine-slices,
-- so nothing stretches.
local ClassicBackgrounds = { "Rock", "Flat", "Marble" }

function Appearance.ClassicBackgroundNames()
    local names = {}
    for _, name in ipairs(ClassicBackgrounds) do names[#names + 1] = name end
    -- Sorted, so adding a background keeps the picker alphabetical
    -- regardless of definition order.
    table.sort(names)
    return names
end

function Appearance.ClassicBackground()
    local saved = MuberXDB and MuberXDB.settings and MuberXDB.settings.classicBackground
    for _, name in ipairs(ClassicBackgrounds) do
        if name == saved then return name end
    end
    return "Rock"
end


-- True when the given appearance (or the saved one, when omitted)
-- is Modern. Build-time skin decisions read this once while a tab
-- is being built; it is never consulted on refresh.
function Appearance.IsModern(name)
    if name == nil then return Appearance.Current() == "Modern" end
    return name == "Modern"
end
