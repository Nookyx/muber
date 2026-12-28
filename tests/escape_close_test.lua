-- ESC-close tests: the main window registers its frame name in
-- UISpecialFrames so the client's ESC handling hides it instead of
-- opening the game menu.

local T = ...

local function countRegistered(env, name)
    local count = 0
    for _, entry in ipairs(env.UISpecialFrames or {}) do
        if entry == name then count = count + 1 end
    end
    return count
end

T.test("shown main window is registered in UISpecialFrames for ESC", function()
    local world = T.newWorld()
    local driver = world:addClient("M", { spells = { 10059, 11416, 11419 } })
    T.settle(world)

    driver.env.SlashCmdList.MUBER("")
    local ui = driver.env.Muber.UI
    T.ok(ui.frame and ui.frame:IsShown(), "window is shown")
    T.eq(countRegistered(driver.env, ui.frame:GetName()), 1,
        "frame name registered exactly once for ESC")
    T.clean(world)
end)

T.test("re-showing the window does not duplicate the ESC registration", function()
    local world = T.newWorld()
    local driver = world:addClient("M", { spells = { 10059, 11416, 11419 } })
    T.settle(world)

    driver.env.SlashCmdList.MUBER("")
    local ui = driver.env.Muber.UI
    ui.frame:Hide()
    driver.env.SlashCmdList.MUBER("")
    T.ok(ui.frame:IsShown(), "window re-shown")
    T.eq(countRegistered(driver.env, ui.frame:GetName()), 1,
        "ESC registration stays single after a hide and re-show")
    T.clean(world)
end)

T.test("missing UISpecialFrames global does not break opening the window", function()
    local world = T.newWorld()
    local driver = world:addClient("M", { spells = { 10059, 11416, 11419 } })
    T.settle(world)

    driver.env.UISpecialFrames = nil
    driver.env.SlashCmdList.MUBER("")
    local ui = driver.env.Muber.UI
    T.ok(ui.frame and ui.frame:IsShown(), "window opens without UISpecialFrames")
    T.clean(world)
end)
