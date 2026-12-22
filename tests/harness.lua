-- Offline harness for Muber's test suite.
--
-- Fakes the WoW Forever environment Muber actually touches: one client env per
-- simulated player, frames and controls, a C_Timer pump, C_ChatInfo addon
-- messages with validation and delivery, and the small channel API surface
-- Transport uses. Nothing here talks to a real client or network.
--
-- Test files receive this table via varargs: `local T = ...`.
--
-- Public surface:
--   T.test(name, fn)      register a test
--   T.eq(actual, expected)
--   T.ok(value, message)
--   T.newWorld()          fresh world; T.settle/clean drive it
--   world:addClient(name, opts)
--   T.settle(world)       advance until the queue drains
--   T.clean(world)        no errors, no violations, packets within protocol cap
--   world:advance(seconds)
--   world:after(seconds, fn)
--   world:visibleTexts()

local harness = {}
local tests = {}
local worldStack = {}

-- Fixed offset so env.time() models the Unix epoch while env.GetTime() stays
-- a boot clock, like the real client (see the clock definitions below).
local EPOCH_OFFSET = 1700000000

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

-- ---------------------------------------------------------------------------
-- World
-- ---------------------------------------------------------------------------

local worldMeta = {}
worldMeta.__index = worldMeta

local clientMeta = {}
clientMeta.__index = clientMeta

local frameMeta = {}
frameMeta.__index = frameMeta

-- Forward declaration: CreateFontString/CreateTexture below build child
-- controls; the constructor itself is defined after the metatable.
local NewControl

function frameMeta:Show() self.shown = true end
function frameMeta:Hide() self.shown = false end
function frameMeta:IsShown() return self.shown and true or false end
function frameMeta:SetShown(shown) self.shown = shown and true or false end
function frameMeta:ClearPoints() self.points = nil end
function frameMeta:ClearAllPoints() self.points = nil end
function frameMeta:SetPoint(point, relativeTo, relPoint, x, y)
    self.points = self.points or {}
    self.points[#self.points + 1] = { point, relativeTo, relPoint, x, y }
end
function frameMeta:SetSize(w, h) self.width, self.height = w, h end
function frameMeta:SetWidth(w) self.width = w end
function frameMeta:SetHeight(h) self.height = h end
function frameMeta:GetWidth() return self.width end
function frameMeta:GetHeight() return self.height end
function frameMeta:SetUserPlaced(placed) self.userPlaced = placed and true or false end
function frameMeta:SetFrameStrata(strata) self.strata = strata end
function frameMeta:SetFrameLevel(level) self.level = level end
function frameMeta:SetAlpha(alpha) self.alpha = alpha end
function frameMeta:EnableMouse(enabled) self.mouseEnabled = enabled and true or false end
function frameMeta:RegisterForDrag(...) self.dragRegisters = (self.dragRegisters or 0) + 1 end
function frameMeta:SetOwner(...) self.owner = true end
function frameMeta:ClearLines() self.lines = {} end
function frameMeta:AddLine(...) self.lines = self.lines or {}; self.lines[#self.lines + 1] = { ... } end
function frameMeta:SetWrapText(text) self.wrappedText = text end

function frameMeta:SetScript(name, fn)
    -- The real client rejects click handlers on FontStrings ("script type not
    -- supported by this object"); hover handlers are fine, so Blizzard's own
    -- AddonList sets OnEnter/OnLeave on FontStrings (AddonList.lua:745). Mirror
    -- the rejection here so a FontString click bug fails the suite instead of
    -- surfacing only on the live client (MUB-15).
    if self.kind == "FontString" and name == "OnClick" then
        error("FontString:SetScript(): Cannot assign script handler for 'onclick' (script type not supported by this object)", 2)
    end
    if name == "OnEvent" then
        self.scripts.OnEvent = fn
        return
    end
    self.scripts[name] = fn
end
function frameMeta:GetScript(name) return self.scripts[name] end
function frameMeta:RunScript(name, ...)
    local fn = self.scripts[name]
    if not fn then return nil end
    return fn(self, ...)
end

function frameMeta:RegisterEvent(event)
    self.registered[event] = true
    local client = self.client
    if client then
        client.registrations[event] = client.registrations[event] or {}
        client.registrations[event][#client.registrations[event] + 1] = self
    end
end
function frameMeta:RegisterUnitEvent(event, ...) self:RegisterEvent(event) end
function frameMeta:UnregisterEvent(event)
    self.registered[event] = nil
    local client = self.client
    if client then
        local list = client.registrations[event]
        if list then
            for i = #list, 1, -1 do
                if list[i] == self then table.remove(list, i) end
            end
        end
    end
end
function frameMeta:UnregisterAllEvents()
    local client = self.client
    for event in pairs(self.registered) do
        if client then
            local list = client.registrations[event]
            if list then
                for i = #list, 1, -1 do
                    if list[i] == self then table.remove(list, i) end
                end
            end
        end
    end
    self.registered = {}
end

function frameMeta:SetNormalTexture(path) self.normalTexture = path end
function frameMeta:SetPushedTexture(path) self.pushedTexture = path end
function frameMeta:SetHighlightTexture(path) self.highlightTexture = path end
function frameMeta:SetDisabledTexture(path) self.disabledTexture = path end
function frameMeta:SetColorTexture(...) self.colorTexture = { ... } end
function frameMeta:SetTexture(path) self.texture = path end
function frameMeta:SetAtlas(atlas) self.atlas = atlas end
function frameMeta:SetNormalAtlas(atlas) self.normalAtlas = atlas end
function frameMeta:RegisterForClicks(...) self.clicksRegistered = { ... } end
function frameMeta:GetText() return self.text end
function frameMeta:SetText(text) self.text = text; self:InvalidateLayout() end
function frameMeta:SetFormattedText(format, ...)
    local text = string.format(tostring(format), ...)
    self.text = text
    return text
end
function frameMeta:GetTextHeight() return 14 end
function frameMeta:GetTextWidth() return #tostring(self.text or "") * 7 end
function frameMeta:SetTextColor(...) self.textColor = { ... } end
function frameMeta:SetFont(...) self.font = { ... } end
function frameMeta:SetFontObject(...) self.fontObject = ... end
function frameMeta:SetJustifyH(justify) self.justifyH = justify end
function frameMeta:SetJustifyV(justify) self.justifyV = justify end
function frameMeta:SetMaxLetters(letters) self.maxLetters = letters end
function frameMeta:SetAutoFocus(focus) self.autoFocus = focus end
function frameMeta:Enable() self.enabled = true end
function frameMeta:Disable() self.enabled = false end
function frameMeta:IsEnabled() return self.enabled and true or false end
function frameMeta:SetEnabled(enabled) self.enabled = enabled and true or false end
function frameMeta:SetMotionScriptsWhileAllowed(allowed) self.motionScripts = allowed and true or false end
function frameMeta:SetClampedToScreen(clamped) self.clamped = clamped and true or false end
function frameMeta:SetToplevel(top) self.toplevel = top and true or false end
function frameMeta:SetIgnoreParentAlpha(alpha) end
function frameMeta:GetParent() return self.parent end
function frameMeta:GetName() return self.name end
function frameMeta:GetNumPoints() return self.points and #self.points or 0 end
function frameMeta:GetPoint(i)
    if not self.points then return nil end
    local point = self.points[i or 1]
    return point and point[1], point and point[2], point and point[3], point and point[4], point and point[5]
end

-- Geometry the minimap drag math needs. Frames have no real position in the
-- harness, so GetCenter returns the (default 0, 0) center and GetEffectiveScale
-- the (default 1) scale; tests can override either field.
function frameMeta:GetCenter() return self.centerX or 0, self.centerY or 0 end
function frameMeta:GetEffectiveScale() return self.scale or 1 end

function frameMeta:SetAttribute(...) end
function frameMeta:GetAttribute() return nil end

function frameMeta:ClearFocus() end
function frameMeta:SetMovable(movable) self.movable = movable and true or false end
function frameMeta:SetNumeric(numeric) self.numeric = numeric and true or false end
function frameMeta:SetWordWrap(wrap) self.wordWrap = wrap and true or false end
-- CheckButton state (MUB-9). Forever's UICheckButtonTemplate does not
-- auto-toggle, so state is only what production sets; default unchecked.
function frameMeta:GetChecked() return self.checked and true or false end
function frameMeta:SetChecked(checked) self.checked = checked and true or false end
function frameMeta:SetNormalFontObject(font) self.normalFontObject = font end
function frameMeta:SetHighlightFontObject(font) self.highlightFontObject = font end
function frameMeta:StartMoving() self.moving = true end
function frameMeta:StopMovingOrSizing() self.moving = false end

-- Child creation (labels, textures). Children inherit the frame methods.
-- The real client applies the template/font name passed as the third
-- argument; record it so tests can pin which font a label uses (the UI's
-- CreateLabel passes the font object here).
function frameMeta:CreateFontString(name, layer, template)
    local fs = NewControl(self.client, "FontString", name)
    if template then fs.fontObject = template end
    return fs
end
function frameMeta:CreateTexture(name, layer, template)
    return NewControl(self.client, "Texture", name)
end

function frameMeta:SetMinMaxValues(min, max) self.minValue, self.maxValue = min, max end
function frameMeta:SetValue(value) self.value = value end
function frameMeta:GetValue() return self.value end

function frameMeta:SetHeaderHeight(height) self.headerHeight = height end
function frameMeta:SetTemplate(template) self.template = template end

function frameMeta:InvalidateLayout() end

-- Text entries the client would print into chat. Tests assert against these.
function frameMeta:AddMessage(text)
    local client = self.client
    if client then
        client.chatTexts[#client.chatTexts + 1] = tostring(text)
    end
end

NewControl = function(client, kind, name)
    local frame = setmetatable({
        client = client,
        kind = kind,
        name = name,
        scripts = {},
        registered = {},
        shown = false,
        children = {},
        enabled = true,
    }, frameMeta)
    -- SetVertexColor is SimpleRegionAPI on the real client: it exists on
    -- regions and textures, not on Button or Frame. Attach it only to
    -- Texture-kind controls so tests cannot hide a Button call that would
    -- error in-game (the v0.11.0-beta.4 minimap playtest error).
    if kind == "Texture" then
        frame.SetVertexColor = function(self, ...) self.vertexColor = { ... } end
    end
    -- Test option mirroring a client without Texture:SetAtlas (MUB-13
    -- fallback): shadow the inherited method with a non-function value so a
    -- production guard like `icon.SetAtlas and pcall(icon.SetAtlas, ...)`
    -- short-circuits exactly like the real API-missing path. An unguarded
    -- call errors here instead of passing silently.
    if kind == "Texture" and client and client.noTextureSetAtlas then
        frame.SetAtlas = false
    end
    if client then
        if name then
            local existing = client.controls[name]
            if existing then return existing end
        end
        if name then client.controls[name] = frame end
        client.frames[#client.frames + 1] = frame
    end
    return frame
end

-- ---------------------------------------------------------------------------
-- ScrollFrame emulation
-- ---------------------------------------------------------------------------

-- Mirrors Forever's UIPanelScrollFrameTemplate chain from
-- Blizzard_SharedXML/SecureScrollTemplates.lua:
--   wheel -> ScrollBar:SetValue -> bar OnValueChanged -> frame
--   SetVerticalScroll -> OnVerticalScroll -> bar SetValue sync,
-- and ScrollFrame_OnScrollRangeChanged clamps the value to the new range.
-- The client fires OnScrollRangeChanged when the scroll child resizes; the
-- harness fires it synchronously from wrapped SetSize/SetHeight so the bar
-- range tracks the child in tests. Scroll up/down buttons and thumb art are
-- decoration and are not modelled.
local function InstallScrollFrame(frame, template)
    local isTemplate = template == "UIPanelScrollFrameTemplate" or
        (type(template) == "table" and template.Name == "UIPanelScrollFrameTemplate")

    frame.verticalScroll = 0

    function frame:SetScrollChild(child)
        self.scrollChild = child
        if not child then return end
        child.parent = self
        local baseSetSize, baseSetHeight = child.SetSize, child.SetHeight
        child.SetSize = function(self, w, h)
            baseSetSize(self, w, h)
            if self.parent and self.parent.scripts.OnScrollRangeChanged then
                self.parent:RunScript("OnScrollRangeChanged", nil, self.parent:GetVerticalScrollRange())
            end
        end
        child.SetHeight = function(self, h)
            baseSetHeight(self, h)
            if self.parent and self.parent.scripts.OnScrollRangeChanged then
                self.parent:RunScript("OnScrollRangeChanged", nil, self.parent:GetVerticalScrollRange())
            end
        end
    end
    function frame:GetScrollChild() return self.scrollChild end
    function frame:GetVerticalScroll() return self.verticalScroll or 0 end
    function frame:GetVerticalScrollRange()
        local child = self.scrollChild
        if not child then return 0 end
        local range = (child.height or 0) - (self.height or 0)
        return range > 0 and range or 0
    end
    function frame:EnableMouseWheel(enabled) self.mouseWheelEnabled = enabled and true or false end
    function frame:SetVerticalScroll(value)
        local range = self:GetVerticalScrollRange()
        value = math.max(0, math.min(range, value or 0))
        self.verticalScroll = value
        if self.scripts.OnVerticalScroll then self:RunScript("OnVerticalScroll", value) end
    end

    if not isTemplate then return end

    -- UIPanelScrollFrameTemplate ships a Slider named ScrollBar.
    local bar = NewControl(frame.client, "Slider")
    bar.parent = frame
    bar.height = 0
    frame.ScrollBar = bar

    -- Native Slider:SetValue clamps to [min, max] and fires OnValueChanged
    -- only when the value actually changes.
    bar.SetValue = function(self, value)
        local min, max = self.minValue or 0, self.maxValue or 0
        value = math.max(min, math.min(max, value))
        if value == self.value then return end
        self.value = value
        if self.scripts.OnValueChanged then self:RunScript("OnValueChanged", value) end
    end
    bar.GetMinMaxValues = function(self) return self.minValue, self.maxValue end

    -- UIPanelScrollBarTemplate: a bar change drives the frame's offset.
    bar:SetScript("OnValueChanged", function(self, value)
        self:GetParent():SetVerticalScroll(value)
    end)

    -- UIPanelScrollFrameCodeTemplate scripts: verbatim ports of the Forever
    -- handlers (UIPanelScrollFrame_OnLoad, ScrollFrameTemplate_OnMouseWheel,
    -- ScrollFrame_OnVerticalScroll, ScrollFrame_OnScrollRangeChanged).
    frame:SetScript("OnLoad", function(self)
        local scrollbar = self.ScrollBar
        scrollbar:SetMinMaxValues(0, 0)
        scrollbar:SetValue(0)
        self.offset = 0
    end)
    frame:SetScript("OnMouseWheel", function(self, value)
        local scrollBar = self.ScrollBar
        local scrollStep = scrollBar.scrollStep or scrollBar:GetHeight() / 2
        if value > 0 then
            scrollBar:SetValue(scrollBar:GetValue() - scrollStep)
        else
            scrollBar:SetValue(scrollBar:GetValue() + scrollStep)
        end
    end)
    frame:SetScript("OnVerticalScroll", function(self, offset)
        self.ScrollBar:SetValue(offset)
    end)
    frame:SetScript("OnScrollRangeChanged", function(self, xrange, yrange)
        local scrollbar = self.ScrollBar
        if not yrange then yrange = self:GetVerticalScrollRange() end
        yrange = math.floor(yrange)
        local value = math.min(scrollbar:GetValue() or 0, yrange)
        scrollbar:SetMinMaxValues(0, yrange)
        scrollbar:SetValue(value)
    end)

    -- Template anchors (TOPRIGHT +6/-16, BOTTOMLEFT +6/+16) give the bar a
    -- height of frame height - 32, and the wheel step derives from it
    -- (scrollStep or height/2), so mirror every resize.
    local baseSetSize = frame.SetSize
    frame.SetSize = function(self, w, h)
        baseSetSize(self, w, h)
        bar:SetHeight(math.max(0, (h or 0) - 32))
        if self.scripts.OnScrollRangeChanged then
            self:RunScript("OnScrollRangeChanged", nil, self:GetVerticalScrollRange())
        end
    end

    -- The client runs the template's OnLoad at frame creation.
    frame:RunScript("OnLoad")
end

-- ---------------------------------------------------------------------------
-- Client
-- ---------------------------------------------------------------------------

local GAME_CHANNELS = {
    General = true,
    Trade = true,
    Services = true,
    LookingForGroup = true,
    LocalDefense = true,
    WorldDefense = true,
    GuildRecruitment = true,
}

local function AddDefaultChannels(client)
    -- Channel ids are per-client array positions, like the real client's
    -- GetChannelList()/ChatFrame channel indices.
    client.channelList = {
        { 1, "General", false },
        { 2, "Trade", false },
    }
end

local function ChannelNameById(client, id)
    local entry = client.channelList[id]
    return entry and entry[2] or nil
end

local function FindChannelByName(client, name)
    for _, entry in ipairs(client.channelList) do
        if entry[2] == name then return entry[1], entry[2] end
    end
    return nil
end

local function NewClient(world, name, opts)
    opts = opts or {}
    local client = setmetatable({
        world = world,
        name = name,
        playerName = opts.playerName or ("Test " .. name),
        realm = opts.realm or "Testrealm",
        nameSplit = opts.nameSplit,  -- Forever shape: name APIs return (firstname, surname)
        region = opts.region,        -- GetCurrentRegionName result, e.g. "EU"
        class = opts.class or "Mage",
        faction = opts.faction or "Alliance",
        level = opts.level or 60,
        gender = opts.gender or 0,
        race = opts.race or 1,
        env = {},
        frames = {},
        controls = {},
        chatTexts = {},
        sent = {},            -- every addon message this client sent
        plainChats = {},      -- every plain-chat send (MUB-25/26 friendly whispers)
        received = {},        -- every addon message delivered to this client
        registrations = {},
        channelList = {},
        timers = {},          -- one-shot and repeating C_Timer work
        time = 0,
        seq = 0,
        sendResult = opts.sendResult,
        throttleUntil = opts.throttleUntil,
        chatLocked = opts.chatLocked,
        chatMessagingLocked = opts.chatMessagingLocked, -- InChatMessagingLockdown() result
        hardFail = opts.hardFail,
        knownSpells = opts.spells or {},
        combat = opts.combat or false,
        zone = opts.zone or "Stormwind City", -- GetZoneText result (MUB-8 zone sort)
        money = opts.money or 0,       -- GetMoney result, copper (MUB-32 payment watch)
        secretNotFound = opts.secretNotFound,
        notFoundQuotes = opts.notFoundQuotes, -- "unicode" wraps the name in UTF-8 curly quotes
        notFoundDelay = opts.notFoundDelay,   -- seconds before the not-found response arrives
        noTextureSetAtlas = opts.noTextureSetAtlas or false,
        loaded = false,
    }, clientMeta)

    AddDefaultChannels(client)

    -- Per-client environment. Production files load via loadfile + setfenv and
    -- receive ADDON_NAME via varargs; env._G keeps `_G` reads working inside them.
    -- The __index fallback provides the Lua base library (type, pcall, string,
    -- table, ...); unknown WoW API names resolve to nil, exactly like the real
    -- client, so tests cannot accidentally depend on a fake that production
    -- would not have.
    local env = client.env
    setmetatable(env, { __index = _G })
    env._G = env
    env.Muber = nil
    world.clients[name] = client

    -- Chat frame surface.
    env.DEFAULT_CHAT_FRAME = NewControl(client, "Frame", "DEFAULT_CHAT_FRAME")
    env.ChatFrame1 = NewControl(client, "Frame", "ChatFrame1")
    env.ChatFrame2 = NewControl(client, "Frame", "ChatFrame2")
    env.ChatFrame3 = NewControl(client, "Frame", "ChatFrame3")
    env.ChatFrame4 = NewControl(client, "Frame", "ChatFrame4")
    env.ChatFrame5 = NewControl(client, "Frame", "ChatFrame5")
    env.ChatFrame6 = NewControl(client, "Frame", "ChatFrame6")
    env.ChatFrame7 = NewControl(client, "Frame", "ChatFrame7")
    env.ChatFrame8 = NewControl(client, "Frame", "ChatFrame8")
    env.ChatFrame9 = NewControl(client, "Frame", "ChatFrame9")
    env.ChatFrame10 = NewControl(client, "Frame", "ChatFrame10")
    env.NUM_CHAT_WINDOWS = 10

    env.UIPanelScrollFrameTemplate = { Name = "UIPanelScrollFrameTemplate" }
    env.UIPanelButtonTemplate = { Name = "UIPanelButtonTemplate" }
    env.InputBoxTemplate = { Name = "InputBoxTemplate" }
    env.BasicFrameTemplateWithInset = { Name = "BasicFrameTemplateWithInset" }
    -- MUB-9: the offer and free-mode check buttons are built from this
    -- template. It is pure art on Forever (no OnClick script, no auto-toggle);
    -- production toggles explicitly and the harness mirrors that contract.
    env.UICheckButtonTemplate = { Name = "UICheckButtonTemplate" }

    env.UIParent = NewControl(client, "Frame", "UIParent")
    env.Minimap = NewControl(client, "Frame", "Minimap")
    -- A real size so angle-based placement math (half-width + radius) has
    -- something to work with; 140 matches the in-game default minimap frame.
    env.Minimap:SetSize(140, 140)
    env.GameTooltip = NewControl(client, "Tooltip", "GameTooltip")

    -- Cursor position for drag tests. GetCursorPosition returns screen-ish
    -- pixels (y up, like frames); tests place it with client:SetCursor(x, y).
    client.cursorX, client.cursorY = 0, 0
    function env.GetCursorPosition() return client.cursorX, client.cursorY end

    -- Secret-value representation (MUB-1): the real client can deliver some
    -- chat event arguments as "secret" values that addons can neither read nor
    -- match; issecretvalue() returns true for them. The harness represents
    -- such values as tables flagged secret = true, keeping the would-be text
    -- in .text so the chat window can still display the line: the player sees
    -- it, the addon cannot. Blizzard's filter wrapper skips callbacks on
    -- secret arguments (canaccessvalue gate, ChatFrameFilters.lua), so
    -- secret deliveries bypass chatFilterSuppresses (see flushPendingDeliveries).
    function env.issecretvalue(value)
        return type(value) == "table" and value.secret == true or false
    end

    env.SlashCmdList = {}
    world.slashCmdLists = world.slashCmdLists or {}
    world.slashCmdLists[name] = env.SlashCmdList

    -- Frames. ScrollFrames get the scroll API; UIPanelScrollFrameTemplate
    -- additionally gets the template's bar and script chain.
    function env.CreateFrame(frameType, name, parent, template)
        local frame = NewControl(client, frameType, name)
        if frameType == "ScrollFrame" then
            InstallScrollFrame(frame, template)
        end
        -- MUB-17: the BasicFrameTemplate family (BaseBasicFrameTemplate, the
        -- ancestor of BasicFrameTemplateWithInset) ships its own CloseButton,
        -- visible by default. Model it so the addon wiring the template's
        -- button (beta.7: no own duplicate, template's shown) is testable.
        local templateName = type(template) == "table" and template.Name or template
        if templateName == "BasicFrameTemplateWithInset" then
            local close = NewControl(client, "Button")
            close.parent = frame
            frame.CloseButton = close
            close:Show()
        end
        return frame
    end

    -- Timer pump. Timers run on client.time; see the GetTime/time clock
    -- definitions below for how the two clock origins are modeled.
    function env.C_Timer_After(delay, fn)
        client.seq = client.seq + 1
        local timer = { at = client.time + (delay or 0), seq = client.seq, fn = fn, repeatDelay = nil, iterations = nil }
        client.timers[#client.timers + 1] = timer
        return { Cancel = function() timer.cancelled = true end }
    end
    function env.C_Timer_NewTimer(delay, fn)
        return env.C_Timer_After(delay, fn)
    end
    function env.C_Timer_NewTicker(delay, fn, iterations)
        client.seq = client.seq + 1
        local timer = { at = client.time + (delay or 0), seq = client.seq, fn = fn, repeatDelay = delay or 0, iterations = iterations }
        client.timers[#client.timers + 1] = timer
        return { Cancel = function() timer.cancelled = true end }
    end
    env.C_Timer = {
        After = env.C_Timer_After,
        NewTimer = env.C_Timer_NewTimer,
        NewTicker = env.C_Timer_NewTicker,
    }
    -- The real client's two clocks have different origins: GetTime() counts
    -- seconds since boot (small), time() is Unix epoch (~1.8e9 larger). Any
    -- comparison that mixes them fails by orders of magnitude. The harness
    -- models this split with a fixed epoch offset so a cross-clock bug shows
    -- up as a test failure instead of working in tests and breaking in game.
    function env.GetTime() return client.time end
    function env.time() return client.time + EPOCH_OFFSET end

    -- Unit info used by Util/Presence/MainFrame. Default shapes match the
    -- harness's simple client: UnitClass -> className, classFilename,
    -- classID; UnitFullName -> name, realm; UnitFactionGroup -> group,
    -- factionTag. With nameSplit the client models the real Forever shape
    -- (MUB-2 field probe 2026-12-18): UnitName and UnitFullName each return
    -- (firstname, surname) as two values, and neither is the realm.
    local function NameParts()
        local first, last = client.playerName:match("^(%S+)%s+(%S+)$")
        if not first then return client.playerName end
        return first, last
    end
    function env.UnitName(unit)
        if unit == "player" then
            if client.nameSplit then return NameParts() end
            return client.playerName
        end
        return nil
    end
    function env.UnitFullName(unit)
        if unit == "player" then
            if client.nameSplit then return NameParts() end
            return client.playerName, client.realm
        end
        return nil
    end
    function env.UnitClass(unit)
        if unit == "player" then
            local token = string.upper(client.class)
            local display = token:sub(0, 1) .. string.lower(token):sub(2)
            return display, token, 8
        end
        return nil
    end
    function env.UnitFactionGroup(unit)
        if unit == "player" then
            return (client.faction == "Horde") and "Horde" or "Alliance", client.faction
        end
        return nil
    end
    function env.UnitRace(unit)
        if unit == "player" then return "Human", client.race end
        return nil
    end
    function env.UnitSex(unit)
        if unit == "player" then return client.gender and "Male" or "Female" end
        return nil
    end
    function env.UnitLevel(unit)
        if unit == "player" then return client.level end
        return nil
    end
    function env.UnitIsPlayerControlled() return true end

    -- Forever returns empty realm strings (MUB-2); the default client keeps
    -- a realm so realm-carrying paths stay exercised.
    function env.GetMoney() return client.money end
    function env.GetRealmName() return client.nameSplit and "" or client.realm end
    function env.GetNormalizedRealmName() return client.nameSplit and "" or client.realm end
    function env.GetCurrentRegionName() return client.region end
    function env.GetZoneText() return client.zone end
    function env.GetSubZoneText() return "Mage District" end
    function env.GetRealZoneText() return "Stormwind City" end

    -- Combat state.
    function env.InCombatLockdown() return client.combat end
    function env.SetInCombatLockdownForTests(value) client.combat = value and true or false end

    -- Spell book. opts.spells lists known spell ids.
    local spellSet = {}
    for _, id in ipairs(client.knownSpells) do spellSet[id] = true end
    function env.C_SpellBook_IsSpellKnown(spellID) return spellSet[tonumber(spellID) or 0] and true or false end
    env.C_SpellBook = { IsSpellKnown = env.C_SpellBook_IsSpellKnown }
    function env.IsSpellKnown(spellID) return env.C_SpellBook_IsSpellKnown(spellID) end
    function env.IsPlayerSpell(spellID) return env.C_SpellBook_IsSpellKnown(spellID) end
    -- Test-only (mirrors SetInCombatLockdownForTests): learn a spell
    -- mid-session. Updates the array read by GetSpellName/GetSpellLink and
    -- the IsSpellKnown set, so UI state can be re-refreshed afterwards.
    function env.LearnSpellForTests(spellID)
        spellID = tonumber(spellID)
        if not spellID then return end
        client.knownSpells[#client.knownSpells + 1] = spellID
        spellSet[spellID] = true
    end

    -- Chat/channel API. All addon sends go through C_ChatInfo.SendAddonMessage.
    local registeredPrefixes = {}

    -- Whisper addresses may be bare names or carry a realm suffix; Muber's
    -- CleanPlayerName only accepts "First Last", so match leniently.
    local function NameMatches(playerName, address)
        local cleaned = string.lower(tostring(address or "")):gsub("%s*%-.*$", "")
        cleaned = (cleaned:gsub("^%s+", "")):gsub("%s+$", "")
        return cleaned ~= "" and cleaned == string.lower(playerName)
    end

    local function DeliverAddonMessage(sender, prefix, text, distribution, target)
        -- Async delivery: the real client delivers on a later frame, and
        -- synchronous delivery would expose reentrancy that does not exist
        -- in-game (Transport.FlushQueue is called from event handlers).
        -- Channel messages echo back to the sender, as the client does;
        -- Inbox filters the self-echo. The localID in the payload is the
        -- RECEIVER's own channel index.
        local recipients = {}
        if distribution == "WHISPER" then
            for _, other in pairs(world.clients) do
                if NameMatches(other.playerName, target) then
                    recipients[#recipients + 1] = { client = other, localID = 0 }
                end
            end
        elseif distribution == "CHANNEL" then
            -- SendRaw passes the sender's numeric channel id (ResolveChannel);
            -- resolve the channel name from the sender's own list, as the
            -- client does, then deliver by name to each receiver's own index.
            local name = (type(target) == "number") and ChannelNameById(sender, target)
                or tostring(target or "")
            if not name or name == "" then return end
            for _, other in pairs(world.clients) do
                local otherID = FindChannelByName(other, name)
                if otherID then
                    recipients[#recipients + 1] = { client = other, localID = otherID, name = name }
                end
            end
        end

        for _, entry in ipairs(recipients) do
            local receiver = entry.client
            local receiverLocalID = entry.localID or 0
            local receiverChannelName = entry.name or ""
            world.pendingDeliveries = world.pendingDeliveries or {}
            world.pendingDeliveries[#world.pendingDeliveries + 1] = {
                at = world.time,
                receiver = receiver,
                -- Forever CHAT_MSG_ADDON order: prefix, text, channel,
                -- sender, target, zoneChannelID, localID, channelName, instanceID.
                -- The sender is "First Last" (no realm) to satisfy
                -- Util.CleanPlayerName.
                payload = { prefix, text, distribution, sender.playerName,
                            distribution == "WHISPER" and tostring(target or "") or "",
                            0, receiverLocalID, receiverChannelName, 0 },
            }
            receiver.received[#receiver.received + 1] = { prefix, text, distribution, sender.playerName, target, receiverLocalID }
        end
    end

    function env.C_ChatInfo_SendAddonMessage(prefix, text, distribution, target)
        prefix = tostring(prefix or "")
        text = tostring(text or "")
        distribution = tostring(distribution or "")

        local result
        if client.hardFail then
            result = 3 -- throttled hard
        elseif client.chatLocked then
            result = 11
        elseif client.throttleUntil and client.time < client.throttleUntil then
            result = 3
        elseif client.sendResult ~= nil then
            result = client.sendResult
        else
            result = 0
        end

        if result == 0 then
            client.sent[#client.sent + 1] = { prefix, text, distribution, target }
            if distribution == "WHISPER" then
                local found = false
                for _, other in pairs(world.clients) do
                    if NameMatches(other.playerName, target) then found = true; break end
                end
                if not found then
                    -- Match the client's whisper-to-unknown behavior so tests
                    -- can assert the not-found path (Discovery parses this).
                    -- With secretNotFound the line arrives as a secret value
                    -- instead. notFoundQuotes switches the wrapping to UTF-8
                    -- curly quotes (U+2018 and U+2019), the format a modern
                    -- client may emit; notFoundDelay delivers the response
                    -- late, modelling server latency that outlives the
                    -- correlation window.
                    world.pendingDeliveries = world.pendingDeliveries or {}
                    local quoteOpen, quoteClose = "'", "'"
                    if client.notFoundQuotes == "unicode" then
                        quoteOpen, quoteClose = "\226\128\152", "\226\128\153"
                    end
                    local notFound = "No player named " .. quoteOpen .. tostring(target) .. quoteClose ..
                        " is currently playing."
                    local at = world.time + (client.notFoundDelay or 0)
                    if client.secretNotFound then
                        world.pendingDeliveries[#world.pendingDeliveries + 1] = {
                            at = at,
                            receiver = client,
                            secretText = { secret = true, text = notFound },
                        }
                    else
                        world.pendingDeliveries[#world.pendingDeliveries + 1] = {
                            at = at,
                            receiver = client,
                            systemText = notFound,
                        }
                    end
                end
            end
            DeliverAddonMessage(client, prefix, text, distribution, target)
        end
        return result
    end

    -- Plain chat (MUB-25/26 friendly whispers). Production guards these with
    -- C_ChatInfo.InChatMessagingLockdown and skips while locked, so the fake
    -- records every call unconditionally: a missing guard shows up as an
    -- unexpected plainChat.
    function env.SendChatMessage(text, chatType, language, target)
        client.plainChats[#client.plainChats + 1] = {
            text = tostring(text or ""), chatType = chatType, target = target,
        }
    end

    function env.C_ChatInfo_InChatMessagingLockdown()
        return client.chatMessagingLocked == true
    end

    function env.C_ChatInfo_RegisterAddonMessagePrefix(prefix)
        if registeredPrefixes[prefix] then return 1 end -- DuplicatePrefix
        registeredPrefixes[prefix] = true
        return 0 -- Success
    end

    function env.C_ChatInfo_IsAddonMessagePrefixRegistered(prefix)
        return registeredPrefixes[prefix] and true or false
    end

    function env.C_ChatInfo_GetChannelShortcut(id)
        return ChannelNameById(client, id)
    end

    env.C_ChatInfo = {
        SendAddonMessage = env.C_ChatInfo_SendAddonMessage,
        InChatMessagingLockdown = env.C_ChatInfo_InChatMessagingLockdown,
        RegisterAddonMessagePrefix = env.C_ChatInfo_RegisterAddonMessagePrefix,
        IsAddonMessagePrefixRegistered = env.C_ChatInfo_IsAddonMessagePrefixRegistered,
        GetChannelShortcut = env.C_ChatInfo_GetChannelShortcut,
    }

    -- Channel globals. Channel ids are display positions: entry[1] always
    -- equals the entry's index in channelList, matching the real client's
    -- GetChannelList()/GetChannelName() ids. Transport calls
    -- GetChannelName(name) for the localID, GetChannelList() for triplets,
    -- and legacy JoinTemporaryChannel/JoinChannelByName(name) to join.
    function env.GetChannelName(nameOrId)
        local entry
        if type(nameOrId) == "number" then
            entry = client.channelList[nameOrId]
        else
            for _, candidate in ipairs(client.channelList) do
                if candidate[2] == nameOrId then entry = candidate break end
            end
        end
        if entry then return entry[1], entry[2], 0, false end
        return 0, nil, 0, false
    end
    function env.GetChannelList()
        local out = {}
        for i, entry in ipairs(client.channelList) do
            out[#out + 1] = entry[1]
            out[#out + 1] = entry[2]
            out[#out + 1] = entry[3]
        end
        if #out == 0 then return 0, nil end
        return unpack(out)
    end
    function env.GetChannelInfoFromIdentifier(identifier)
        local id = tonumber(identifier) or FindChannelByName(client, identifier)
        if not id then return nil end
        return { localID = id, channelID = id, id = id, name = ChannelNameById(client, id) }
    end
    function env.JoinTemporaryChannel(name)
        -- One-argument legacy join. false means failure.
        if client.joinFails and client.joinFails[name] then return false end
        local id = #client.channelList + 1
        client.channelList[id] = { id, name, false }
        return 1, id
    end
    function env.JoinChannelByName(name)
        return env.JoinTemporaryChannel(name)
    end
    function env.LeaveChannelByName(name)
        -- MUB-21: the real client removes the channel and the remaining
        -- channels keep their display positions (entry[1] == index). The
        -- argument may carry the "N. " prefix the channel list shows.
        if type(name) ~= "string" then return end
        local base = name:lower():gsub("^%d+%.%s*", "")
        for index, entry in ipairs(client.channelList) do
            if type(entry[2]) == "string" and entry[2]:lower() == base then
                table.remove(client.channelList, index)
                for slot, rest in ipairs(client.channelList) do rest[1] = slot end
                return
            end
        end
    end
    function env.ChatFrame_RemoveChannel(frame, name)
        -- Record-only no-op: the harness does not model channel removal.
        client.removedChannels = client.removedChannels or {}
        client.removedChannels[#client.removedChannels + 1] = name
    end

    -- Real message-event filter registry, faithful to Forever's
    -- ChatFrameUtil.AddMessageEventFilter (Blizzard_ChatFrameBase): filters
    -- are stored per event and deduplicated by callback identity; the first
    -- filter returning true discards the line. On the real client the global
    -- ChatFrame_AddMessageEventFilter is a deprecated alias to the same
    -- function (Blizzard_DeprecatedChatInfo/Deprecated_ChatFrame.lua), so
    -- both names are defined here. Options let tests simulate a client
    -- without the API (noChatFilters) or a broken one (chatFiltersThrow).
    client.messageFilters = {}
    local function AddMessageEventFilter(event, callback)
        if type(event) ~= "string" or type(callback) ~= "function" then return end
        for _, entry in ipairs(client.messageFilters) do
            if entry.event == event and entry.fn == callback then return end
        end
        client.messageFilters[#client.messageFilters + 1] = { event = event, fn = callback }
    end
    if opts.chatFiltersThrow then
        env.ChatFrame_AddMessageEventFilter = function() error("ChatFrame_AddMessageEventFilter fault injected by test") end
        env.ChatFrameUtil = { AddMessageEventFilter = env.ChatFrame_AddMessageEventFilter }
    elseif not opts.noChatFilters then
        env.ChatFrame_AddMessageEventFilter = AddMessageEventFilter
        env.ChatFrameUtil = { AddMessageEventFilter = AddMessageEventFilter }
    end

    -- Channel swap used by Transport.KeepAfterGameChannels: swaps display
    -- positions and keeps the id == position invariant.
    function env.SwapChatChannelsByChannelIndex(a, b)
        local list = client.channelList
        list[a], list[b] = list[b], list[a]
        if list[a] then list[a][1] = a end
        if list[b] then list[b][1] = b end
    end

    -- Misc globals Muber may touch.
    function env.GetSpellName(spellID)
        for _, id in ipairs(client.knownSpells) do
            if id == tonumber(spellID) then return "Portal: " .. id end
        end
        return nil
    end
    function env.GetSpellLink(spellID)
        for _, id in ipairs(client.knownSpells) do
            if id == tonumber(spellID) then return "|Hspell:" .. id .. ":Muber|hPortal " .. id .. "|h" end
        end
        return nil
    end
    function env.CleanUpGift() end
    function env.CursorHasItem() return false end
    function env.PickupInventoryItem() end
    function env.PickupContainerItem() end
    function env.ClearCursor() end
    function env.GetCursorInfo() return nil end
    function env.PlaySound(...) end
    function env.UIErrorsFrame_AddMessageEventFilter(...) end

    return client
end

-- Simulate the player's purse changing (MUB-32): move client.money, then fire
-- PLAYER_MONEY synchronously. The real client fires the event after the money
-- changed and documents no payload, so addMoney fires without arguments and
-- handlers must read GetMoney() themselves.
function clientMeta:addMoney(delta)
    delta = tonumber(delta) or 0
    self.money = math.max(0, self.money + delta)
    self:fire("PLAYER_MONEY")
end

function clientMeta:fire(event, ...)
    local list = self.registrations[event]
    if not list then return false end
    local any = false
    for _, frame in ipairs(list) do
        local fn = frame.scripts.OnEvent
        if fn then
            any = true
            local ok, err = pcall(fn, frame, event, ...)
            if not ok then
                self.world.errors[#self.world.errors + 1] = {
                    client = self.name,
                    event = event,
                    err = tostring(err),
                }
            end
        end
    end
    return any
end

-- Send an addon message as this client through the world's delivery system.
function clientMeta:sendAddon(prefix, text, distribution, target)
    local fn = self.env.C_ChatInfo and self.env.C_ChatInfo.SendAddonMessage
    if not fn then error("C_ChatInfo.SendAddonMessage missing") end
    return fn(prefix, text, distribution, target)
end

function clientMeta:print(text)
    self.chatTexts[#self.chatTexts + 1] = tostring(text)
end

-- Place the fake cursor (see env.GetCursorPosition) for drag tests.
function clientMeta:SetCursor(x, y)
    self.cursorX, self.cursorY = x or 0, y or 0
end

-- Mirrors ChatFrame_OnEvent: a registered filter returning true for the event
-- keeps the line out of the chat frame. On the real client the filters run via
-- ChatFrameUtil.ProcessMessageEventFilters before display, while frames
-- registered with RegisterEvent still receive the event itself.
function clientMeta:chatFilterSuppresses(event, ...)
    for _, entry in ipairs(self.messageFilters or {}) do
        if entry.event == event then
            local ok, hide = pcall(entry.fn, nil, event, ...)
            if ok and hide == true then return true end
        end
    end
    return false
end

-- Simulate a client-generated system line (e.g. a not-found message from the
-- player's own whisper) without a Muber whisper behind it.
function clientMeta:systemText(text)
    self.world.pendingDeliveries = self.world.pendingDeliveries or {}
    self.world.pendingDeliveries[#self.world.pendingDeliveries + 1] = {
        at = self.world.time,
        receiver = self,
        systemText = tostring(text),
    }
end

-- Simulate a system line that arrives as a secret value (MUB-1): the
-- engine's filter wrapper skips every message filter on secret arguments
-- (canaccessvalue gate), so the line is always displayed while the addon
-- cannot read or match it.
function clientMeta:systemSecretText(text)
    self.world.pendingDeliveries = self.world.pendingDeliveries or {}
    self.world.pendingDeliveries[#self.world.pendingDeliveries + 1] = {
        at = self.world.time,
        receiver = self,
        secretText = { secret = true, text = tostring(text) },
    }
end

-- ---------------------------------------------------------------------------
-- World methods
-- ---------------------------------------------------------------------------

function worldMeta:addClient(name, opts)
    opts = opts or {}
    local client = NewClient(self, name, opts)
    if opts.noInit then return client end

    -- Load production files per TOC order. Paths are TOC-relative; resolve
    -- them against the repo root when the harness knows it.
    local tocFiles = self.tocFiles
    local rootDir = self.rootDir
    for _, path in ipairs(tocFiles) do
        local full = (rootDir and rootDir ~= "" and (rootDir .. "/" .. path)) or path
        local chunk, err = loadfile(full)
        if not chunk then error("failed to load " .. full .. ": " .. tostring(err)) end
        setfenv(chunk, client.env)
        local ok, loadErr = pcall(chunk, "Muber")
        if not ok then
            error("failed to run " .. path .. " in " .. name .. ": " .. tostring(loadErr))
        end
    end

    -- Pre-seed SavedVariables for migration tests. Database.Initialize runs
    -- on ADDON_LOADED and reads MuberDB from the client env.
    if opts.db ~= nil then client.env.MuberDB = opts.db end

    -- Init events. ADDON_LOADED gates on the addon name string.
    self:queueEvent(client, "ADDON_LOADED", "Muber")
    self:queueEvent(client, "PLAYER_LOGIN")
    self:queueEvent(client, "PLAYER_ENTERING_WORLD")

    return client
end

function worldMeta:queueEvent(client, event, ...)
    -- Queue through the pump so event order matches the client's frame flow.
    local args = { ... }
    self.pendingEvents = self.pendingEvents or {}
    self.pendingEvents[#self.pendingEvents + 1] = { at = self.time, client = client, event = event, args = args }
end

function worldMeta:flushPendingDeliveries()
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

function worldMeta:flushPendingEvents()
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

function worldMeta:advance(seconds)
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

function worldMeta:after(seconds, fn)
    self:advance(seconds)
    fn()
    self:advance(0.05)
    return self
end

function worldMeta:frame(fn)
    self:advance(0.05)
    fn()
    self:advance(0.05)
    return self
end

function worldMeta:visibleTexts(clientName)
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

function worldMeta:cleanup()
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
    }, worldMeta)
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
        Fail("event error on " .. error.client .. " (" .. error.event .. "): " .. error.err)
    end
    for _, violation in ipairs(world.violations) do
        Fail("protocol violation: " .. tostring(violation))
    end
    -- Every addon message must fit the protocol cap.
    for _, client in pairs(world.clients) do
        for _, sent in ipairs(client.sent) do
            local payload = sent[2]
            if #payload > 250 then
                Fail("addon message exceeds 250 bytes: " .. #payload)
            end
        end
    end
    return true
end

-- Exposed for tests that want to poke the world directly.
harness._internals = {
    NewClient = NewClient,
    RunDueTimers = RunDueTimers,
}

return harness