-- Favorites tab tests: the list, the private notes, the Remove button
-- and the scroll clamping (MUB-45/49/50).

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
    -- tab rewrite cannot silently drop it, and the MUB-52 resize widens the
    -- viewport to 620px (20 rows of the 30px pitch).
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
    T.eq(scroll.height, 620, "the viewport shows 20 rows after the resize")

    T.eq(#ui.favRows, 30, "every favorite gets a row")
    T.eq(ui.favScrollChild.height, 30 * 30, "the scroll child spans every row")
    T.eq(scroll:GetVerticalScrollRange(), 30 * 30 - 620, "range is child minus viewport")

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

T.test("MUB-50: favorites rows carry a plain Remove button", function()
    -- The 20x20 chocolate-box icon was hard to hit and read as a toggle;
    -- the favorites tab gets a plain text button like every other action
    -- button in the addon (the user's stated acceptable form). The Find-row
    -- toggle keeps the chocolate box icon.
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    client.env.Muber.Services.ToggleFavorite("Zed Archer")
    local ui = openWindow(client)
    ui:SelectTab("favorites")

    local row = ui.favRows[1]
    local remove = row.removeButton
    T.ok(remove, "the row keeps the removeButton handle")
    T.eq(remove.kind, "Button", "the remove control is a real button")
    T.eq(remove.text, "Remove", "the button reads Remove")
    T.eq(remove.width, 74, "the button is 74px wide")
    T.eq(remove.height, 22, "the button is 22px tall")
    T.eq(remove.points[1][4], 2, "the button sits at the row's left edge")
    T.eq(remove.points[1][5], -2, "the button sits two pixels down")
    T.eq(row.nameText.points[1][4], 84, "the name column starts after the button")
    T.eq(row.nameText.width, 200, "the name column widened with the resize")
    T.eq(row.noteEdit.points[1][4], 292, "the note box starts after the name")
    T.eq(row.noteEdit.width, 928, "the note box widens with the resize")

    -- The plain button still removes the favorite.
    remove:RunScript("OnClick")
    T.eq(client.env.MuberDB.favorites[client.env.Muber.Util.NameKey("Zed Archer")], nil,
        "the plain button removes the favorite")
    T.clean(world)
end)
