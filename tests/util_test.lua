-- Player identity utilities under both client name shapes (MUB-2).
-- The nameSplit harness mode models the real Forever shape verified by the
-- 2026-12-18 field probe: UnitName/UnitFullName return (firstname, surname),
-- the realm APIs return empty strings, and GetCurrentRegionName carries EU.
local T = ...

T.test("MUB-2: a Forever-split name yields the full-name key and no realm", function()
    local world = T.newWorld()
    local client = world:addClient("Split", { playerName = "Tinks Ashbourne", nameSplit = true, region = "EU" })
    T.settle(world)

    local util = client.env.Muber.Util
    T.eq(util.PlayerKey(), "tinksashbourne")
    T.ok(util.IsPlayerName("Tinks Ashbourne"), "the full name is recognized as the player")
    T.ok(util.IsPlayerName("Tinks"), "the first name alone is recognized as the player")
    T.eq(util.RealmName(), nil)
    T.eq(util.RegionName(), "EU")
    T.clean(world)
end)

T.test("MUB-2: a realm-carrying client still reports its realm and no region", function()
    -- Regression pin: dropping the UnitFullName realm fallback must not
    -- change behavior on clients that do carry a real realm.
    local world = T.newWorld()
    local client = world:addClient("Realm")
    T.settle(world)

    local util = client.env.Muber.Util
    T.eq(util.RealmName(), "Testrealm")
    T.eq(util.RegionName(), nil)
    T.eq(util.PlayerKey(), "testrealm")
    T.clean(world)
end)