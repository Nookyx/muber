-- Collapsible section headers: the Find zone groups and the
-- Offer Rides Accepted/Pending groups use the shipped list-header
-- button (ListHeaderVisualTemplate + ListHeaderMixin, the profession
-- category header's pieces), 25px tall in the existing 28px pitch,
-- gold title, runtime-only collapse state.

local T, H = ...

local function openFind(world)
    local client = world:addClient("Solo") -- zone: Stormwind City
    T.settle(world)
    return client, H.openWindow(client)
end

local function injectFind(client)
    H.injectListings(client, {
        { name = "Here One", zone = "Stormwind City", prices = { SW = 1 } },
        { name = "Here Two", zone = "Stormwind City", prices = { SW = 2 } },
        { name = "Away One", zone = "Thunder Bluff", prices = { SW = 1 } },
    })
end

T.test("Find headers are shipped list headers, expanded by default", function()
    local world = T.newWorld()
    local client, ui = openFind(world)
    injectFind(client)
    ui:Refresh()
    local header = ui.findSectionHeaders[1]
    T.eq(header.kind, "Button", "the section header is a button, not a label")
    T.eq(header.template, "ListHeaderVisualTemplate", "the header uses the shipped list-header template")
    T.eq(header.isCollapsible, true, "the header is collapsible")
    T.eq(header.height, 25, "the header control is the profession template's 25px")
    T.eq(header.CollapseButton.Icon.atlas, "common-button-list-minus", "an expanded header shows the minus atlas")
    T.eq(header.ButtonText.textColor[1], client.env.MuberX.Constants.GoldColor[1], "the header title keeps the gold convention")
    T.eq(header.ButtonText.fontObject, "GameFontNormal", "the header title uses the column-header font")
    T.eq(header.normalFontObject, "GameFontNormal", "the normal font object uses the column-header font")
    T.eq(header.highlightFontObject, "GameFontNormal", "hover keeps the column-header font instead of the template default")
    T.eq(ui.driverScrollChild.height, 2 * 28 + 3 * 30, "both groups lay out at their pitches")
    T.clean(world)
end)

T.test("collapsing a Find group hides only its rows and flips the icon", function()
    local world = T.newWorld()
    local client, ui = openFind(world)
    injectFind(client)
    ui:Refresh()
    ui.findSectionHeaders[1]:RunScript("OnClick", "LeftButton")
    local header = ui.findSectionHeaders[1]
    T.eq(header.collapsed, true, "the click collapses the group")
    T.eq(header.CollapseButton.Icon.atlas, "common-button-list-plus", "a collapsed header shows the plus atlas")
    T.eq(header.text, "In your zone (2)", "the collapsed header still counts its group")
    T.eq(ui.driverScrollChild.height, 2 * 28 + 30, "only the away row remains laid out")
    T.ok(not ui.driverRows[2].shown, "the second pooled row hides when its group collapses")
    header:RunScript("OnClick", "LeftButton")
    T.eq(header.collapsed, false, "a second click re-expands the group")
    T.eq(header.CollapseButton.Icon.atlas, "common-button-list-minus", "re-expanding restores the minus atlas")
    T.eq(ui.driverScrollChild.height, 2 * 28 + 3 * 30, "all rows lay out again")
    T.clean(world)
end)

T.test("Find collapse state survives a refresh with new listings", function()
    local world = T.newWorld()
    local client, ui = openFind(world)
    injectFind(client)
    ui:Refresh()
    ui.findSectionHeaders[1]:RunScript("OnClick", "LeftButton")
    H.injectListings(client, {
        { name = "Here Three", zone = "Stormwind City", prices = { SW = 3 } },
        { name = "Away Two", zone = "Thunder Bluff", prices = { SW = 2 } },
    })
    ui:Refresh()
    T.eq(ui.findSectionHeaders[1].collapsed, true, "the group stays collapsed across refreshes")
    T.eq(ui.driverScrollChild.height, 2 * 28 + 30, "new here listings stay hidden under the collapsed header")
    T.clean(world)
end)

local function injectRequest(db, rider, portalCode, price, status)
    db.incoming[#db.incoming + 1] = {
        rider = rider, portalCode = portalCode, price = price or 0,
        status = status or "New", created = 0,
    }
end

local function openDriver(world)
    local client = world:addClient("Solo", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = H.openWindow(client)
    ui:SelectTab("offerRides")
    return client, ui
end

T.test("Offer Rides headers collapse independently", function()
    local world = T.newWorld()
    local client, ui = openDriver(world)
    injectRequest(client.env.MuberXDB, "Pending Rider", "SW", 3, "New")
    injectRequest(client.env.MuberXDB, "Accepted Rider", "SW", 5, "Accepted")
    ui:Refresh()
    local accepted, pending = ui.requestSectionHeaders[1], ui.requestSectionHeaders[2]
    T.eq(accepted.kind, "Button", "the Accepted header is a button")
    T.eq(accepted.isCollapsible, true, "the Accepted header is collapsible")
    T.eq(ui.requestScrollChild.height, 4 * 28, "both headers and rows lay out")
    accepted:RunScript("OnClick", "LeftButton")
    T.eq(accepted.collapsed, true, "the click collapses Accepted")
    T.eq(ui.requestScrollChild.height, 3 * 28, "only the pending row remains laid out")
    T.ok(pending.shown, "the Pending header still shows under the collapsed block")
    T.ok(ui.requestRows[1].shown, "the pending row still shows")
    pending:RunScript("OnClick", "LeftButton")
    T.eq(ui.requestScrollChild.height, 2 * 28, "both groups collapsed leaves only the headers")
    accepted:RunScript("OnClick", "LeftButton")
    T.eq(ui.requestScrollChild.height, 3 * 28, "re-expanding Accepted lays its row back out")
    T.clean(world)
end)

T.test("Modern headers are flat, not the Blizzard list-header template", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { db = { settings = { appearance = "Modern" } } })
    T.settle(world)
    client.env.SlashCmdList.MUBERX("")
    local ui = client.env.MuberX.UI
    injectFind(client)
    ui:Refresh()
    local header = ui.findSectionHeaders[1]
    T.eq(header.kind, "Button", "the Modern header is a button")
    T.eq(header.template, nil, "the Modern header uses no Blizzard template")
    T.eq(header.isCollapsible, true, "the Modern header is collapsible")
    T.eq(header.height, 25, "the Modern header keeps the 25px height")
    T.eq(header.collapseIcon.layer, "OVERLAY", "the Modern collapse icon draws above the state fill")
    T.ok(header.collapseIcon.shown, "the Modern collapse icon shows without pressing")
    T.eq(header.collapseIcon.atlas, "common-button-list-minus", "an expanded Modern header shows the minus icon")
    T.ok(header._normalTex and header._normalTex.colorTexture, "the Modern header has a flat color fill")
    T.eq(header.ButtonText, nil, "the Modern header has no template ButtonText")
    T.eq(header:GetFontString().justifyH, "LEFT", "the Modern header label is left-aligned like Classic")
    header:RunScript("OnClick", "LeftButton")
    T.eq(header.collapsed, true, "the click collapses the group")
    T.eq(header.collapseIcon.atlas, "common-button-list-plus", "a collapsed Modern header shows the plus icon")
    T.eq(ui.driverScrollChild.height, 2 * 28 + 30, "only the away row remains laid out")
    T.clean(world)
end)

T.test("headers are collapsible when the template name is not a Lua global", function()
    -- In the real client a virtual template is a registry entry, not a
    -- global: only the mixins are globals. The availability check must
    -- not probe for a template global or every header falls back.
    local world = T.newWorld()
    local client = world:addClient("Solo")
    client.env.ListHeaderVisualTemplate = nil
    T.settle(world)
    local ui = H.openWindow(client)
    injectFind(client)
    ui:Refresh()
    local header = ui.findSectionHeaders[1]
    T.eq(header.kind, "Button", "the header is a button without a template global")
    T.eq(header.isCollapsible, true, "the header is collapsible without a template global")
    header:RunScript("OnClick", "LeftButton")
    T.eq(header.collapsed, true, "the click collapses the group without a template global")
    T.clean(world)
end)

