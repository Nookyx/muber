-- Built-in themes: color and alpha tokens for text, dividers, fills
-- and frame art. A theme never changes geometry, layout, hit targets,
-- or which texture or atlas is drawn. Window tints (WindowTint,
-- InsetTint, BorderTint) multiply the BasicFrameTemplateWithInset
-- textures via SetVertexColor; PanelFill, RowFill and Rune drive the
-- boxed-panel fill, the data-row fill and the faint rune layer.
-- Classic reproduces the original shipped literals (full-brightness
-- tints, panel and row fills at their original alphas); Dark is the
-- darkened variant of the same neutral palette. Every theme fades
-- the rune layer in at the shared alpha.
-- Layout tokens (the draft Find geometry) live with the tabs and
-- are shared by every theme.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local Theme = NS.Module("Core.Theme", { "Core.Constants" })
NS.Theme = Theme
local ConstantsMod = NS.Mod("Core.Constants")

local Themes = {
    {
        name = "Dark", label = "Dark",
        tokens = {
            Gold = ConstantsMod.GoldColor, GoldCode = ConstantsMod.GoldCode,
            Mage = "3FC7EB", Positive = "78c778", Negative = "cc7777",
            Warning = "ffcc66", Dim = "888888",
            Hairline = { 1, 1, 1, 0.25 }, PanelFill = { 0, 0, 0, 0.55 }, PanelBorder = { 1, 1, 1, 0.25 }, RowFill = { 0, 0, 0, 0.45 }, Rune = { 0.7, 0.75, 0.85, 0.30 },
            Hover = { 1, 1, 1, 0.12 },
            WindowTint = { 0.55, 0.55, 0.55 }, InsetTint = { 0.5, 0.5, 0.5 }, BorderTint = { 0.7, 0.7, 0.7 },
            Surface = { 0.078, 0.078, 0.078 }, SurfaceRaised = { 0.137, 0.137, 0.137 },
            SurfaceBar = { 0.122, 0.122, 0.122 }, Border = { 0.35, 0.35, 0.35 },
            TextPrimary = { 0.93, 0.93, 0.93 }, TextSecondary = { 0.65, 0.65, 0.65 },
            Accent = { 0.85, 0.85, 0.85 }, AccentText = { 0, 0, 0 },
        },
    },
    {
        name = "Midnight", label = "Midnight",
        tokens = {
            Gold = ConstantsMod.GoldColor, GoldCode = ConstantsMod.GoldCode,
            Mage = "7fb8ff", Positive = "7fd4a0", Negative = "d98a8a",
            Warning = "ffd98a", Dim = "9aa3b8",
            Hairline = { 0.6, 0.7, 1, 0.35 }, PanelFill = { 0.08, 0.10, 0.20, 0.45 }, PanelBorder = { 0.6, 0.7, 1, 0.25 }, RowFill = { 0.08, 0.10, 0.20, 0.35 }, Rune = { 0.6, 0.7, 1, 0.30 },
            Hover = { 0.6, 0.7, 1, 0.12 },
            WindowTint = { 0.55, 0.65, 1 }, InsetTint = { 0.45, 0.55, 0.95 }, BorderTint = { 0.7, 0.8, 1 },
            Surface = { 0.055, 0.075, 0.125 }, SurfaceRaised = { 0.137, 0.184, 0.322 },
            SurfaceBar = { 0.086, 0.114, 0.200 }, Border = { 0.200, 0.251, 0.431 },
            TextPrimary = { 0.91, 0.925, 0.96 }, TextSecondary = { 0.604, 0.639, 0.722 },
            Accent = { 0.498, 0.722, 1 }, AccentText = { 1, 1, 1 },
        },
    },
    {
        name = "Warm Tavern", label = "Warm Tavern",
        tokens = {
            Gold = ConstantsMod.GoldColor, GoldCode = ConstantsMod.GoldCode,
            Mage = "ffb27a", Positive = "9ed88a", Negative = "e08a6a",
            Warning = "ffcf7a", Dim = "b8a88c",
            Hairline = { 1, 0.85, 0.6, 0.30 }, PanelFill = { 0.25, 0.18, 0.10, 0.45 }, PanelBorder = { 1, 0.85, 0.6, 0.25 }, RowFill = { 0.25, 0.18, 0.10, 0.35 }, Rune = { 1, 0.85, 0.6, 0.30 },
            Hover = { 1, 0.85, 0.6, 0.12 },
            WindowTint = { 1, 0.78, 0.5 }, InsetTint = { 1, 0.82, 0.55 }, BorderTint = { 1, 0.85, 0.6 },
            Surface = { 0.102, 0.078, 0.055 }, SurfaceRaised = { 0.204, 0.149, 0.090 },
            SurfaceBar = { 0.165, 0.125, 0.075 }, Border = { 0.42, 0.322, 0.153 },
            TextPrimary = { 0.96, 0.918, 0.839 }, TextSecondary = { 0.722, 0.666, 0.549 },
            Accent = { 1, 0.812, 0.478 }, AccentText = { 1, 1, 1 },
        },
    },
    {
        name = "High Contrast", label = "High Contrast",
        tokens = {
            Gold = ConstantsMod.GoldColor, GoldCode = ConstantsMod.GoldCode,
            Mage = "6fd8ff", Positive = "8fe08f", Negative = "e08f8f",
            Warning = "ffe08a", Dim = "b8b8b8",
            Hairline = { 1, 1, 1, 0.45 }, PanelFill = { 0, 0, 0, 0.55 }, PanelBorder = { 1, 1, 1, 0.35 }, RowFill = { 0, 0, 0, 0.35 }, Rune = { 1, 1, 1, 0.30 },
            Hover = { 1, 1, 1, 0.20 },
            WindowTint = { 0.6, 0.6, 0.6 }, InsetTint = { 0.55, 0.55, 0.55 }, BorderTint = { 1, 1, 1 },
            Surface = { 0.039, 0.039, 0.039 }, SurfaceRaised = { 0.122, 0.122, 0.122 },
            SurfaceBar = { 0.098, 0.098, 0.098 }, Border = { 0.45, 0.45, 0.45 },
            TextPrimary = { 1, 1, 1 }, TextSecondary = { 0.72, 0.72, 0.72 },
            Accent = { 1, 1, 1 }, AccentText = { 0, 0, 0 },
        },
    },
    {
        -- The original Classic palette: the shipped literals before it
        -- was renamed Dark, so Default appearance with Classic reads
        -- exactly like the pre-MUB-134 window. Its Modern surface set
        -- is a neutral mid-grey, lighter than Dark's near-black set
        -- (the old full-brightness tints), with a grey accent.
        name = "Classic", label = "Classic",
        tokens = {
            Gold = ConstantsMod.GoldColor, GoldCode = ConstantsMod.GoldCode,
            Mage = "3FC7EB", Positive = "78c778", Negative = "cc7777",
            Warning = "ffcc66", Dim = "888888",
            Hairline = { 1, 1, 1, 0.25 }, PanelFill = { 0, 0, 0, 0.45 }, PanelBorder = { 1, 1, 1, 0.25 }, RowFill = { 0, 0, 0, 0.35 }, Rune = { 0.7, 0.75, 0.85, 0.30 },
            Hover = { 1, 1, 1, 0.12 },
            WindowTint = { 1, 1, 1 }, InsetTint = { 1, 1, 1 }, BorderTint = { 1, 1, 1 },
            Surface = { 0.137, 0.137, 0.137 }, SurfaceRaised = { 0.204, 0.204, 0.204 },
            SurfaceBar = { 0.165, 0.165, 0.165 }, Border = { 0.45, 0.45, 0.45 },
            TextPrimary = { 0.95, 0.95, 0.95 }, TextSecondary = { 0.72, 0.72, 0.72 },
            Accent = { 0.9, 0.9, 0.9 }, AccentText = { 0, 0, 0 },
        },
    },
}

function Theme.Names()
    local names = {}
    for _, entry in ipairs(Themes) do names[#names + 1] = entry.name end
    return names
end

function Theme.Label(name)
    for _, entry in ipairs(Themes) do
        if entry.name == name then return entry.label end
    end
    return Themes[1].label
end

-- The pre-rename saved value reads as its rename everywhere, so a
-- save written while the palette was called Light keeps working even
-- if it slips past Database.Initialize's pre-mapping.
function Theme.Get(name)
    if name == "Light" then name = "Classic" end
    for _, entry in ipairs(Themes) do
        if entry.name == name then return entry.tokens end
    end
    return Themes[1].tokens
end

-- The saved theme, sanitized by Database.Initialize against Names();
-- an unknown or missing value reads as Dark here as well, so a
-- corrupt save can never leave the UI token-less.
function Theme.Current()
    local saved = MuberDB and MuberDB.settings and MuberDB.settings.theme
    return Theme.Get(saved)
end

function Theme.CurrentName()
    local saved = MuberDB and MuberDB.settings and MuberDB.settings.theme
    if saved == "Light" then saved = "Classic" end
    for _, entry in ipairs(Themes) do
        if entry.name == saved then return saved end
    end
    return Themes[1].name
end

local function code(hex) return "|cff" .. hex end

function Theme.PositiveCode() return code(Theme.Current().Positive) end
function Theme.NegativeCode() return code(Theme.Current().Negative) end
function Theme.WarningCode() return code(Theme.Current().Warning) end
function Theme.DimCode() return code(Theme.Current().Dim) end
-- The Dim token as {r, g, b} for SetTextColor calls: one grey for every
-- muted label (Unknown zone, unrated rating, Not Offering), so the
-- theme owns the grey instead of call sites hard-coding 0.55.
local function hexRGB(hex)
    return { tonumber(hex:sub(1, 2), 16) / 255, tonumber(hex:sub(3, 4), 16) / 255, tonumber(hex:sub(5, 6), 16) / 255 }
end
function Theme.DimRGB() return hexRGB(Theme.Current().Dim) end
-- The Negative token as {r, g, b} for SetTextColor calls (the Rune of
-- Portals empty-bag tier), so no muted or alert tint is hard-coded.
function Theme.NegativeRGB() return hexRGB(Theme.Current().Negative) end
function Theme.MageCode() return code(Theme.Current().Mage) end
function Theme.Gold() return Theme.Current().Gold end
function Theme.Hairline() return Theme.Current().Hairline end
function Theme.PanelFill() return Theme.Current().PanelFill end
function Theme.PanelBorder() return Theme.Current().PanelBorder end
function Theme.RowFill() return Theme.Current().RowFill end
function Theme.Rune() return Theme.Current().Rune end
function Theme.Hover() return Theme.Current().Hover end
function Theme.WindowTint() return Theme.Current().WindowTint end
function Theme.InsetTint() return Theme.Current().InsetTint end
function Theme.BorderTint() return Theme.Current().BorderTint end
-- Modern surface tokens (the flat appearance): each palette carries the
-- same set, so Modern skin reads color through Theme like Default does
-- and never names a palette. Default appearance never reads them.
function Theme.Surface() return Theme.Current().Surface end
function Theme.SurfaceRaised() return Theme.Current().SurfaceRaised end
function Theme.SurfaceBar() return Theme.Current().SurfaceBar end
function Theme.Border() return Theme.Current().Border end
function Theme.TextPrimary() return Theme.Current().TextPrimary end
function Theme.TextSecondary() return Theme.Current().TextSecondary end
function Theme.Accent() return Theme.Current().Accent end
function Theme.AccentText() return Theme.Current().AccentText end
