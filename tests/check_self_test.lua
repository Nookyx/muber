-- Negative tests for tools/check.lua: every check that claims to
-- catch a class of breakage must actually fail on a fixture that
-- carries it. Each fixture root is a minimal project; the runner
-- points check.lua at it through MUBERX_CHECK_ROOT and asserts a
-- non-zero exit plus the expected diagnostic. Fixture roots fail
-- other checks too (no pkgmeta, snapshot, seed tooling), which is
-- fine: only the targeted diagnostic is asserted.

local T = ...

-- Runs check.lua against one fixture root and returns its combined
-- output and exit code.
local function runCheck(fixture)
    local rootDir = T.rootDir
    local cmd = string.format(
        'MUBERX_CHECK_ROOT=%q lua5.1 %q 2>&1; echo "EXIT:$?"',
        rootDir .. "/tests/check_fixtures/" .. fixture,
        rootDir .. "/tools/check.lua")
    local pipe = assert(io.popen(cmd))
    local output = pipe:read("*a")
    pipe:close()
    local code = tonumber(output:match("EXIT:(%d+)")) or -1
    return output, code
end

local function expectFailure(fixture, diagnostic)
    local output, code = runCheck(fixture)
    T.ok(code ~= 0, "check.lua exits non-zero on the " .. fixture .. " fixture: " .. output)
    T.ok(output:find(diagnostic, 1, true),
        "check.lua reports " .. diagnostic .. " on the " .. fixture .. " fixture: " .. output)
end

T.test("check.lua catches load-time API access", function()
    expectFailure("loadtime", "load-time API access (GetTime)")
end)

T.test("check.lua catches a PUSHED draw layer", function()
    expectFailure("pushed", "CreateTexture draw layer")
end)

T.test("check.lua catches a direct .width field read", function()
    expectFailure("width", "direct .width/.height field read")
end)

T.test("check.lua catches a ticket id in a comment", function()
    expectFailure("ticket", "ticket id in code")
end)

T.test("check.lua catches a duplicate TOC entry", function()
    expectFailure("duplicate", "duplicate TOC entry")
end)

T.test("check.lua catches a TOC/Constants version mismatch", function()
    expectFailure("version", "version mismatch")
end)

T.test("check.lua catches a Lua parse error", function()
    expectFailure("parse", "parse error")
end)

T.test("check.lua catches an all-checked verification section", function()
    expectFailure("allchecked", "is all checked")
end)

T.test("check.lua catches a wrapped CHANGELOG entry", function()
    expectFailure("wrapped", "wrapped changelog entry")
end)

T.test("check.lua catches legacy brand identifiers", function()
    expectFailure("legacy", "legacy brand")
end)
