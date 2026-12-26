-- Shared geometry tokens. One home for the shell and Find-tab
-- numbers that several files used to restate as file-local
-- literals, so the draft Find layout (docs/analysis2/img/
-- 02-proposed-find.png) can land as token values instead of
-- hand-positioned literals. Layout tokens are shared by every
-- theme; themes change color and alpha only.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local Layout = NS.Module("Core.Layout", { "Core.Constants", "Core.Appearance" })
NS.Layout = Layout

-- Window shell (UI/MainFrame.lua).
Layout.FrameWidth, Layout.FrameHeight = 1280, 720
Layout.TabWidth, Layout.TabHeight, Layout.TabGap = 150, 30, 6
Layout.TabTop = -28
Layout.ContentLeft, Layout.ContentTop = 14, -64
Layout.HeaderGap = 6 -- divider to first data row, on every tab

-- Find tab table geometry: single-row listings under fixed column
-- headers, with section headers ("In your zone" / "Elsewhere") as
-- in-scroll rows above each group.
Layout.FindListWidth = 1228
Layout.FindViewport = 340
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

-- Layout axis (Standard, Sidebar, Cards, Split) and the merged
-- geometry table for one appearance plus layout. The Layout.*
-- constants above stay the Default/Standard source; Geometry()
-- copies them into a fresh table and applies the deltas of
-- section 6.9 of docs/specs/MUB-134-modern-layout.md. My Portals,
-- Statistics and Settings keep their file-local constants and read
-- only the Content* fields from the merged table. HeaderHeight is
-- 0 where the template header bar owns the top (Default), and the
-- fixed Modern header height elsewhere.
local LayoutNames = { "Standard", "Sidebar", "Cards", "Split" }

function Layout.Names()
    local names = {}
    for _, name in ipairs(LayoutNames) do names[#names + 1] = name end
    return names
end

function Layout.CurrentName()
    local saved = MuberDB and MuberDB.settings and MuberDB.settings.layout
    for _, name in ipairs(LayoutNames) do
        if name == saved then return name end
    end
    return LayoutNames[1]
end

function Layout.Geometry(appearance, layout)
    local modern = NS.Mod("Core.Appearance").IsModern(appearance)
    if layout ~= "Standard" and layout ~= "Sidebar" and layout ~= "Cards" and layout ~= "Split" then
        layout = "Standard"
    end
    local g = {
        ContentLeft = Layout.ContentLeft,
        ContentTop = Layout.ContentTop,
        ContentWidth = 1252,
        ContentHeight = 656,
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
        FavoritesRowPitch = 46,
        FavoritesRowHeight = 42,
    }
    if modern then
        g.ContentLeft, g.ContentTop = 16, -100
        g.ContentWidth, g.ContentHeight = 1248, 620
        g.HeaderHeight, g.TabRowHeight = 52, 34
        g.FindListWidth, g.FindViewport = 1248, 242
        g.FindRowPitch, g.FindRowHeight = 36, 32
        g.FindRequestCardTop, g.FindRequestCardHeight = 492, 208
        g.FavoritesRowPitch, g.FavoritesRowHeight = 48, 44
    end
    if layout == "Sidebar" then
        g.ContentLeft = 210
        g.ContentWidth = 1056
        g.FindListWidth = 1032
        g.SidebarWidth, g.RailTabHeight = 190, 48
        -- Sidebar keeps its Standard arrangement for the active
        -- appearance: only the content origin and width change.
        if not modern then
            g.ContentTop, g.ContentHeight = -64, 656
            g.FindViewport = 340
            g.FindRowPitch, g.FindRowHeight = 30, 26
            g.FindRequestCardTop, g.FindRequestCardHeight = -454, 180
        else
            g.ContentTop, g.ContentHeight = -100, 620
            g.FindViewport = 242
            g.FindRowPitch, g.FindRowHeight = 36, 32
            g.FindRequestCardTop, g.FindRequestCardHeight = 492, 208
        end
    elseif layout == "Cards" then
        g.CardWidth, g.CardHeight, g.CardPitchX, g.CardPitchY = 388, 144, 404, 160
        -- Grid viewport heights from Appendix A.3 (Modern grid
        -- window 218-480, Default grid window 162-700).
        g.FindViewport = modern and 262 or 538
    elseif layout == "Split" then
        g.SplitListWidth, g.SplitDetailX, g.SplitRowPitch = 444, 460, 56
        -- Panes run window 222-700 in Modern, from the Default
        -- content top in Default; the height follows the content.
        g.FindViewport = modern and 478 or 636
    end
    return g
end

function Layout.CurrentGeometry()
    return Layout.Geometry(NS.Mod("Core.Appearance").CurrentName(), Layout.CurrentName())
end
