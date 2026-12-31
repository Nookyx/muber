-- Classic frame prototype: the shell composes on a plain frame
-- from a selectable background (Rock, Flat or Marble), the
-- portrait-metal NineSlice border and the portal portrait frame.
-- Every piece is a shipped template, shipped NineSlice layout or
-- shipped texture; the tiling fills tile, the flat panel
-- nine-slices, and nothing stretches.

local T, H = ...

local function openClassic(world, spells)
    local client = world:addClient("Solo", { spells = spells })
    T.settle(world)
    return client, H.openWindow(client)
end

T.test("Classic defaults to the rock background, portrait border and portal portrait frame", function()
    local world = T.newWorld()
    local client, ui = openClassic(world, H.ALLIANCE_MAGE_SPELLS)
    T.eq(ui.frame.template, nil, "Classic composes on a plain frame, no whole template")
    T.eq(ui.frame.classicBg.texture, "Interface\\FrameGeneral\\UI-Background-Rock", "the default background is the rock texture")
    T.eq(ui.frame.classicFlatPanel, nil, "the default background builds no flat panel")
    T.eq(ui.frame.classicNineSlice.appliedLayout, "PortraitFrameTemplate", "the border is the portrait metal layout")
    T.ok(ui.frame.portraitFrame.level < ui.frame.classicNineSlice.level, "the portrait sits below the metal border so the ring draws over the icon")
    T.eq(ui.tabs.requestRide.button.level, 1, "the first tab sits one level above the parent, below the portrait")
    T.ok(ui.tabs.requestRide.button.level < ui.frame.portraitFrame.level, "the first tab sits below the portrait so its highlight is covered")
    local portrait = ui.frame.portraitFrame
    T.ok(portrait, "Classic always carries the portrait frame")
    T.eq(portrait.width, 62, "the portrait frame is the template's 62px")
    T.eq(portrait.points[1][4], -5, "the portrait hangs 5px over the left edge")
    T.eq(portrait.points[1][5], 7, "the portrait hangs 7px over the top edge")
    T.eq(ui.frame.portraitRing.colorTexture[1], 0, "the Classic disc is a solid black disc")
    T.eq(ui.frame.portraitBg.colorTexture[1], 0, "the portrait background is black")
    T.eq(ui.frame.portraitBg.colorTexture[4], 1, "the portrait background is opaque")
    T.eq(ui.frame.portraitIcon.texture, client.env.MuberX.Constants.HeaderIcon, "the portrait shows the portal art")
    T.eq(ui.frame.portraitIcon.width, 54, "the portal icon fills most of the portrait circle")
    T.eq(ui.frame.portraitIcon.points[1][1], "TOPLEFT", "the portal icon anchors top-left like the template portrait")
    T.eq(ui.frame.portraitIcon.points[1][4], 4, "the portal icon is inset 4px in the portrait")
    T.eq(ui.frame.portraitIcon.points[1][5], -4, "the portal icon is inset 4px in the portrait")
    T.eq(ui.frame.portraitRing.points[1][2], portrait, "the ring layer spans the full disc")
    T.eq(ui.frame.portraitBg.width, 58, "the black layer is inset 2px on each side")
    T.eq(ui.frame.portraitBg.points[1][4], 2, "the black layer anchors 2px in from the disc")
    T.eq(ui.frame.portraitBg.points[1][5], -2, "the black layer anchors 2px in from the disc")
    for _, tex in ipairs({ ui.frame.portraitRing, ui.frame.portraitBg, ui.frame.portraitIcon }) do
        T.eq(#tex.masks, 1, "each portrait layer carries one circle mask")
        T.eq(tex.masks[1].texture, "Interface\\CharacterFrame\\TempPortraitAlphaMask", "each layer clips to the shipped circle mask")
        T.eq(tex.masks[1].points[1][2], tex, "each mask anchors to its own layer, not the disc")
        T.eq(tex.masks[1].points[1][4], 2, "each mask uses the template's 2px inset")
        T.eq(tex.masks[1].points[1][5], 0, "each mask uses the template's top anchor")
        T.eq(tex.masks[1].points[2][4], -2, "each mask uses the template's 2px inset")
        T.eq(tex.masks[1].points[2][5], 4, "each mask uses the template's bottom anchor")
        T.eq(tex.masks[1].wrapModes[1], "CLAMPTOBLACKADDITIVE", "each mask clamps horizontally instead of repeating")
        T.eq(tex.masks[1].wrapModes[2], "CLAMPTOBLACKADDITIVE", "each mask clamps vertically instead of repeating")
    end
    T.eq(ui.tabs.requestRide.button.icon.points[1][4], 42, "the Classic first tab icon shifts right, clear of the portrait")
    T.eq(ui.tabs.requestRide.button.labelText.points[1][4], 68, "the Classic first tab label shifts right, clear of the portrait")
    T.eq(ui.headerIcon, nil, "Classic carries no separate header icon")
    T.ok(ui.frame.CloseButton, "the composed frame carries a close button")
    T.clean(world)
end)

T.test("Classic title and status bubble sit above the portrait-metal NineSlice", function()
    local world = T.newWorld()
    local _, ui = openClassic(world, H.ALLIANCE_MAGE_SPELLS)
    -- The NineSlice TopEdge stretches across the top band at parent+3, so
    -- a title or bubble parented to the main frame draws underneath it.
    -- Both ride a header carrier one level above the NineSlice, as
    -- Blizzard's TitleContainer (510) sits above its NineSlice (500).
    local header = ui.titleText.parent
    T.ok(header, "Classic title rides a header carrier above the NineSlice")
    T.eq(ui.statusPill.parent, header, "Classic status bubble rides the same header carrier")
    T.ok(header.level > ui.frame.classicNineSlice.level, "the header carrier draws above the NineSlice")
    T.ok(header.level > ui.frame.portraitFrame.level, "the header carrier draws above the portrait disc")
    -- Raising the header must not disturb the layers below it: the
    -- portrait disc stays over the tabs, the metal border stays over
    -- the portrait icon, and the portrait keeps ring, background and
    -- icon in their layers.
    T.eq(ui.tabs.requestRide.button.level, 1, "the first tab stays one level above the parent")
    T.ok(ui.tabs.requestRide.button.level < ui.frame.portraitFrame.level, "the first tab stays below the portrait")
    T.ok(ui.frame.portraitFrame.level < ui.frame.classicNineSlice.level, "the portrait stays below the metal border")
    T.eq(ui.frame.portraitRing.layer, "BACKGROUND", "the portrait ring stays in the background layer")
    T.eq(ui.frame.portraitBg.layer, "ARTWORK", "the portrait background stays in the artwork layer")
    T.eq(ui.frame.portraitIcon.layer, "OVERLAY", "the portrait icon stays in the overlay layer")
    T.eq(ui.tabs.requestRide.button.highlight.layer, "HIGHLIGHT", "tab hovering stays in the highlight layer")
    -- Geometry is unchanged by the carrier: both anchors still resolve
    -- against the main frame.
    T.eq(ui.titleText.points[1][2], ui.frame, "the title still anchors to the main frame")
    T.eq(ui.titleText.points[1][4], 72, "the title keeps its x offset")
    T.eq(ui.titleText.points[1][5], -5, "the title keeps its y offset")
    T.eq(ui.statusPill.points[1][2], ui.frame, "the bubble still anchors to the main frame")
    T.eq(ui.statusPill.points[1][4], 1000, "the mage bubble widens left from the shared right edge")
    T.eq(ui.statusPill.width, 216, "the mage bubble holds the offering segment")
    T.eq(ui.statusPill.points[1][5], -1, "the bubble keeps its y offset")
    T.eq(ui.statusPill.height, 22, "the bubble keeps its height")
    T.clean(world)
end)

T.test("Flat keeps the shipped panel color and alpha, pinned below the portrait", function()
    local world = T.newWorld()
    local client, ui = openClassic(world, H.ALLIANCE_MAGE_SPELLS)
    client.env.MuberXDB.settings.classicBackground = "Flat"
    client.env.MuberX.UI:Rebuild()
    ui = client.env.MuberX.UI
    T.ok(ui.frame.classicFlatPanel, "Flat builds the flat panel")
    T.ok(ui.frame.classicFlatPanel.TopSection, "the flat panel ships its fill piece")
    T.eq(ui.frame.classicFlatPanel.TopSection.colorTexture[1], 0.08, "the flat panel fill takes the shipped base color under the Default theme")
    T.eq(ui.frame.classicFlatPanel.TopSection.colorTexture[4], 0.9, "the flat panel fill keeps the shipped alpha")
    T.eq(ui.frame.classicFlatPanel.BottomLeft.vertexColor[1], 0.08, "the flat panel corners take the shipped base color")
    T.eq(ui.frame.classicFlatPanel.BottomLeft.vertexColor[4], 0.9, "the flat panel corners keep the shipped alpha")
    T.eq(ui.frame.classicFlatPanel.level, 0, "the flat panel is pinned at the parent level, below the portrait")
    T.eq(ui.frame.classicNineSlice.appliedLayout, "PortraitFrameTemplate", "the border stays the portrait metal layout")
    T.clean(world)
end)

T.test("Rock tiles after its points are set and builds no flat panel", function()
    local world = T.newWorld()
    local client, ui = openClassic(world, H.ALLIANCE_MAGE_SPELLS)
    client.env.MuberXDB.settings.classicBackground = "Rock"
    client.env.MuberX.UI:Rebuild()
    ui = client.env.MuberX.UI
    T.eq(ui.frame.classicBg.texture, "Interface\\FrameGeneral\\UI-Background-Rock", "Rock fills with the rock texture")
    T.eq(ui.frame.classicBg.horizTile, true, "the rock tiles horizontally, never stretches")
    T.eq(ui.frame.classicBg.vertTile, true, "the rock tiles vertically, never stretches")
    T.eq(ui.frame.classicBg.tileSetAfterPoints, true, "the tile flags set after the points, not at degenerate size")
    T.eq(ui.frame.classicBg.tileFlagsBeforeTexture, true, "the tile flags set before the texture, as Blizzard's tiling backgrounds do")
    T.eq(ui.frame.classicFlatPanel, nil, "Rock builds no flat panel")
    T.eq(ui.frame.classicNineSlice.appliedLayout, "PortraitFrameTemplate", "the border stays the portrait metal layout")
    T.clean(world)
end)

T.test("Marble tiles the marble and keeps the portrait border", function()
    local world = T.newWorld()
    local client, ui = openClassic(world, H.ALLIANCE_MAGE_SPELLS)
    client.env.MuberXDB.settings.classicBackground = "Marble"
    client.env.MuberX.UI:Rebuild()
    ui = client.env.MuberX.UI
    T.eq(ui.frame.classicBg.texture, "Interface\\FrameGeneral\\UI-Background-Marble", "Marble fills with the marble texture")
    T.eq(ui.frame.classicBg.horizTile, true, "the marble tiles, never stretches")
    T.eq(ui.frame.classicBg.tileSetAfterPoints, true, "the tile flags set after the points")
    T.eq(ui.frame.classicBg.tileFlagsBeforeTexture, true, "the tile flags set before the texture")
    T.eq(ui.frame.classicNineSlice.appliedLayout, "PortraitFrameTemplate", "the border stays the portrait metal layout")
    T.ok(ui.frame.portraitFrame, "the portrait frame renders on every background")
    T.clean(world)
end)

T.test("Settings carries only the background select on Classic", function()
    local world = T.newWorld()
    local _, ui = H.openAppearance(world, "Classic", { spells = H.ALLIANCE_MAGE_SPELLS })
    ui:SelectTab("settings")
    T.ok(ui.classicBackgroundDropdown, "Classic Settings carries the background select")
    T.eq(ui.classicBorderDropdown, nil, "no border select: the portrait metal border is fixed")
    T.eq(ui.classicPortraitDropdown, nil, "no portrait select: the portal portrait always renders")
    T.clean(world)
    local world2 = T.newWorld()
    local _, ui2 = H.openAppearance(world2, "Modern", { spells = H.ALLIANCE_MAGE_SPELLS })
    ui2:SelectTab("settings")
    T.eq(ui2.classicBackgroundDropdown, nil, "Modern Settings carries no Classic frame selects")
    T.clean(world2)
end)

T.test("Modern carries the same portal disc with a flat ring, no textured border", function()
    local world = T.newWorld()
    local client, ui = H.openAppearance(world, "Modern", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.ok(ui.frame.portraitFrame, "Modern carries the portrait frame")
    T.eq(ui.frame.portraitFrame.width, 62, "the Modern portrait frame matches Classic at 62px")
    T.eq(ui.frame.portraitFrame.points[1][4], -11, "the Modern portrait moves left so its circle covers the corner")
    T.eq(ui.frame.portraitFrame.points[1][5], 13, "the Modern portrait moves up so its circle covers the corner")
    T.eq(ui.frame.portraitIcon.layer, "OVERLAY", "the portal icon draws above the black disc")
    local border = client.env.MuberX.Theme.Border()
    T.eq(ui.frame.portraitRing.colorTexture[1], border[1], "the Modern ring wears the flat Border token")
    T.eq(ui.frame.portraitBg.colorTexture[1], 0, "the Modern disc interior is black")
    T.eq(ui.frame.portraitIcon.texture, client.env.MuberX.Constants.HeaderIcon, "the Modern portrait shows the portal art")
    T.eq(ui.frame.portraitIcon.width, 54, "the Modern portal icon fills most of the circle")
    T.eq(ui.frame.portraitIcon.masks[1].points[1][2], ui.frame.portraitIcon, "the Modern icon mask anchors to the icon itself")
    T.eq(ui.headerIcon, nil, "Modern carries no separate header icon")
    T.clean(world)
end)

T.test("An unknown saved classic background falls back to the default", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    client.env.MuberXDB = { settings = { classicBackground = "Bogus" } }
    T.settle(world)
    local ui = H.openWindow(client)
    T.eq(ui.frame.classicBg.texture, "Interface\\FrameGeneral\\UI-Background-Rock", "a corrupt background falls back to Rock")
    T.ok(ui.frame.portraitFrame, "the portrait frame renders regardless of the saved background")
    T.clean(world)
end)
