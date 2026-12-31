-- Offline harness part: the world methods and public constructors.
-- Loaded by harness.lua against the shared context table H (see there for
-- the assembly and what flows between parts).
local H = ...
local harness = H.harness


function H.worldMeta:addClient(name, opts)
    opts = opts or {}
    local client = H.NewClient(self, name, opts)
    if opts.noInit then return client end

    -- Load production files per TOC order. Paths are TOC-relative; resolve
    -- them against the repo root when the harness knows it.
    local tocFiles = self.tocFiles
    local rootDir = self.rootDir
    for _, path in ipairs(tocFiles) do
        if path:match("%.lua$") then
            local full = (rootDir and rootDir ~= "" and (rootDir .. "/" .. path)) or path
            local chunk, err = loadfile(full)
            if not chunk then error("failed to load " .. full .. ": " .. tostring(err)) end
            setfenv(chunk, client.env)
            local ok, loadErr = pcall(chunk, "MuberX")
            if not ok then
                error("failed to run " .. path .. " in " .. name .. ": " .. tostring(loadErr))
            end
        end
    end

    -- Pre-seed SavedVariables for initialization tests. Database.Initialize runs
    -- on ADDON_LOADED and reads MuberXDB from the client env.
    if opts.db ~= nil then client.env.MuberXDB = opts.db end

    -- Init events. ADDON_LOADED gates on the addon name string.
    self:queueEvent(client, "ADDON_LOADED", "MuberX")
    self:queueEvent(client, "PLAYER_LOGIN")
    self:queueEvent(client, "PLAYER_ENTERING_WORLD")

    return client
end

function H.worldMeta:queueEvent(client, event, ...)
    -- Queue through the pump so event order matches the client's frame flow.
    local args = { ... }
    self.pendingEvents = self.pendingEvents or {}
    self.pendingEvents[#self.pendingEvents + 1] = { at = self.time, client = client, event = event, args = args }
end

function H.worldMeta:flushPendingDeliveries()
    local deliveries = self.pendingDeliveries
    if not deliveries then return end
    local remaining = {}
    for _, delivery in ipairs(deliveries) do
        if delivery.at <= self.time then
            if delivery.systemText then
                delivery.receiver:fire("CHAT_MSG_SYSTEM", delivery.systemText)
                -- Faithful display: the real client shows CHAT_MSG_SYSTEM lines
                -- in the default chat frame unless a registered filter hides
                -- them (ChatFrameOverrides.lua: ProcessMessageEventFilters ->
                -- shouldDiscardMessage -> return true).
                if not delivery.receiver:chatFilterSuppresses("CHAT_MSG_SYSTEM", delivery.systemText) then
                    delivery.receiver:print(delivery.systemText)
                end
            elseif delivery.secretText then
                -- Secret lines bypass the filter pipeline by engine design
                -- (canaccessvalue gate in ChatFrameFilters.lua ApplyFilter):
                -- the event always fires and the line is always displayed.
                delivery.receiver:fire("CHAT_MSG_SYSTEM", delivery.secretText)
                delivery.receiver:print(delivery.secretText.text)
            else
                delivery.receiver:fire("CHAT_MSG_ADDON", unpack(delivery.payload))
            end
        else
            remaining[#remaining + 1] = delivery
        end
    end
    self.pendingDeliveries = remaining
end

function H.worldMeta:flushPendingEvents()
    local events = self.pendingEvents
    if not events then return end
    local remaining = {}
    for _, event in ipairs(events) do
        if event.at <= self.time then
            event.client:fire(event.event, unpack(event.args))
        else
            remaining[#remaining + 1] = event
        end
    end
    self.pendingEvents = remaining
end

local function RunDueTimers(world)
    -- Run every timer whose deadline has arrived, in (time, seq) order,
    -- including timers created during this pass. Repeaters re-arm.
    local guard = 0
    while true do
        local best, bestIndex
        local found = false
        for _, client in pairs(world.clients) do
            for i, timer in ipairs(client.timers) do
                if not timer.cancelled and timer.at <= world.time then
                    if not best or timer.at < best.at or (timer.at == best.at and timer.seq < best.seq) then
                        best, bestIndex, found = timer, i, true
                        best.__client = client
                    end
                end
            end
        end
        if not found then break end
        guard = guard + 1
        if guard > 100000 then error("timer pump exceeded 100000 iterations") end

        local timer = best
        local client = timer.__client
        if timer.repeatDelay then
            if timer.iterations then
                if timer.iterations <= 0 then
                    timer.cancelled = true
                    table.remove(client.timers, bestIndex)
                else
                    timer.iterations = timer.iterations - 1
                    if timer.iterations <= 0 then
                        timer.cancelled = true
                        table.remove(client.timers, bestIndex)
                        local ok, err = pcall(timer.fn)
                        if not ok then world.errors[#world.errors + 1] = { client = client.name, event = "timer", err = tostring(err) } end
                    else
                        timer.at = world.time + timer.repeatDelay
                        local ok, err = pcall(timer.fn)
                        if not ok then world.errors[#world.errors + 1] = { client = client.name, event = "timer", err = tostring(err) } end
                    end
                end
            else
                timer.at = world.time + timer.repeatDelay
                local ok, err = pcall(timer.fn)
                if not ok then world.errors[#world.errors + 1] = { client = client.name, event = "timer", err = tostring(err) } end
            end
        else
            table.remove(client.timers, bestIndex)
            local ok, err = pcall(timer.fn)
            if not ok then world.errors[#world.errors + 1] = { client = client.name, event = "timer", err = tostring(err) } end
        end
    end
end

function H.worldMeta:advance(seconds)
    local target = self.time + (seconds or 0)
    -- Step in small increments so timers and deliveries interleave correctly.
    while self.time < target do
        local step = target - self.time
        if step > 0.1 then step = 0.1 end
        self.time = self.time + step
        for _, client in pairs(self.clients) do
            if client.time < self.time then client.time = self.time end
        end
        RunDueTimers(self)
        self:flushPendingEvents()
        self:flushPendingDeliveries()
    end
    self.time = target
    for _, client in pairs(self.clients) do
        if client.time < self.time then client.time = self.time end
    end
    return self
end

function H.worldMeta:after(seconds, fn)
    self:advance(seconds)
    fn()
    self:advance(0.05)
    return self
end

function H.worldMeta:frame(fn)
    self:advance(0.05)
    fn()
    self:advance(0.05)
    return self
end

function H.worldMeta:visibleTexts(clientName)
    local out = {}
    if clientName then
        local client = self.clients[clientName]
        if not client then return out end
        for _, text in ipairs(client.chatTexts) do out[#out + 1] = text end
        return out
    end
    for _, client in pairs(self.clients) do
        for _, text in ipairs(client.chatTexts) do out[#out + 1] = text end
    end
    return out
end

function H.worldMeta:cleanup()
    for _, client in pairs(self.clients) do
        for _, frame in ipairs(client.frames) do
            frame:UnregisterAllEvents()
        end
        client.timers = {}
    end
    self.pendingEvents = {}
    self.pendingDeliveries = {}
end

-- ---------------------------------------------------------------------------
-- Public constructors
-- ---------------------------------------------------------------------------

function harness.newWorld(opts)
    opts = opts or {}
    local world = setmetatable({
        time = 0,
        clients = {},
        errors = {},
        violations = {},
        tocFiles = opts.tocFiles or harness.tocFiles or {},
        rootDir = opts.rootDir or harness.rootDir,
    }, H.worldMeta)
    return world
end

-- Settle the world: advance until all scheduled one-shot work (timers,
-- events, deliveries) has run, bounded by maxSeconds. Perpetual tickers
-- (the 5s maintenance loop) do not hold settle open; tests that need
-- ticker-driven behavior advance explicitly.
function harness.settle(world, maxSeconds)
    maxSeconds = maxSeconds or 30
    local elapsed = 0
    while elapsed < maxSeconds do
        world:advance(0.5)
        elapsed = elapsed + 0.5
        local pending = (world.pendingEvents and #world.pendingEvents or 0)
            + (world.pendingDeliveries and #world.pendingDeliveries or 0)
        for _, client in pairs(world.clients) do
            for _, timer in ipairs(client.timers) do
                -- Only one-shots due inside this settle window hold it open;
                -- far-future probes (e.g. the 300s listen-only retry) do not.
                if not timer.cancelled and not timer.repeatDelay
                    and timer.at <= world.time + maxSeconds - elapsed then
                    pending = pending + 1
                end
            end
        end
        if pending == 0 and world.time > 0 then break end
    end
    return world
end

function harness.clean(world)
    for _, error in ipairs(world.errors) do
        H.Fail("event error on " .. error.client .. " (" .. error.event .. "): " .. error.err)
    end
    for _, violation in ipairs(world.violations) do
        H.Fail("protocol violation: " .. tostring(violation))
    end
    -- Every addon message must fit the protocol cap.
    for _, client in pairs(world.clients) do
        for _, sent in ipairs(client.sent) do
            local payload = sent[2]
            if #payload > 250 then
                H.Fail("addon message exceeds 250 bytes: " .. #payload)
            end
        end
    end
    return true
end

-- Exposed for tests that want to poke the world directly.
harness._internals = {
    NewClient = H.NewClient,
    RunDueTimers = RunDueTimers,
}

