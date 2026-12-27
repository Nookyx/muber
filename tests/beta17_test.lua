-- Beta.17: the rate row names the driver the stars will rate, and
-- the "Rated N/5" fallback reads the newest reviewed ride, not the
-- newest ride overall.

local T = ...

local ALLIANCE_MAGE_SPELLS = { 10059, 11416, 11419 }

local function openWindow(client)
    client.env.SlashCmdList.MUBER("")
    return client.env.Muber.UI
end

local function ride(mage, status, reviewed, rating)
    return { mage = mage, whisperAddress = mage, portalCode = "SW", price = 1,
        status = status, reviewed = reviewed, rating = rating, created = 0 }
end

T.test("beta.17: the rate label names the seeded accepted driver", function()
    local world = T.newWorld()
    local client = world:addClient("Solo", { spells = ALLIANCE_MAGE_SPELLS })
    T.settle(world)
    local ui = openWindow(client)
    client.env.Muber.Seed.Apply()
    T.eq(ui.rateLabel.text, "Rate Seed Mage 2:", "the label names the latest accepted driver")
    T.clean(world)
end)

T.test("beta.17: with several accepted rides the label names the newest unrated one, then the next", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    client.env.MuberDB.outgoing = {
        ride("Test A", "Accepted"),
        ride("Test B", "Accepted"),
    }
    ui:Refresh()
    T.eq(ui.rateLabel.text, "Rate Test A:", "the newest unrated ride leads")
    ui.rateStars[4]:RunScript("OnClick")
    T.settle(world)
    T.eq(client.env.MuberDB.outgoing[1].reviewed, true, "the newest ride is rated first")
    T.eq(ui.rateLabel.text, "Rate Test B:", "the label advances to the next unrated ride")
    T.ok(ui.rateStars[1].shown, "the stars stay up for the next ride")
    T.clean(world)
end)

T.test("beta.17: a newer pending ride does not hide which accepted ride is rateable", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    client.env.MuberDB.outgoing = {
        ride("Test Pending", "Pending"),
        ride("Test Accepted", "Accepted"),
    }
    ui:Refresh()
    T.eq(ui.rateLabel.text, "Rate Test Accepted:", "the label names the accepted ride behind the pending one")
    T.ok(ui.rateStars[1].shown, "the stars show for the accepted ride")
    T.clean(world)
end)

T.test("beta.17: a pending latest ride does not hide a rated older ride", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = openWindow(client)
    client.env.MuberDB.outgoing = {
        ride("Test Pending", "Pending"),
        ride("Test Rated", "Accepted", true, 3),
    }
    ui:Refresh()
    T.ok(ui.rateLabel.shown, "the row shows the rated state")
    T.ok(not ui.rateStars[1].shown, "no stars once everything rateable is rated")
    T.ok(ui.rateRatedLabel.shown, "the rated label shows")
    T.ok(ui.rateRatedLabel.text:find("Rated 3/5", 1, true), "the rated label reads the older reviewed ride")
    T.clean(world)
end)
