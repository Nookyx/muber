-- Favorites tab tests: the list, the private notes, the remove icon and
-- the scroll clamping (MUB-45/49/55).

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 } -- Portal: SW, IF, DN

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

T.test("MUB-45: the Favorites tab lists, notes and removes favorites", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local Services = client.env.Muber.Services
    local Util = client.env.Muber.Util
    Services.ToggleFavorite("Zed Archer")
    Services.ToggleFavorite("Abel Stone")
    local ui = openWindow(client)

    T.eq(client.env.Muber.Constants.TabIcons.Favorites.Texture,
        client.env.Muber.Constants.FavoriteIcon, "the tab icon is the chocolate box")

    -- The empty state hides once a favorite exists.
    ui:SelectTab("favorites")
    T.eq(ui.activeTab, "favorites", "the Favorites tab selects")
    T.eq(ui.favEmpty.shown, false, "the empty label hides with favorites present")

    -- Alphabetical by display name, whatever order they were added.
    local rows = ui.favRows
    T.eq(#rows, 2, "both favorites get a row")
    T.eq(rows[1].driverName, "Abel Stone", "rows sort alphabetically")
    T.eq(rows[2].driverName, "Zed Archer", "the second row is the later name")
    T.eq(rows[1].nameText.text, "Abel Stone", "the row shows the short name")

    -- The note editor commits on focus loss and keeps lastText in sync.
    rows[1].noteEdit:SetText("Always at the tavern")
    rows[1].noteEdit:RunScript("OnEditFocusLost")
    T.eq(client.env.MuberDB.favorites[Util.NameKey("Abel Stone")].note,
        "Always at the tavern", "the favorite note commits")
    T.eq(rows[1].noteEdit.lastText, "Always at the tavern", "lastText stays in sync")

    -- Removing from the Favorites tab drops the record; the empty label
    -- returns only when the list empties.
    rows[2].removeButton:RunScript("OnClick")
    T.eq(client.env.MuberDB.favorites[Util.NameKey("Zed Archer")], nil,
        "the remove button drops the favorite")
    T.eq(rows[1].shown, true, "the remaining row stays visible")
    T.eq(rows[2].shown, false, "the removed row hides")

    Services.ToggleFavorite("Abel Stone")
    T.eq(ui.favEmpty.shown, true, "the empty label returns when the list empties")
    T.clean(world)
end)

T.test("MUB-45: SetFavoriteNote refuses a driver that is not a favorite", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local Services = client.env.Muber.Services
    T.eq(Services.SetFavoriteNote("Nobody", "text"), false, "no record, no note")
    Services.ToggleFavorite("Real Driver")
    T.eq(Services.SetFavoriteNote("Real Driver", "ok"), true, "a favorite takes its note")
    T.eq(client.env.MuberDB.favorites[client.env.Muber.Util.NameKey("Real Driver")].note,
        "ok", "the note lands on the record")
    T.clean(world)
end)

T.test("MUB-49: the favorites list scrolls and clamps like the Find list", function()
    -- The favorites tab was reported as overflowing once the list grew. It
    -- already was a scroll frame; this test pins the behavior so a later
    -- tab rewrite cannot silently drop it. The MUB-55 header band moved the
    -- viewport top down; the height still shows 20 rows of the 30px pitch.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local Services = client.env.Muber.Services
    for index = 1, 30 do Services.ToggleFavorite("Fav Driver " .. index) end
    local ui = openWindow(client)
    ui:SelectTab("favorites")

    local scroll = ui.favScroll
    T.ok(scroll, "the favorites list lives in a scroll frame")
    T.ok(scroll.mouseWheelEnabled, "wheel dispatch is enabled at creation")
    T.eq(scroll.width, 1228, "the list spans the content width")
    T.eq(scroll.height, 604, "the viewport shows 20 rows under the MUB-55 header band")

    T.eq(#ui.favRows, 30, "every favorite gets a row")
    T.eq(ui.favScrollChild.height, 30 * 30, "the scroll child spans every row")
    T.eq(scroll:GetVerticalScrollRange(), 30 * 30 - 604, "range is child minus viewport")

    -- The wheel reaches the bottom and clamps to the range.
    local guard = 0
    while scroll:GetVerticalScroll() < scroll:GetVerticalScrollRange() and guard < 200 do
        scroll:RunScript("OnMouseWheel", -1)
        guard = guard + 1
    end
    T.eq(scroll:GetVerticalScroll(), scroll:GetVerticalScrollRange(), "wheel reaches the last row")

    -- Shrink: the offset clamps to the new range and spare rows hide.
    for index = 30, 1, -1 do Services.ToggleFavorite("Fav Driver " .. index) end
    ui:Refresh()
    T.eq(scroll:GetVerticalScroll(), 0, "offset clamps to zero when the list empties")
    T.eq(scroll:GetVerticalScrollRange(), 0, "an empty list does not scroll")
    T.ok(ui.favRows[1] and not ui.favRows[1].shown, "spare row 1 stays pooled but hidden")
    T.clean(world)
end)

T.test("MUB-55: the Favorites tab is a table with a right-edge remove icon", function()
    -- Beta.5 playtest: the favorites rows were plain stacked controls and
    -- the user called the MUB-50 left-edge Remove button odd. The tab
    -- becomes a table like the others: gold column headers over a hairline
    -- divider, aligned name/note columns, and the remove control moves to
    -- the row's right edge as an icon button (revises MUB-50; the Find-row
    -- toggle keeps the chocolate box icon).
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    client.env.Muber.Services.ToggleFavorite("Zed Archer")
    local ui = openWindow(client)
    ui:SelectTab("favorites")

    -- Table headers over a hairline divider.
    T.eq(#ui.favHeaders, 2, "the favorites table carries two headers")
    T.eq(ui.favHeaders[1].text, "Mage", "the name column header reads Mage")
    T.eq(ui.favHeaders[2].text, "Note", "the note column header reads Note")
    for index = 1, 2 do
        T.eq(ui.favHeaders[index].points[1][5], -14, "header " .. index .. " sits on the header row")
        T.eq(ui.favHeaders[index].textColor[1], 1, "header " .. index .. " is gold")
        T.eq(ui.favHeaders[index].textColor[2], 0.82, "header " .. index .. " keeps the selection gold")
    end
    T.eq(ui.favHeaderDivider.width, 1228, "the divider spans the content width")
    T.eq(ui.favHeaderDivider.points[1][5], -26, "the divider sits below the headers")
    T.eq(ui.favHeaderDivider.colorTexture[4], 0.25, "the divider uses the hairline treatment")

    -- The list starts below the divider and the columns align with the headers.
    T.eq(ui.favScroll.points[1][5], -28, "the list starts below the divider")
    local row = ui.favRows[1]
    T.eq(row.nameText.points[1][4], 12, "the name column aligns with the Mage header")
    T.eq(row.nameText.width, 240, "the name column keeps a fixed width")
    T.eq(row.noteEdit.points[1][4], 260, "the note column aligns with the Note header")
    T.eq(row.noteEdit.width, 932, "the note box stops short of the remove icon")

    -- The remove control is a right-edge icon button, not a text button.
    local remove = row.removeButton
    T.ok(remove, "the row keeps the removeButton handle")
    T.eq(remove.kind, "Button", "the remove control is a real button")
    T.eq(remove.width, 20, "the remove button is a 20px icon button")
    T.eq(remove.height, 20, "the remove button is 20px tall")
    T.eq(remove.points[1][1], "TOPRIGHT", "the remove button anchors to the row's right edge")
    T.eq(remove.points[1][2], row, "relative to the row itself")
    T.eq(remove.points[1][4], -8, "eight pixels in from the right edge")
    T.eq(remove.points[1][5], -3, "and three down, centered on the row")
    T.eq(row.removeIcon.texture, client.env.Muber.Constants.RemoveIcon,
        "the icon is the bundled remove art")

    -- The icon still removes the favorite.
    remove:RunScript("OnClick")
    T.eq(client.env.MuberDB.favorites[client.env.Muber.Util.NameKey("Zed Archer")], nil,
        "the remove icon removes the favorite")
    T.clean(world)
end)
