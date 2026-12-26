-- Shared geometry tokens. One home for the shell and Find-tab
-- numbers that several files used to restate as file-local
-- literals, so the draft Find layout (docs/analysis2/img/
-- 02-proposed-find.png) can land as token values instead of
-- hand-positioned literals. Layout tokens are shared by every
-- theme; themes change color and alpha only.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local Layout = NS.Module("Core.Layout", { "Core.Constants" })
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
-- The zone column carries a 32-char zone name ("Stranglethorn Vale"
-- barely fit the old 118px); the portal cells shift right to make
-- room and the note column tightens to the space left before the
-- rating column, still clear of the fifth cell's widest FREE price.
Layout.FindZoneColX, Layout.FindZoneColWidth = 240, 210
Layout.FindPortalColX, Layout.FindPortalIconSize, Layout.FindCellPitch = 458, 20, 62
Layout.FindNoteColX, Layout.FindNoteColWidth = 776, 312
Layout.FindRequestBoxTop, Layout.FindRequestBoxHeight = -454, 180
