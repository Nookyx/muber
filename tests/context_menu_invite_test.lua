-- Context-menu Invite by display name: the invite goes to the
-- "First Last" name only, never to a whisper address, a concatenated
-- key, or a hyphenated form, and it defers in combat lockdown like
-- every other invite.
local T, H = ...

T.test("InviteName invites exactly the First Last display name", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    T.ok(client.env.MuberX.Services.InviteName("Threlvastrin Dunquorathen"),
        "a First Last name is invited")
    T.eq(#(client.invites or {}), 1, "one invite goes out")
    T.eq(client.invites[1], "Threlvastrin Dunquorathen", "the invite names the display name verbatim")
    T.clean(world)
end)

T.test("InviteName refuses non-display forms and sends no invite", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    for _, bad in ipairs({ "ThrelvastrinDunquorathen", "Threlvastrin-Dunquorathen", "ThrelvastrinDunquorathen-Realm", "Threlvastrin", "", nil, 42 }) do
        T.eq(client.env.MuberX.Services.InviteName(bad), false,
            "a non First Last form is refused: " .. tostring(bad))
    end
    T.eq(#(client.invites or {}), 0, "no invite goes out for a malformed name")
    T.clean(world)
end)

T.test("InviteName defers in combat lockdown and fires on regen", function()
    local world = T.newWorld()
    local client = world:addClient("Solo")
    T.settle(world)
    client.env.SetInCombatLockdownForTests(true)
    T.ok(client.env.MuberX.Services.InviteName("Test B"), "an invite in combat is accepted and deferred")
    T.eq(#(client.invites or {}), 0, "no invite fires during combat lockdown")
    client.env.SetInCombatLockdownForTests(false)
    client:fire("PLAYER_REGEN_ENABLED")
    T.settle(world)
    T.eq(#(client.invites or {}), 1, "the deferred invite fires when combat ends")
    T.eq(client.invites[1], "Test B", "the deferred invite names the display name")
    T.clean(world)
end)
