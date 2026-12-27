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

T.test("harness strictness: kind gates reject wrong-kind calls generally", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    local ui = client.env.Muber.UI
    ui:Show()
    -- A Texture has no checkbox state, a Button has no atlas, an
    -- EditBox has no pushed texture: each must error like the client,
    -- not just the two methods that crashed Modern once.
    local tex = ui.frame:CreateTexture(nil, "ARTWORK")
    T.eq(pcall(function() tex:SetChecked(true) end), false, "Texture:SetChecked errors")
    T.eq(pcall(function() tex:SetAtlas("x") end), true, "Texture:SetAtlas is allowed")
    T.eq(pcall(function() ui.tabs.find.button:SetAtlas("x") end), false, "Button:SetAtlas errors")
    T.eq(pcall(function() ui.findSearchEdit:SetPushedTexture(130871) end), false, "EditBox:SetPushedTexture errors")
    T.eq(pcall(function() ui.findSearchEdit:SetMaxLetters(10) end), true, "EditBox:SetMaxLetters is allowed")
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
    -- The FontString exists only after SetText, and a plain Button
    -- also needs a font object: without SetNormalFontObject the
    -- client renders no label at all.
    local fresh = client.env.CreateFrame("Button", nil, ui.frame)
    T.eq(fresh:GetFontString(), nil, "GetFontString before SetText returns nil")
    fresh:SetText("Test")
    T.eq(fresh:GetFontString(), nil, "a plain Button without a font object renders no label")
    fresh:SetNormalFontObject("GameFontNormal")
    local okFont = pcall(function() fresh:GetFontString():SetTextColor(1, 1, 1) end)
    T.eq(okFont, true, "the button's FontString takes SetTextColor once SetText and a font object are set")
    local templated = client.env.CreateFrame("Button", nil, ui.frame, "UIPanelButtonTemplate")
    templated:SetText("Test")
    T.ok(templated:GetFontString(), "a templated button has its template's font object")
    T.clean(world)
end)
