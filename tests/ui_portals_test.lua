-- My Portals tab tests: the offering toggle and state line, the Muber
-- Eats offer rows, and the separation between the Find request row and
-- the My Portals offer row. Price boxes live in
-- ui_portals_pricing_test.lua, row and band layout in
-- ui_portals_layout_test.lua, and incoming requests in
-- ui_portals_incoming_test.lua.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 } -- Portal: SW, IF, DN

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

-- Own-faction portals in Constants order (Alliance: SW, IF, DN).
local function ownPortals(client)
    local result = {}
    for _, portal in ipairs(client.env.Muber.Portals) do
        if portal.faction == client.env.Muber.Util.Faction() then result[#result + 1] = portal end
    end
    return result
end

-- Inject listings directly (the beacon path is covered by the network
-- tests), replacing any previous injections so each scenario starts clean;
-- each needs a fresh `seen` so TTL pruning keeps them.
local function injectListings(client, listings)
    local NS = client.env.Muber
    local Util = NS.Util
    NS.State.listings = {}
    for _, listing in ipairs(listings) do
        local entry = {}
        for key, value in pairs(listing) do entry[key] = value end
        entry.name = listing.name
        entry.zone = listing.zone or "Stormwind City"
        entry.seen = Util.Now()
        NS.State.listings[Util.NameKey(listing.name)] = entry
    end
end

local function injectRequest(db, customer, portalCode, price)
    db.incoming[#db.incoming + 1] = {
        customer = customer, portalCode = portalCode, price = price or 0,
        status = "New", created = 0,
    }
end

-- ---------------------------------------------------------------------------
-- My Portals tab
-- ---------------------------------------------------------------------------

T.test("the offering toggle flips the service state and its label", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    T.eq(ui.onlineButton.text, "Start offering")
    T.ok(ui.onlineButton.enabled, "Start offering is live while portals are learned and selected")
    T.ok(ui.portalStateLabel.text:find("NOT OFFERING", 1, true), "state label starts NOT OFFERING")
    T.ok(ui.portalStateLabel.text:find("cc7777", 1, true),
        "NOT OFFERING uses the dusty rose: " .. ui.portalStateLabel.text)
    ui.onlineButton:RunScript("OnClick")
    T.eq(client.env.MuberDB.online, true)
    T.eq(ui.onlineButton.text, "Stop offering")
    T.ok(ui.portalStateLabel.text:find("OFFERING", 1, true) and not ui.portalStateLabel.text:find("NOT", 1, true),
        "state label switches to OFFERING: " .. ui.portalStateLabel.text)
    T.ok(ui.portalStateLabel.text:find("78c778", 1, true), "OFFERING uses the soft green")
    ui.onlineButton:RunScript("OnClick")
    T.eq(client.env.MuberDB.online, false)
    T.eq(ui.onlineButton.text, "Start offering")
    T.clean(world)
end)

T.test("F7: the state line counts the enabled portals", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")
    T.ok(ui.portalStateLabel.text:find("(3 portals)", 1, true),
        "the state line counts the enabled portals: " .. ui.portalStateLabel.text)
    T.clean(world)
end)

T.test("the state label hints at learned portals when none are known", function()
    local world = T.newWorld()
    local client = world:addClient("Solo") -- no portal spells at all
    T.settle(world)
    local ui = openWindow(client)
    ui:SelectTab("portals")

    T.ok(ui.portalStateLabel.text:find("check a learned portal below", 1, true),
        "the no-learned-portals hint shows: " .. ui.portalStateLabel.text)
    -- with nothing learned and nothing selected there is nothing to
    -- offer, so the button disables; : the native disabled grey-out is
    -- the only disabled cue. The OnClick guard stays as defense on top.
    T.eq(ui.onlineButton.enabled, false, "Start offering is disabled with nothing to offer")
    T.ok(ui.onlineButton.alpha == nil or ui.onlineButton.alpha == 1,
        "the disabled button keeps the native grey-out, no alpha dimming")
    ui.onlineButton:RunScript("OnClick")
    T.eq(client.env.MuberDB.online, false, "the disabled button refuses the click as defense")
    T.eq(ui.onlineButton.text, "Start offering", "the refused click leaves the label alone")
    T.clean(world)
end)

-- service, the rider requests them alongside the portal.

T.test("My Portals Muber Eats rows offer food and water with a price", function()
    local world = T.newWorld()
    local mage = world:addClient("A", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(mage)
    ui:SelectTab("portals")

    -- Both rows exist, unchecked, with empty price boxes (0 = free once the
    -- offer stands). The offer checks carry the offer* prefix: the Find tab
    -- owns the bare foodCheck/waterCheck names for the request row, and the
    -- mage client builds both tabs, so the two rows cannot share widget
    -- names. Each row also carries a green FREE marker that replaces the "g"
    -- suffix while the offer stands and its price reads free.
    T.ok(ui.offerFoodCheck and ui.foodEdit, "the food row widgets exist")
    T.ok(ui.offerWaterCheck and ui.waterEdit, "the water row widgets exist")
    T.ok(ui.foodFreeLabel and ui.waterFreeLabel, "the free markers exist")
    T.eq(ui.offerFoodCheck:GetChecked(), false, "food starts unchecked")
    T.eq(ui.offerWaterCheck:GetChecked(), false, "water starts unchecked")
    T.eq(ui.foodEdit:GetText(), "", "the food price box starts empty")
    T.eq(ui.waterEdit:GetText(), "", "the water price box starts empty")
    T.eq(ui.foodFreeLabel.shown, false, "no FREE marker while food is unoffered")
    T.eq(ui.foodGLabel.shown, true, "the food g suffix shows while unoffered")
    T.eq(ui.waterFreeLabel.shown, false, "no FREE marker while water is unoffered")
    T.eq(ui.waterGLabel.shown, true, "the water g suffix shows while unoffered")

    -- Checking food offers it; an empty box falls back to the eats
    -- default price (1g), so the "g" suffix stays and no FREE marker
    -- shows. A 0 eats default swaps in the green FREE marker.
    ui.offerFoodCheck:RunScript("OnClick")
    T.eq(mage.env.MuberDB.offerFood, true, "checking offers food")
    T.eq(mage.env.MuberDB.foodPrice, "", "an empty box stays empty and uses the default")
    T.eq(ui.offerFoodCheck:GetChecked(), true, "the refresh re-syncs the check")
    T.eq(ui.foodFreeLabel.shown, false, "a default-priced offer shows no FREE marker")
    T.eq(ui.foodGLabel.shown, true, "the g suffix stays for a default-priced offer")
    ui.eatsDefaultEdit:SetText("0")
    ui.eatsDefaultEdit:RunScript("OnEditFocusLost")
    T.eq(ui.foodFreeLabel.shown, true, "the FREE marker shows at a 0 eats default")
    T.eq(ui.foodGLabel.shown, false, "the g suffix yields to the FREE marker")
    ui.eatsDefaultEdit:SetText("1")
    ui.eatsDefaultEdit:RunScript("OnEditFocusLost")

    -- Typing a price commits on focus loss; the raw sanitized text stores
    -- (not the FormatGold rendering), so "2.5" never becomes "2.50". The
    -- priced offer returns the "g" suffix.
    ui.foodEdit:SetText("5")
    ui.foodEdit:RunScript("OnEditFocusLost")
    T.eq(mage.env.MuberDB.foodPrice, "5", "the typed price commits")
    T.eq(ui.foodEdit.lastText, "5", "lastText stays in sync")
    T.eq(ui.foodFreeLabel.shown, false, "the FREE marker hides for a priced offer")
    T.eq(ui.foodGLabel.shown, true, "the g suffix returns for a priced offer")

    -- Unchecking withdraws the offer but keeps the price string; rechecking
    -- restores it unchanged. The FREE marker only ever rides a standing
    -- offer, so it stays hidden while withdrawn.
    ui.offerFoodCheck:RunScript("OnClick")
    T.eq(mage.env.MuberDB.offerFood, false, "unchecking withdraws the offer")
    T.eq(mage.env.MuberDB.foodPrice, "5", "the price string survives")
    T.eq(ui.foodFreeLabel.shown, false, "the FREE marker hides with the withdrawn offer")
    ui.offerFoodCheck:RunScript("OnClick")
    T.eq(mage.env.MuberDB.offerFood, true, "rechecking restores the offer")
    T.eq(mage.env.MuberDB.foodPrice, "5", "the restored offer keeps its price")
    T.eq(ui.foodFreeLabel.shown, false, "the restored priced offer shows no FREE marker")

    -- The water mirrors with its own switch and box.
    ui.offerWaterCheck:RunScript("OnClick")
    T.eq(mage.env.MuberDB.offerWater, true, "checking offers water")
    T.eq(mage.env.MuberDB.waterPrice, "", "an empty water box stays empty and uses the default")
    T.eq(ui.waterFreeLabel.shown, false, "a default-priced water offer shows no FREE marker")
    T.eq(ui.waterGLabel.shown, true, "the water g suffix stays for a default-priced offer")
    ui.waterEdit:SetText("2.5")
    ui.waterEdit:RunScript("OnEditFocusLost")
    T.eq(mage.env.MuberDB.waterPrice, "2.5", "the raw price text stores")
    T.eq(ui.waterFreeLabel.shown, false, "the water FREE marker hides for a priced offer")
    T.clean(world)
end)

T.test("the Find request row and the My Portals offer row own separate widgets", function()
    local world = T.newWorld()
    local mage = world:addClient("M", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(mage)

    -- Structural: the Find request row owns find-prefixed icon/label handles.
    -- Before the fix both tabs wrote the same four handles (foodIcon,
    -- foodLabel, waterIcon, waterLabel); the My Portals build, running last,
    -- left those pointing at its own widgets and orphaned the Find ones.
    T.ok(ui.findFoodIcon and ui.findFoodLabel and ui.findWaterIcon and ui.findWaterLabel,
        "the Find request row owns findFoodIcon/findFoodLabel/findWaterIcon/findWaterLabel")
    T.ok(ui.findFoodIcon ~= ui.foodIcon and ui.findWaterIcon ~= ui.waterIcon,
        "the Find icons are distinct from the My Portals offer icons")

    -- Behavioral: the harness starts controls hidden, so Show the offer icons
    -- first to model their in-game default (visible). A Find refresh with no
    -- listing selected must not hide them: pre-fix, RefreshFind's hide branch
    -- hid the My Portals widgets through the collided handles, which is the
    -- missing-icons bug the user reported.
    ui.foodIcon:Show()
    ui.waterIcon:Show()
    ui:Refresh()
    T.ok(ui.foodIcon.shown, "the My Portals food offer icon survives a Find refresh with no selection")
    T.ok(ui.waterIcon.shown, "the My Portals water offer icon survives a Find refresh with no selection")
    T.eq(ui.findFoodIcon.shown, false, "the Find food icon stays hidden with no selection")
    T.eq(ui.findWaterIcon.shown, false, "the Find water icon stays hidden with no selection")

    -- The show branch drives the Find widgets: a selected listing that offers
    -- both muberEats shows the Find icons and price labels and leaves the
    -- offer row visible.
    injectListings(mage, { { name = "Mage One", prices = { SW = 5 }, food = "0", water = "2" } })
    ui:Refresh()
    ui.mageRows[1]:RunScript("OnClick")
    T.ok(ui.findFoodIcon.shown, "the Find food icon shows when the listing offers food")
    T.ok(ui.findWaterIcon.shown, "the Find water icon shows when the listing offers water")
    T.ok(ui.findFoodLabel and ui.findFoodLabel.text:find("FREE", 1, true), "the Find food price reads as FREE on the Find label")
    T.ok(ui.findFoodLabel and ui.findFoodLabel.text:find("78c778", 1, true), "the Find food price renders in the soft green")
    T.ok(ui.findWaterLabel and ui.findWaterLabel.text:find("2g", 1, true), "the Find water price reads on the Find label")
    T.ok(ui.foodIcon.shown, "the offer food icon stays visible while the Find row shows")
    T.ok(ui.waterIcon.shown, "the offer water icon stays visible while the Find row shows")
    T.clean(world)
end)

