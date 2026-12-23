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

-- MUB-24: sub-gold decimal prices. The clamp keeps two decimals instead of
-- flooring, FormatGold renders every price display, and SanitizeGoldText is
-- the edit-box input filter (SetNumeric(true) blocks "." and "," on Forever).
T.test("MUB-24: ClampGold keeps two decimals and clamps the range", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    local util = client.env.Muber.Util
    T.eq(util.ClampGold(5), 5, "whole gold stays whole")
    T.eq(util.ClampGold(0.5), 0.5, "a sub-gold price survives")
    T.eq(util.ClampGold("0.50"), 0.5, "a numeric string parses")
    T.eq(util.ClampGold(3.756), 3.76, "a third decimal rounds")
    T.eq(util.ClampGold(1.004), 1, "a fraction below half a cent rounds down")
    T.eq(util.ClampGold(-1), 0, "negative prices clamp to zero")
    T.eq(util.ClampGold(9.99), 9.99, "the ceiling value passes through")
    T.eq(util.ClampGold(10), 9.99, "a whole gold above the ceiling clamps down")
    T.eq(util.ClampGold(2000000), 9.99, "the ceiling holds")
    T.eq(util.ClampGold("abc", 2), 2, "a non-number falls back")
    T.eq(util.ClampGold(nil, 3), 3, "nil falls back")
    T.clean(world)
end)

T.test("MUB-24: FormatGold renders integers plainly and fractions with two decimals", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    local util = client.env.Muber.Util
    T.eq(util.FormatGold(0), "0")
    T.eq(util.FormatGold(5), "5")
    T.eq(util.FormatGold(1234), "1234")
    T.eq(util.FormatGold(0.5), "0.50")
    T.eq(util.FormatGold(1.25), "1.25")
    T.eq(util.FormatGold(1234.5), "1234.50")
    T.eq(util.FormatGold(nil), "?", "a missing price renders as a placeholder")
    T.clean(world)
end)

T.test("the Muber Eats price rule reads free for empty, zero or unparseable prices", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    local util = client.env.Muber.Util
    T.ok(util.MuberEatsIsFree(""), "an empty price reads free")
    T.ok(util.MuberEatsIsFree(0), "zero reads free")
    T.ok(util.MuberEatsIsFree("abc"), "an unparseable price reads free")
    T.ok(not util.MuberEatsIsFree(5), "a real price is not free")
    T.eq(util.MuberEatsPriceText(0), "free")
    T.eq(util.MuberEatsPriceText(nil), "free")
    T.eq(util.MuberEatsPriceText(5), "5g")
    T.eq(util.MuberEatsPriceText(0.5), "0.50g")
    T.clean(world)
end)

T.test("MUB-24: SanitizeGoldText keeps digits and one dot, at most two decimals", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)

    local util = client.env.Muber.Util
    T.eq(util.SanitizeGoldText("0,50"), "0.50", "a comma decimal normalizes to a dot")
    T.eq(util.SanitizeGoldText("0.50"), "0.50", "a clean decimal passes through")
    T.eq(util.SanitizeGoldText("0..5"), "0.5", "only the first dot survives")
    T.eq(util.SanitizeGoldText("1.2.3"), "1.23", "extra dots are dropped, digits kept")
    T.eq(util.SanitizeGoldText("12.345"), "12.34", "at most two decimals")
    T.eq(util.SanitizeGoldText("ab1c2"), "12", "non-digits are dropped")
    T.eq(util.SanitizeGoldText("12345678"), "12345", "the box holds five characters")
    T.eq(util.SanitizeGoldText("0."), "0.", "a trailing dot stays while typing")
    T.eq(util.SanitizeGoldText(".5"), ".5", "a leading dot stays (tonumber reads 0.5)")
    T.eq(util.SanitizeGoldText(""), "")
    T.eq(util.SanitizeGoldText(nil), "")
    T.clean(world)
end)

T.test("the zone name truncates at the cap and never errors on an overlong zone", function()
    local world = T.newWorld()
    -- A zone far longer than ZoneMaxChars (48): the wire cap must truncate it
    -- cleanly rather than error, and the result must be exactly the cap long.
    local longZone = "The Really Really Long Zone Name That Blows Past Forty Eight Characters Easily"
    T.ok(#longZone > 48, "the fixture zone is longer than the cap")
    local client = world:addClient("Solo", { zone = longZone })
    T.settle(world)
    local util = client.env.Muber.Util
    T.eq(util.ZoneName(), longZone:sub(1, 48), "the zone truncates to the cap")
    T.eq(#util.ZoneName(), 48, "the truncated zone is exactly the cap long")
    T.clean(world)
end)