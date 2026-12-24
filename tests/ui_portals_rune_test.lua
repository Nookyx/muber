-- My Portals header: the Rune of Portals bag count and the item's own icon.
-- The count is read live (C_Item.GetItemCount) and the icon from the item
-- itself (C_Item.GetItemInfoInstant); both are guarded, so a failed read
-- degrades to 0 with no icon rather than an error.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 } -- Portal: SW, IF, DN
local RUNE_ID = 17032
local RUNE_ICON = "Interface\\Icons\\INV_Misc_Rune_01" -- the harness's fake icon

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

T.test("the My Portals header shows the Rune of Portals bag count and icon", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", {
        spells = ALLIANCE_MAGE_SPELLS,
        itemCounts = { [RUNE_ID] = 3 },
    })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    T.eq(ui.runeCountLabel.text, "3", "the header shows the bag count")
    T.eq(ui.runeNameLabel.text, "Rune of Portals:", "the count carries its coloned name label, the addon's label-value convention (MUB-65)")
    T.ok(ui.runeNameLabel.textColor[1] == 1 and ui.runeNameLabel.textColor[2] == 1,
        "the name label reads white")
    -- MUB-90 tiers the count: 1-3 runes read in the shared gold, the
    -- "plenty in reserve" band.
    local gold = client.env.Muber.Constants.GoldColor
    T.eq(ui.runeCountLabel.textColor[1], gold[1], "a 1-3 count reads the gold red (MUB-90)")
    T.eq(ui.runeCountLabel.textColor[2], gold[2], "a 1-3 count reads the gold green (MUB-90)")
    T.eq(ui.runeCountLabel.textColor[3], gold[3], "a 1-3 count reads the gold blue (MUB-90)")
    T.ok(ui.runeIcon.shown, "the rune icon shows")
    T.eq(ui.runeIcon.texture, RUNE_ICON, "the icon is the item's own art")
    T.clean(world)
end)

T.test("the rune count reads zero when the mage carries none", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    T.eq(ui.runeCountLabel.text, "0", "no runes reads 0")
    -- MUB-65: the empty bag reads in the dusty-rose disconnect red.
    T.eq(ui.runeCountLabel.textColor[1], 0.8, "a zero count reads cc7777 red")
    T.ok(ui.runeIcon.shown, "the icon still shows at a zero count")
    T.clean(world)
end)

T.test("the rune icon hides when the item art cannot be resolved", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", {
        spells = ALLIANCE_MAGE_SPELLS,
        itemCounts = { [RUNE_ID] = 5 },
        noItemIcons = true,
    })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    T.eq(ui.runeCountLabel.text, "5", "the count still reads with no icon")
    -- MUB-90: 4+ runes read white, the abundant band.
    T.eq(ui.runeCountLabel.textColor[1], 1, "a 4+ count reads white (MUB-90)")
    T.ok(not ui.runeIcon.shown, "the icon hides when the art is unresolvable")
    T.clean(world)
end)

T.test("the rune count survives a missing item API", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    -- Strip the C_Item fake entirely: the guarded read must degrade to 0
    -- with no icon instead of erroring the tab refresh.
    client.env.C_Item = nil
    local ui = openWindow(client)
    ui:SelectTab("portals")

    T.eq(ui.runeCountLabel.text, "0", "a missing item API reads 0")
    T.ok(not ui.runeIcon.shown, "a missing item API hides the icon")
    T.clean(world)
end)