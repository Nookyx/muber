-- Offer-form rows pitch uniformly: portal rows, Muber Eats rows,
-- default-price rows and the Driver note row all use the small 4px
-- gap between 24px controls, so the whole form fits inside the
-- Modern offer card with the card clear of the window bottom.

local T, H = ...

T.test("offer-form rows pitch at 28px with 4px gaps on both appearances", function()
    for _, appearance in ipairs({ "Classic", "Modern" }) do
        local world = T.newWorld()
        local client, ui = H.openAppearance(world, appearance, { spells = H.ALLIANCE_MAGE_SPELLS })
        T.eq(ui.portalRows[1].holder.points[1][5], -447, appearance .. ": first portal row")
        T.eq(ui.portalRows[2].holder.points[1][5], -475, appearance .. ": second portal row, one 28px pitch down")
        T.eq(ui.portalRows[3].holder.points[1][5], -503, appearance .. ": third portal row, one pitch down")
        T.eq(ui.portalRows[1].holder.height, 28, appearance .. ": portal row height matches the pitch")
        T.eq(ui.foodIcon.points[1][5], -447, appearance .. ": food row aligns with the first portal row")
        T.eq(ui.waterIcon.points[1][5], -475, appearance .. ": water row one pitch below food")
        T.eq(ui.defaultPriceCoin.points[1][5], -535, appearance .. ": default-price row 4px below the last portal row")
        T.eq(ui.eatsDefaultCoin.points[1][5], -503, appearance .. ": eats default row 4px below the water row")
        T.eq(ui.noteIcon.points[1][5], -563, appearance .. ": Driver note row 4px below the default-price row")
        T.eq(ui.noteEdit.points[1][5], -563, appearance .. ": note box shares the note row")
        T.clean(world)
    end
end)

T.test("the Modern offer card contains the Driver note row and stays inside the window", function()
    local world = T.newWorld()
    local client, ui = H.openAppearance(world, "Modern", { spells = H.ALLIANCE_MAGE_SPELLS })
    T.eq(ui.offerCard.fill.points[1][5], -412, "the card starts above the header top")
    T.eq(ui.offerCard.fill.height, 179, "the card height reaches 4px below the note row")
    T.eq(ui.offerCard.fill.points[1][5] - ui.offerCard.fill.height, -591, "the card bottom sits 4px below the note row bottom")
    T.ok(ui.offerCard.fill.points[1][5] - ui.offerCard.fill.height > -620, "the card bottom stays inside the content")
    T.clean(world)
end)
