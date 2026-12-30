-- Request a Ride tab layout tests: single-row table geometry, section headers,
-- and the scroll area's scale. Extracted from ui_find_test.lua (the
-- cap is 1600 lines); the helpers are duplicated here on purpose so
-- the files stay independent.

local T, H = ...

T.test("F3: driver rows are single-row table cells under the column headers", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)
    H.injectListings(client, { { name = "Test A", prices = { SW = 5 } } })
    ui:Refresh()

    local row = ui.driverRows[1]
    T.eq(row.height, 26, "a listing row is 26px tall")
    T.eq(row.nameText.points[1][1], "LEFT", "the name centers vertically on the row")
    T.eq(row.nameText.points[1][5], 0, "the name shares the row's vertical centre")
    T.eq(row.nameText.width, 232, "the name column fits the 25-char Forever name cap")
    T.eq(row.zoneText.points[1][4], 240, "the zone keeps its column x")
    T.eq(row.zoneText.points[1][5], 0, "the zone shares the row's vertical centre")
    T.eq(row.cells[1].icon.points[1][4], 448, "portal cells start under the Portals header")
    T.eq(row.cells[1].price.points[1][4], 2, "the cell price sits 2px right of its icon")
    T.eq(row.cells[1].icon.points[1][5], -3, "portal cells sit on the single row")
    T.eq(row.cells[3].icon.points[1][4], 448 + 2 * 62, "the cells keep the 62px pitch")
    T.eq(row.cells[5].icon.points[1][4], 448 + 4 * 62, "the fifth cell (food or water) keeps the pitch")
    T.eq(row.zoneText.width, 200, "the zone column is tightened while still carrying the longest zone names")
    T.eq(row.noteText.points[1][4], 766, "the note column follows the five cells")
    T.eq(row.noteText.width, 322, "the note column absorbs the tightened zone column and keeps room for the rating column")
    T.eq(row.noteText.points[1][5], 0, "the note shares the row's vertical centre")
    T.eq(row.ratingIcon.points[1][4], 1088, "the rating column keeps room for its text before the favorite toggle")
    T.eq(row.ratingIcon.points[1][5], -5, "the rating icon centers on the row")
    T.eq(row.favButton.points[1][4], 1180, "the favorite toggle sits past the rating text")
    T.eq(#ui.findHeaders, 6, "the column headers are back")
    T.eq(ui.findHeaders[1].text, "Driver", "the first column header is Driver")
    T.eq(ui.findHeaders[1].points[1][5], -72, "the headers sit on the header band")
    T.eq(ui.findHeaderDivider.points[1][5], -88, "the divider sits below the headers")
    T.ok(ui.findSectionHeaders[1] and ui.findSectionHeaders[1].shown, "a section header renders above the first group")
    T.clean(world)
end)
T.test("F3: section headers group In your zone above Elsewhere", function()
    local world = T.newWorld()
    local client = world:addClient("Solo") -- zone: Stormwind City
    T.settle(world)
    local ui = H.openWindow(client)
    H.injectListings(client, {
        { name = "Here Mage", zone = "Stormwind City", prices = { SW = 5 } },
        { name = "Away Mage", zone = "Ironforge", prices = { IF = 2 } },
    })
    ui:Refresh()
    T.eq(ui.findSectionHeaders[1].text, "In your zone (1)", "the local group heads the list")
    T.eq(ui.findSectionHeaders[2].text, "Elsewhere (1)", "the away group follows")
    T.eq(ui.driverRows[1].nameText.text:find("Here Mage", 1, true) and true or false, true, "the local driver renders first")
    T.eq(ui.driverRows[2].nameText.text:find("Away Mage", 1, true) and true or false, true, "the away driver renders second")
    T.clean(world)
end)
T.test("driver list scales past the old seven-row cap through the scroll area", function()
    -- Any listing count must be reachable. With
    -- the old fixed pool of MaxVisibleMages rows the 8th listing had no row
    -- at all, so this test fails before the scroll-area fix.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = H.openWindow(client)

    -- ROW_PITCH and VIEWPORT mirror the Request a Ride tab geometry in UI/MainFrame
    -- (LIST_VIEWPORT grew 176 -> 280 with the 860x600 window, then 280 -> 262
    -- with the note line, then 262 -> 340 with the resize).
    local ROW_PITCH, VIEWPORT, HEADER = 30, 353, 28
    local function manyNames(count)
        local list = {}
        for index = 1, count do list[#list + 1] = { name = "Mage" .. index, prices = { SW = 5 } } end
        return list
    end
    local function rangeFor(count)
        local range = count * ROW_PITCH + HEADER - VIEWPORT
        return range > 0 and range or 0
    end

    -- The fails-before case: the 12th listing overflows the viewport.
    H.injectListings(client, manyNames(12))
    ui:Refresh()
    local eighth = ui.driverRows[12]
    T.ok(eighth, "the 12th listing gets a row (the old seven-row cap hid it)")
    T.ok(eighth.shown, "the 12th row is visible")
    local found12 = false
    for _, row in ipairs(ui.driverRows) do
        if row.nameText.text:find("Mage12", 1, true) then found12 = true end
    end
    T.ok(found12, "some row names its 12th driver (sort order is not insertion order)")
    T.ok(ui.driverScroll, "the driver list lives in a scroll frame")
    T.ok(ui.driverScroll.mouseWheelEnabled, "wheel dispatch is enabled once at creation")
    T.eq(ui.driverScrollChild.height, 12 * ROW_PITCH + HEADER, "scroll child spans every row and its header")
    T.eq(ui.driverScroll:GetDerivedScrollRange(), rangeFor(12), "range is child minus viewport")
    T.ok(ui.driverScrollBar:IsShown(), "the bar shows when the list overflows")

    -- 50 listings: every row exists and is shown; the offset spans the range.
    H.injectListings(client, manyNames(50))
    ui:Refresh()
    T.ok(ui.driverRows[50] and ui.driverRows[50].shown, "row 50 exists and is shown")
    T.eq(ui.driverScrollChild.height, 50 * ROW_PITCH + HEADER, "child spans 50 rows and its header")
    T.eq(ui.driverScroll:GetDerivedScrollRange(), rangeFor(50), "range covers 50 rows")

    -- One wheel notch pans by the pan extent, clamped to the range.
    ui.driverScroll:RunScript("OnMouseWheel", -1)
    T.ok(ui.driverScroll:GetDerivedScrollOffset() > 0, "one notch scrolls down")
    T.ok(ui.driverScroll:GetDerivedScrollOffset() <= rangeFor(50), "the notch stays inside the range")
    local guard = 0
    while ui.driverScroll:GetScrollPercentage() < 1 and guard < 200 do
        ui.driverScroll:RunScript("OnMouseWheel", -1)
        guard = guard + 1
    end
    T.eq(ui.driverScroll:GetScrollPercentage(), 1, "the wheel reaches the end")
    T.eq(ui.driverScroll:GetDerivedScrollOffset(), ui.driverScroll:GetDerivedScrollRange(), "the end offset equals the range")
    ui.driverScroll:RunScript("OnMouseWheel", 1)
    T.ok(ui.driverScroll:GetScrollPercentage() < 1, "wheel up scrolls back")

    -- Shrink: the offset clamps to the new range and spare rows hide.
    H.injectListings(client, manyNames(3))
    ui:Refresh()
    T.eq(ui.driverScroll:GetScrollPercentage(), 0, "offset clamps to zero when the list shrinks")
    T.eq(ui.driverScroll:GetDerivedScrollRange(), 0, "three rows fit without scrolling")
    T.ok(not ui.driverScrollBar:IsShown(), "the bar hides when the list fits again")
    T.ok(ui.driverRows[4] and not ui.driverRows[4].shown, "spare row 4 stays pooled but hidden")

    -- 1 and 120 listings (the spec's 1 and 100+ cases).
    H.injectListings(client, manyNames(1))
    ui:Refresh()
    T.ok(ui.driverRows[1].shown and ui.driverRows[1].nameText.text:find("Mage1", 1, true), "single listing renders")
    H.injectListings(client, manyNames(120))
    ui:Refresh()
    T.ok(ui.driverRows[120] and ui.driverRows[120].shown, "row 120 exists and is shown")
    T.eq(ui.driverScroll:GetDerivedScrollRange(), rangeFor(120), "range covers 120 rows")
    T.clean(world)
end)

