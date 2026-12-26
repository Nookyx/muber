-- The harness must reject calls the real client rejects, or a bug
-- passes every offline test and crashes in game. These tests pin the
-- two API-surface facts that caused the Modern appearance crashes:
-- "PUSHED" is not a frame draw layer, and SetTextColor belongs to
-- FontString/EditBox, not to Button.

local T = ...

T.test("harness strictness: CreateTexture rejects a non-layer draw layer", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = client.env.Muber.UI
    ui:Show()
    local ok, err = pcall(function()
        ui.frame:CreateTexture(nil, "PUSHED")
    end)
    T.eq(ok, false, "CreateTexture with layer PUSHED errors like the client")
    T.ok(tostring(err):find("PUSHED", 1, true), "error names the bad layer")
    local okValid = pcall(function()
        ui.frame:CreateTexture(nil, "ARTWORK")
    end)
    T.eq(okValid, true, "CreateTexture with a real layer still works")
    T.clean(world)
end)

T.test("harness strictness: SetTextColor is FontString-only, not a Button method", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = client.env.Muber.UI
    ui:Show()
    local button = ui.tabs.find.button
    local ok = pcall(function() button:SetTextColor(1, 1, 1) end)
    T.eq(ok, false, "Button:SetTextColor errors like the client")
    local okFont = pcall(function() button:GetFontString():SetTextColor(1, 1, 1) end)
    T.eq(okFont, true, "the button's FontString takes SetTextColor")
    T.clean(world)
end)
