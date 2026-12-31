-- Shared geometry tokens: the shell and Find-tab numbers that more
-- than one file reads, kept in one home instead of file-local
-- literals. Layout tokens are shared by every theme; themes change
-- color and alpha only.
local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

local Layout = NS.Module("Core.Layout", { "Core.Constants", "Core.Appearance" })
NS.Layout = Layout

-- Window shell (UI/MainFrame.lua).
Layout.FrameWidth, Layout.FrameHeight = 1280, 720
Layout.TabWidth, Layout.TabHeight, Layout.TabGap = 150, 30, 6
Layout.TabTop = -28
Layout.ContentLeft, Layout.ContentTop = 14, -64
Layout.HeaderGap = 6 -- divider to first data row, on every tab

-- Request a Ride tab table geometry: single-row listings under fixed column
-- headers, with section headers ("In your zone" / "Elsewhere") as
-- in-scroll rows above each group.
Layout.FindListWidth = 1228
Layout.FindViewport = 353
Layout.FindRowPitch, Layout.FindRowHeight = 30, 26
Layout.FindSectionPitch = 28 -- the in-scroll section header row height
Layout.FindNameColX, Layout.FindNameColWidth = 0, 232
-- The zone column carries the longest zone names (20 chars, e.g.
-- "Western Plaguelands"); the portal cells shift right to make room
-- and the note column takes the space left before the rating column,
-- still clear of the fifth cell's widest FREE price.
Layout.FindZoneColX, Layout.FindZoneColWidth = 240, 200
Layout.FindPortalColX, Layout.FindPortalIconSize, Layout.FindCellPitch = 448, 20, 62
Layout.FindNoteColX, Layout.FindNoteColWidth = 766, 322
Layout.FindRequestBoxTop, Layout.FindRequestBoxHeight = -454, 180

-- Favorites rows: roomier than Find rows so the presence circle,
-- name, note and rating read at a glance.
Layout.FavoritesRowPitch, Layout.FavoritesRowHeight = 46, 42

-- Merged geometry table for one appearance. The Layout.* constants
-- above stay the Default source; Geometry() copies them into a fresh
-- table and applies the Modern deltas. Offer Rides, Statistics and
-- Settings keep their file-local constants and read only the Content*
-- fields from the merged table. HeaderHeight is 0 where the template
-- header bar owns the top (Default), and the fixed Modern header
-- height elsewhere.
function Layout.Geometry(appearance)
    local modern = NS.Mod("Core.Appearance").IsModern(appearance)
    local g = {
        ContentLeft = Layout.ContentLeft,
        ContentTop = Layout.ContentTop,
        ContentWidth = 1252,
        ContentHeight = 644,
        HeaderHeight = 0,
        TabRowHeight = Layout.TabHeight,
        Margin = 12,
        HeaderGap = Layout.HeaderGap,
        FindListWidth = Layout.FindListWidth,
        FindViewport = Layout.FindViewport,
        FindRowPitch = Layout.FindRowPitch,
        FindRowHeight = Layout.FindRowHeight,
        FindSectionPitch = Layout.FindSectionPitch,
        FindRequestCardTop = Layout.FindRequestBoxTop,
        FindRequestCardHeight = Layout.FindRequestBoxHeight,
        FavoritesRowPitch = Layout.FavoritesRowPitch,
        FavoritesRowHeight = Layout.FavoritesRowHeight,
    }
    if modern then
        g.ContentLeft, g.ContentTop = 16, -100
        g.ContentWidth, g.ContentHeight = 1248, 620
        g.HeaderHeight, g.TabRowHeight = 52, 34
        -- Row pitch and height match Classic exactly (30/26): the
        -- taller Modern header and tab row already cost vertical
        -- space, so inflating the rows only hid more listings.
        -- The viewport fills from the list top (-95) to 6px above
        -- the request card (-406): 10 full rows, the most the
        -- Modern tab can show without clamping the card against
        -- the manual note. The list width leaves the 16px
        -- scrollbar inside the 1280 window (16 + 12 + 1228 + 16).
        g.FindListWidth, g.FindViewport = 1228, 305
        g.FindRequestCardTop, g.FindRequestCardHeight = 506, 196
        g.FavoritesRowPitch, g.FavoritesRowHeight = 48, 44
    end
    return g
end

function Layout.CurrentGeometry()
    return Layout.Geometry(NS.Mod("Core.Appearance").Current())
end
