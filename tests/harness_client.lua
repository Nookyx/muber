-- Offline harness part: the fake client environment.
-- Loaded by harness.lua against the shared context table H (see there for
-- the assembly and what flows between parts).
local H = ...


-- Epoch offset for the fake clock; only the client section reads it.
local EPOCH_OFFSET = 1700000000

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
        plainChats = {},      -- every plain-chat send (/26 friendly whispers)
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
        instanceType = opts.instanceType, -- IsInInstance kind: "party"/"raid"/"pvp" or nil
        zone = opts.zone or "Stormwind City", -- GetZoneText result ( zone sort)
        money = opts.money or 0,       -- GetMoney result, copper ( payment watch)
        secretNotFound = opts.secretNotFound,
        notFoundQuotes = opts.notFoundQuotes, -- "unicode" wraps the name in UTF-8 curly quotes
        notFoundDelay = opts.notFoundDelay,   -- seconds before the not-found response arrives
        -- C_Item.GetItemCount results, by item id. A driver fixture
        -- (known spells) starts stocked with 5 Runes of Portals
        -- unless the test passes itemCounts explicitly, so offering
        -- tests exercise the stocked path and only rune tests opt
        -- into an empty or low bag.
        itemCounts = opts.itemCounts or ((opts.spells and #opts.spells > 0) and { [17032] = 5 } or {}),
        noItemIcons = opts.noItemIcons or false, -- GetItemInfoInstant returns nil
        loaded = false,
    }, H.clientMeta)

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
    env.MuberX = nil
    world.clients[name] = client

    -- Chat frame surface.
    -- Chat frames are MessageFrames on the client (AddMessage lives on
    -- SimpleMessageFrameAPI), so model the kind that way.
    env.DEFAULT_CHAT_FRAME = H.NewControl(client, "MessageFrame", "DEFAULT_CHAT_FRAME")
    env.ChatFrame1 = H.NewControl(client, "Frame", "ChatFrame1")
    env.ChatFrame2 = H.NewControl(client, "Frame", "ChatFrame2")
    env.ChatFrame3 = H.NewControl(client, "Frame", "ChatFrame3")
    env.ChatFrame4 = H.NewControl(client, "Frame", "ChatFrame4")
    env.ChatFrame5 = H.NewControl(client, "Frame", "ChatFrame5")
    env.ChatFrame6 = H.NewControl(client, "Frame", "ChatFrame6")
    env.ChatFrame7 = H.NewControl(client, "Frame", "ChatFrame7")
    env.ChatFrame8 = H.NewControl(client, "Frame", "ChatFrame8")
    env.ChatFrame9 = H.NewControl(client, "Frame", "ChatFrame9")
    env.ChatFrame10 = H.NewControl(client, "Frame", "ChatFrame10")
    env.NUM_CHAT_WINDOWS = 10

    env.UIPanelScrollFrameTemplate = { Name = "UIPanelScrollFrameTemplate" }
    env.WowScrollBox = { Name = "WowScrollBox" }
    env.MinimalScrollBar = { Name = "MinimalScrollBar" }
    env.ScrollBoxConstants = { UpdateImmediately = true, UpdateQueued = false }
    function env.CreateScrollBoxLinearView() return {} end
    -- ScrollUtil is SharedXML Lua, not an API-index entry. The emulation
    -- binds a box to its bar, initializes the bar from the box extents,
    -- and the managed visibility behavior shows the bar exactly when
    -- the content overflows (see harness_scrollbox.lua).
    env.ScrollUtil = {}
    function env.ScrollUtil.InitScrollBoxWithScrollBar(scrollBox, scrollBar, view)
        scrollBox.ScrollBar = scrollBar
        scrollBar.scrollBox = scrollBox
        scrollBox:Init(view)
        if type(scrollBar.Init) == "function" then
            scrollBar:Init(scrollBox:GetVisibleExtentPercentage(),
                scrollBox:CalculatePanExtentPercentage())
        end
    end
    function env.ScrollUtil.AddManagedScrollBarVisibilityBehavior(scrollBox, scrollBar)
        scrollBox.managedVisibility = true
        scrollBox:FullUpdate(true)
    end
    env.UIPanelButtonTemplate = { Name = "UIPanelButtonTemplate" }
    env.InputBoxTemplate = { Name = "InputBoxTemplate" }
    env.SearchBoxTemplate = { Name = "SearchBoxTemplate" }
    env.BasicFrameTemplateWithInset = { Name = "BasicFrameTemplateWithInset" }
    -- The shipped flat panel's base color (C-side global in the real
    -- client). Fixture values: dark grey at 0.9 alpha, so tests can
    -- pin the WindowTint multiplication and alpha preservation.
    env.PANEL_BACKGROUND_COLOR = { GetRGBA = function() return 0.08, 0.08, 0.08, 0.9 end }
    env.NineSlicePanelTemplate = { Name = "NineSlicePanelTemplate" }
    env.FlatPanelBackgroundTemplate = { Name = "FlatPanelBackgroundTemplate" }
    env.UIPanelCloseButtonDefaultAnchors = { Name = "UIPanelCloseButtonDefaultAnchors" }
    -- NineSliceUtil.ApplyLayoutByName applies a shipped layout to a
    -- NineSlice child; the fake records the layout name so tests can
    -- pin which shipped layout a frame uses.
    -- The shipped list-header mixins (Blizzard_SharedXML/ListTemplates.lua):
    -- the profession category header's visual + code halves. Emulated
    -- just enough for section headers: header text, title color, and
    -- the collapse button's plus/minus atlas.
    -- The template is a registry entry, not a Lua global, so it is
    -- not faked here as a global: production code must not probe for
    -- one (the "not a Lua global" test sets it nil and expects the
    -- header to still build).
    env.CollapseButtonMixin = {}
    function env.CollapseButtonMixin:UpdateCollapsedState(collapsed)
        self.collapsed = collapsed
        local atlas = collapsed and "common-button-list-plus" or "common-button-list-minus"
        self.Icon:SetAtlas(atlas, true)
        self.highlightAtlas = atlas
    end
    function env.CollapseButtonMixin:UpdatePressedState(pressed)
        self.pressed = pressed
        self.Icon:AdjustPointsOffset(pressed and 1 or -1, pressed and -1 or 1)
    end
    env.ListHeaderVisualMixin = {}
    function env.ListHeaderVisualMixin:GetTitleRegion() return self.ButtonText or self.Text end
    function env.ListHeaderVisualMixin:SetHeaderText(text)
        self:GetTitleRegion():SetText(text)
        self.text = text -- mirror the old FontString header shape for tests
    end
    function env.ListHeaderVisualMixin:GetTitleColor(useHighlight)
        local color = self.titleColors and self.titleColors[useHighlight]
        if color then
            if type(color.GetRGB) == "function" then return color:GetRGB() end
            return color[1], color[2], color[3]
        end
        return 1, 1, 1
    end
    function env.ListHeaderVisualMixin:SetTitleColor(useHighlight, color)
        self.titleColors = self.titleColors or {}
        self.titleColors[useHighlight] = color
        self:CheckHighlightTitle(self:IsMouseMotionFocus())
    end
    function env.ListHeaderVisualMixin:CheckHighlightTitle(isMouseOver)
        local r, g, b = self:GetTitleColor(isMouseOver)
        self:GetTitleRegion():SetTextColor(r, g, b)
    end
    function env.ListHeaderVisualMixin:GetCollapseButton() return self.CollapseButton end
    env.ListHeaderMixin = {}
    function env.ListHeaderMixin:OnLoad()
        self:CheckHighlightTitle(false)
        self:SetPushedTextOffset(1, -1)
    end
    function env.ListHeaderMixin:OnClick(button)
        if self.customClickHandler then self.customClickHandler(self, button) end
    end
    function env.ListHeaderMixin:SetClickHandler(handler) self.customClickHandler = handler end
    function env.ListHeaderMixin:OnEnter() self:CheckHighlightTitle(true) end
    function env.ListHeaderMixin:OnLeave() self:CheckHighlightTitle(false) end
    function env.ListHeaderMixin:OnMouseDown()
        self:AdjustPointsOffset(1, -1)
        local collapseButton = self:GetCollapseButton()
        if collapseButton then collapseButton:UpdatePressedState(true) end
    end
    function env.ListHeaderMixin:OnMouseUp()
        self:AdjustPointsOffset(-1, 1)
        local collapseButton = self:GetCollapseButton()
        if collapseButton then collapseButton:UpdatePressedState(false) end
    end
    function env.ListHeaderMixin:UpdateCollapsedState(collapsed)
        local collapseButton = self:GetCollapseButton()
        if collapseButton then collapseButton:UpdateCollapsedState(collapsed) end
    end
    function env.CreateFromMixins(...)
        local mixin = {}
        for _, source in ipairs({ ... }) do
            for key, value in pairs(source) do mixin[key] = value end
        end
        return mixin
    end
    env.NineSliceUtil = {}
    function env.NineSliceUtil.ApplyLayoutByName(container, layoutName)
        container.appliedLayout = layoutName
    end
    -- the offer and free-mode check buttons are built from this
    -- template. It is pure art on Forever (no OnClick script, no auto-toggle);
    -- production toggles explicitly and the harness mirrors that contract.
    env.UICheckButtonTemplate = { Name = "UICheckButtonTemplate" }

    env.UIParent = H.NewControl(client, "Frame", "UIParent")
    -- The client hides shown entries of this list on ESC; addons register
    -- their frame names here so the game menu does not open instead.
    env.UISpecialFrames = {}
    env.Minimap = H.NewControl(client, "Frame", "Minimap")
    -- A real size so angle-based placement math (half-width + radius) has
    -- something to work with; 140 matches the in-game default minimap frame.
    env.Minimap:SetSize(140, 140)
    env.GameTooltip = H.NewControl(client, "Tooltip", "GameTooltip")

    -- Cursor position for drag tests. GetCursorPosition returns screen-ish
    -- pixels (y up, like frames); tests place it with client:SetCursor(x, y).
    client.cursorX, client.cursorY = 0, 0
    function env.GetCursorPosition() return client.cursorX, client.cursorY end

    -- Secret-value representation: the real client can deliver some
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
    -- Native dropdowns (WowStyle1DropdownTemplate): MenuUtil registers a
    -- radio menu on the DropdownButton; the Menu manager owns open,
    -- re-click, click-away and ESC, so the fake only records the
    -- registration and models the button's open state.
    env.MenuUtil = {}
    function env.MenuUtil.CreateRadioMenu(dropdown, isSelected, setSelected, ...)
        dropdown.menuEntries = { ... }
        dropdown.menuIsSelected = isSelected
        dropdown.menuSetSelected = setSelected
        dropdown.menuRegistered = true
    end
    -- Context menus (MenuUtil.CreateContextMenu): the generator runs
    -- against a recording description, so tests can inspect the entries
    -- and invoke their callbacks, mirroring the live menu build.
    function env.MenuUtil.CreateContextMenu(owner, generator)
        local buttons = {}
        local description = {
            SetTag = function() end,
            CreateTitle = function() end,
            CreateButton = function(_, text, func)
                buttons[#buttons + 1] = { text = text, func = func }
                return {}
            end,
            CreateSeparator = function() end,
        }
        generator(owner, description)
        if owner then
            owner.contextMenuButtons = buttons
            owner.contextMenuRegistered = true
        end
    end
    env.Menu = { GetManager = function()
        return { CloseMenus = function() end }
    end }

    function env.CreateFrame(frameType, name, parent, template)
        local frame = H.NewControl(client, frameType, name)
        frame.template = template
        if parent then frame.parent = parent end
        -- A templated button ships a NormalFont in its template, so its
        -- label has a font object without SetNormalFontObject; a plain
        -- Button does not (the invisible-label bug).
        if frameType == "Button" and template then frame.normalFontObject = "GameFontNormal" end
        -- Buttons (including CheckButtons) accept the mouse by default
        -- in the client; only plain Frames need EnableMouse(true).
        if frameType == "Button" or frameType == "CheckButton" or frameType == "DropdownButton" then
            frame.mouseEnabled = true
        end
        if frameType == "DropdownButton" then
            frame.menuOpen = false
            function frame:SetupMenu(generator) self.menuGenerator = generator end
            function frame:OpenMenu() self.menuOpen = true end
            function frame:CloseMenu() self.menuOpen = false end
            function frame:IsMenuOpen() return self.menuOpen end
        end
        if frameType == "ScrollFrame" then
            H.InstallScrollFrame(frame, template)
        end
        local createTemplateName = type(template) == "table" and template.Name or template
        if createTemplateName == "WowScrollBox" then
            H.InstallScrollBox(frame)
        elseif createTemplateName == "MinimalScrollBar" then
            H.InstallMinimalScrollBar(frame)
        elseif createTemplateName == "SearchBoxTemplate" then
            H.InstallSearchBox(frame)
        end
        -- the BasicFrameTemplate family (BaseBasicFrameTemplate, the
        -- ancestor of BasicFrameTemplateWithInset) ships its own CloseButton,
        -- visible by default. Model it so the addon wiring the template's
        -- button (no own duplicate, template's shown) is testable.
        local templateName = type(template) == "table" and template.Name or template
        if templateName == "BasicFrameTemplateWithInset" then
            local close = H.NewControl(client, "Button")
            close.parent = frame
            frame.CloseButton = close
            close:Show()
            -- The template's named texture children (UIPanelTemplates.xml:
            -- Bg/TitleBg/TopTileStreaks/InsetBg, the InsetBorder* set and
            -- the BaseBasicFrameTemplate border set). Production tints
            -- them per theme via SetVertexColor, so model them as Texture
            -- controls with a parent set.
            for _, key in ipairs({
                "Bg", "TitleBg", "TopTileStreaks", "InsetBg",
                "InsetBorderTopLeft", "InsetBorderTopRight",
                "InsetBorderBottomLeft", "InsetBorderBottomRight",
                "InsetBorderTop", "InsetBorderBottom",
                "InsetBorderLeft", "InsetBorderRight",
                "TopLeftCorner", "TopRightCorner", "TopBorder",
                "BotLeftCorner", "BotRightCorner", "BottomBorder",
                "LeftBorder", "RightBorder",
            }) do
                local tex = H.NewControl(client, "Texture")
                tex.parent = frame
                frame[key] = tex
            end
        elseif templateName == "NineSlicePanelTemplate" then
            -- The setAllPoints border child. Its OnLoad applies the
            -- parent's layoutType; production applies a shipped layout
            -- explicitly via NineSliceUtil.ApplyLayoutByName. The
            -- NineSlicePanelMixin SetVertexColor tints every border
            -- piece, so install it here (a plain Frame has no region
            -- SetVertexColor).
            frame.SetVertexColor = function(self, ...) self.vertexColor = { ... } end
        elseif templateName == "UIPanelCloseButtonDefaultAnchors" then
            -- The template's OnLoad sizes the RedButton-Exit art,
            -- anchors it TOPRIGHT and shows the button; model the
            -- shown state so tests cannot hide a missing Show.
            frame:Show()
        elseif templateName == "ListHeaderVisualTemplate" then
            -- The profession category header's visual half: a 20x20
            -- collapse button on the right with its icon, and the
            -- ButtonText it anchors beside. The code half (ListHeaderMixin)
            -- is attached by production, as in Blizzard_Professions.
            local collapse = H.NewControl(client, "Button")
            collapse.parent = frame
            collapse:SetSize(20, 20)
            collapse:SetPoint("RIGHT", frame, "RIGHT", -6, 0)
            local icon = H.NewControl(client, "Texture")
            icon.parent = collapse
            collapse.Icon = icon
            frame.CollapseButton = collapse
            -- The collapse button's XML template carries
            -- mixin="CollapseButtonMixin".
            if type(env.CollapseButtonMixin) == "table" then
                for key, value in pairs(env.CollapseButtonMixin) do
                    if collapse[key] == nil then collapse[key] = value end
                end
            end
            local text = H.NewControl(client, "FontString")
            text.parent = frame
            frame.ButtonText = text
            -- The XML template carries mixin="ListHeaderVisualMixin";
            -- apply it here the way the client does.
            if type(env.ListHeaderVisualMixin) == "table" then
                for key, value in pairs(env.ListHeaderVisualMixin) do
                    if frame[key] == nil then frame[key] = value end
                end
            end
        elseif templateName == "FlatPanelBackgroundTemplate" then
            -- Two nineslice corner textures and two flat fill pieces,
            -- all tinted with PANEL_BACKGROUND_COLOR in the client.
            for _, key in ipairs({ "BottomLeft", "BottomRight", "BottomEdge", "TopSection" }) do
                local tex = H.NewControl(client, "Texture")
                tex.parent = frame
                frame[key] = tex
            end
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
    -- ( field probe ): UnitName and UnitFullName each return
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

    -- Forever returns empty realm strings; the default client keeps
    -- a realm so realm-carrying paths stay exercised.
    function env.GetMoney() return client.money end
    function env.GetRealmName() return client.nameSplit and "" or client.realm end
    function env.GetNormalizedRealmName() return client.nameSplit and "" or client.realm end
    function env.GetCurrentRegionName() return client.region end
    function env.GetZoneText() return client.zone end
    function env.GetSubZoneText() return "Mage District" end
    function env.GetRealZoneText() return "Stormwind City" end

    -- Item data for the Rune of Portals count. opts.itemCounts maps
    -- an item id to its bag count; an unknown id reads 0, mirroring the live
    -- API. GetItemInfoInstant returns the rune's own icon (a stable fake path
    -- stands in for the runtime fileID) unless opts.noItemIcons suppresses
    -- every icon, which exercises the header's hidden-icon guard.
    function env.C_Item_GetItemCount(item)
        return client.itemCounts[tonumber(item) or 0] or 0
    end
    function env.C_Item_GetItemInfoInstant(item)
        if client.noItemIcons then return nil end
        if tonumber(item) == 17032 then
            return 17032, "Item", "Consumable", "", "Interface\\Icons\\INV_Misc_Rune_01", 0, 0
        end
        return nil
    end
    env.C_Item = {
        GetItemCount = env.C_Item_GetItemCount,
        GetItemInfoInstant = env.C_Item_GetItemInfoInstant,
    }

    -- Combat state.
    function env.InCombatLockdown() return client.combat end
    function env.SetInCombatLockdownForTests(value) client.combat = value and true or false end
    function env.SetChatMessagingLockedForTests(value) client.chatMessagingLocked = value and true or false end
    function env.SetSendResultForTests(value) client.sendResult = value end

    -- Instance state. client.instanceType holds the IsInInstance
    -- kind ("party"/"raid"/"pvp") or nil for outside an instance;
    -- SetInstanceForTests flips it mid-session, mirroring a zone change.
    function env.IsInInstance()
        if not client.instanceType then return false end
        return true, client.instanceType
    end
    function env.SetInstanceForTests(kind) client.instanceType = kind end

    -- Group roster. client.groupMembers counts the whole group
    -- including the player; client.roster holds the other members by
    -- token index (party1.. for a party, raid1.. for a raid, where
    -- the raid tokens include the player at their own slot). The
    -- SetGroupForTests setter flips the roster mid-session, mirroring
    -- a group joining or filling, like SetInCombatLockdownForTests.
    function env.GetNumGroupMembers() return client.groupMembers or 0 end
    function env.IsInRaid() return client.inRaid == true end
    function env.UnitName(token)
        if token == "player" then return client.playerName end
        local prefix, index = tostring(token):match("^(%a+)(%d+)$")
        if not prefix or not index then return nil end
        local roster = client.roster
        if type(roster) ~= "table" then return nil end
        local name = roster[tonumber(index)]
        -- Roster names use the Forever shape: (firstname, surname) as
        -- two values, never a joined string.
        if type(name) == "string" then
            local first, last = name:match("^(%S+)%s+(.+)$")
            if first then return first, last end
        end
        return name
    end
    function env.SetGroupForTests(count, roster, inRaid)
        client.groupMembers = count or 0
        client.roster = roster or {}
        client.inRaid = inRaid == true
    end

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

    -- Whisper addresses may be bare names or carry a realm suffix; MuberX's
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

    -- Plain chat (/26 friendly whispers). Production guards these with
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
        -- the real client removes the channel and the remaining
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

    -- Misc globals MuberX may touch.
    function env.GetSpellName(spellID)
        for _, id in ipairs(client.knownSpells) do
            if id == tonumber(spellID) then return "Portal: " .. id end
        end
        return nil
    end
    function env.GetSpellLink(spellID)
        for _, id in ipairs(client.knownSpells) do
            if id == tonumber(spellID) then return "|Hspell:" .. id .. ":MuberX|hPortal " .. id .. "|h" end
        end
        return nil
    end
    function env.CleanUpGift() end
    function env.CursorHasItem() return false end
    function env.PickupInventoryItem() end
    function env.PickupContainerItem() end
    function env.ClearCursor() end
    function env.GetCursorInfo() return nil end
    -- Sound kit ids are opaque; the client only needs the table to exist.
    -- picks the request chime from Constants.RequestSounds, so the
    -- fake carries every grounded kit (names must match the production
    -- list; tests compare symbolically against these ids).
    env.SOUNDKIT = {
        IG_PLAYER_INVITE = 101,
        READY_CHECK = 102,
        RAID_WARNING = 103,
        RAID_BOSS_EMOTE_WARNING = 104,
        UI_RAID_BOSS_WHISPER_WARNING = 105,
        TELL_MESSAGE = 106,
        IG_PVP_UPDATE = 107,
        PVP_ENTER_QUEUE = 108,
        PVP_THROUGH_QUEUE = 109,
        IG_QUEST_LIST_COMPLETE = 110,
        LFG_ROLE_CHECK = 111,
        ALARM_CLOCK_WARNING_1 = 112,
        ALARM_CLOCK_WARNING_2 = 113,
        ALARM_CLOCK_WARNING_3 = 114,
        MAP_PING = 115,
        IG_CHAT_SCROLL_DOWN = 116,
        ITEM_REPAIR = 117,
        JEWEL_CRAFTING_FINALIZE = 118,
        FISHING_REEL_IN = 119,
        IG_QUEST_LOG_ABANDON_QUEST = 121,
    }
    -- PlaySound records the kit id so tests can prove the request sound
    -- fires (and, via the setting, that it stays silent when disabled).
    function env.PlaySound(id)
        client.sounds = client.sounds or {}
        client.sounds[#client.sounds + 1] = id
    end
    -- Party invite: the legacy global the production invite falls
    -- back to when C_PartyInfo is absent; records the invited name.
    -- SetInviteResultForTests flips the client verdict: "false"
    -- refuses the invite, "error" raises like a rejected call, and
    -- anything else accepts it.
    function env.InviteUnit(name)
        client.invites = client.invites or {}
        client.invites[#client.invites + 1] = name
        if client.inviteResult == "false" then return false end
        if client.inviteResult == "error" then error("invite rejected") end
        return true
    end
    function env.SetInviteResultForTests(value) client.inviteResult = value end
    -- C_PartyInfo is the published invite entry point; IsPartyFull
    -- reads the same roster the group setter drives.
    env.C_PartyInfo = {
        InviteUnit = env.InviteUnit,
        IsPartyFull = function()
            local cap = client.inRaid and 40 or 5
            return (client.groupMembers or 0) >= cap
        end,
        CanInvite = function() return true end,
    }
    function env.UIErrorsFrame_AddMessageEventFilter(...) end

    return client
end

-- Simulate the player's purse changing: move client.money, then fire
-- PLAYER_MONEY synchronously. The real client fires the event after the money
-- changed and documents no payload, so addMoney fires without arguments and
-- handlers must read GetMoney() themselves.
function H.clientMeta:addMoney(delta)
    delta = tonumber(delta) or 0
    self.money = math.max(0, self.money + delta)
    self:fire("PLAYER_MONEY")
end

function H.clientMeta:fire(event, ...)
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
function H.clientMeta:sendAddon(prefix, text, distribution, target)
    local fn = self.env.C_ChatInfo and self.env.C_ChatInfo.SendAddonMessage
    if not fn then error("C_ChatInfo.SendAddonMessage missing") end
    return fn(prefix, text, distribution, target)
end

function H.clientMeta:print(text)
    self.chatTexts[#self.chatTexts + 1] = tostring(text)
end

-- Place the fake cursor (see env.GetCursorPosition) for drag tests.
function H.clientMeta:SetCursor(x, y)
    self.cursorX, self.cursorY = x or 0, y or 0
end

-- Mirrors ChatFrame_OnEvent: a registered filter returning true for the event
-- keeps the line out of the chat frame. On the real client the filters run via
-- ChatFrameUtil.ProcessMessageEventFilters before display, while frames
-- registered with RegisterEvent still receive the event itself.
function H.clientMeta:chatFilterSuppresses(event, ...)
    for _, entry in ipairs(self.messageFilters or {}) do
        if entry.event == event then
            local ok, hide = pcall(entry.fn, nil, event, ...)
            if ok and hide == true then return true end
        end
    end
    return false
end

-- Simulate a client-generated system line (e.g. a not-found message from the
-- player's own whisper) without a MuberX whisper behind it.
function H.clientMeta:systemText(text)
    self.world.pendingDeliveries = self.world.pendingDeliveries or {}
    self.world.pendingDeliveries[#self.world.pendingDeliveries + 1] = {
        at = self.world.time,
        receiver = self,
        systemText = tostring(text),
    }
end

-- Simulate a system line that arrives as a secret value: the
-- engine's filter wrapper skips every message filter on secret arguments
-- (canaccessvalue gate), so the line is always displayed while the addon
-- cannot read or match it.
function H.clientMeta:systemSecretText(text)
    self.world.pendingDeliveries = self.world.pendingDeliveries or {}
    self.world.pendingDeliveries[#self.world.pendingDeliveries + 1] = {
        at = self.world.time,
        receiver = self,
        secretText = { secret = true, text = tostring(text) },
    }
end

H.NewClient = NewClient
