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

-- Find tab, current table geometry (replaced by Draft below in
-- the Find redesign; kept until then so the migration is
-- zero-visual-change).
Layout.FindListWidth = 1228
Layout.FindViewport = 340
Layout.FindRowPitch, Layout.FindRowHeight = 30, 26
Layout.FindNameColX, Layout.FindNameColWidth = 0, 232
Layout.FindZoneColX, Layout.FindZoneColWidth = 240, 118
Layout.FindPortalColX, Layout.FindPortalIconSize, Layout.FindCellPitch = 366, 20, 62
Layout.FindNoteColX, Layout.FindNoteColWidth = 566, 430
Layout.FindRequestBoxTop, Layout.FindRequestBoxHeight = -454, 175

-- Find tab, draft layout geometry (analysis2/03 ASCII sketch).
Layout.DraftCardPitch, Layout.DraftCardHeight = 60, 56
Layout.DraftRowPitch = 28
Layout.DraftFilterRowY = -64
Layout.DraftSectionHeaderHeight = 22
