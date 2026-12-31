-- Offline harness for MuberX's test suite.
--
-- Fakes the WoW Forever environment MuberX actually touches: one client env per
-- simulated player, frames and controls, a C_Timer pump, C_ChatInfo addon
-- messages with validation and delivery, and the small channel API surface
-- Transport uses. Nothing here talks to a real client or network.
--
-- Test files receive this table via varargs: `local T = ...`.
--
-- Public surface:
-- T.test(name, fn) register a test
-- T.eq(actual, expected)
-- T.ok(value, message)
-- T.newWorld() fresh world; T.settle/clean drive it
-- world:addClient(name, opts)
-- T.settle(world) advance until the queue drains
-- T.clean(world) no errors, no violations, packets within protocol cap
-- world:advance(seconds)
-- world:after(seconds, fn)
-- world:visibleTexts()

local harness = {}
local tests = {}
local worldStack = {}

-- Fixed offset so env.time() models the Unix epoch while env.GetTime() stays
-- a boot clock, like the real client (see the clock definitions below).

local function Fail(message, level)
    error(message, (level or 2) + 1)
end

function harness.test(name, fn)
    tests[#tests + 1] = { Name = name, Fn = fn }
end
harness.tests = tests

function harness.eq(actual, expected)
    if actual ~= expected then
        Fail("expected " .. tostring(expected) .. ", got " .. tostring(actual), 3)
    end
    return actual
end

function harness.ok(value, message)
    if not value then Fail(message or "expected truthy value", 3) end
    return value
end

-- The environment is built by part files loaded in order against this
-- shared context table: H.Fail, H.worldMeta, H.clientMeta, H.frameMeta,
-- H.InstallScrollFrame and H.NewClient flow between them. run.lua still
-- gets the single assembled harness table back from this file.
local H = { harness = harness, Fail = Fail }

local here = tostring(debug.getinfo(1, "S").source):gsub("^@", "")
    :match("^(.*)[/\\][^/\\]*$") or "."
for _, part in ipairs({ "harness_world.lua", "harness_scroll.lua",
    "harness_scrollbox.lua", "harness_searchbox.lua", "harness_client.lua",
    "harness_methods.lua", "harness_rect.lua" }) do
    local chunk = assert(loadfile(here .. "/" .. part), "cannot load harness part " .. part)
    chunk(H)
end

return harness
