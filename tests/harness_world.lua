-- Offline harness part: the world, client and frame metatables.
-- Loaded by harness.lua against the shared context table H (see there for
-- the assembly and what flows between parts).
local H = ...


local worldMeta = {}
worldMeta.__index = worldMeta

local clientMeta = {}
clientMeta.__index = clientMeta

local frameMeta = {}
frameMeta.__index = frameMeta

-- Forward declaration: CreateFontString/CreateTexture below build child
-- controls; the constructor itself is defined after the metatable.
local NewControl

-- Combat lockdown: the client rejects protected frame mutations
-- while locked. Hide is the one exception (not a protected call);
-- everything else here errors, mirroring ADDON_ACTION_BLOCKED, so
-- a production path that mutates UI in combat fails the suite
-- instead of only in game.
local function AssertUnlocked(self, method)
    if self.client and self.client.combat then
        error(method .. " is not allowed during combat lockdown", 3)
    end
end

function frameMeta:Show() AssertUnlocked(self, "Show"); self.shown = true end
function frameMeta:Hide() self.shown = false end
function frameMeta:IsShown() return self.shown and true or false end
function frameMeta:SetShown(shown) if shown then AssertUnlocked(self, "SetShown") end; self.shown = shown and true or false end
function frameMeta:SetParent(parent) AssertUnlocked(self, "SetParent"); self.parent = parent end
function frameMeta:ClearPoints() self.points = nil end
function frameMeta:ClearAllPoints() self.points = nil end
function frameMeta:SetAllPoints(relativeTo)
    self.points = nil
    self:SetPoint("TOPLEFT", relativeTo or self.parent, "TOPLEFT")
    self:SetPoint("BOTTOMRIGHT", relativeTo or self.parent, "BOTTOMRIGHT")
end
function frameMeta:SetPoint(point, relativeTo, relPoint, x, y)
    AssertUnlocked(self, "SetPoint")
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
function frameMeta:GetFrameLevel() return self.level or 0 end
function frameMeta:SetAlpha(alpha) self.alpha = alpha end
function frameMeta:EnableMouse(enabled) AssertUnlocked(self, "EnableMouse"); self.mouseEnabled = enabled and true or false end
function frameMeta:RegisterForDrag(...) AssertUnlocked(self, "RegisterForDrag"); self.dragRegisters = (self.dragRegisters or 0) + 1 end
function frameMeta:SetOwner(...) AssertUnlocked(self, "SetOwner"); self.owner = true end
function frameMeta:ClearLines() self.lines = {} end
function frameMeta:AddLine(...) self.lines = self.lines or {}; self.lines[#self.lines + 1] = { ... } end
function frameMeta:SetWrapText(text) self.wrappedText = text end

function frameMeta:SetScript(name, fn)
    -- The real client rejects click handlers on FontStrings ("script type not
 -- supported by this object"); hover handlers are fine, so Blizzard's own
    -- AddonList sets OnEnter/OnLeave on FontStrings (AddonList.lua:745). Mirror
    -- the rejection here so a FontString click bug fails the suite instead of
    -- surfacing only on the live client.
    if self.kind == "FontString" and name == "OnClick" then
        error("FontString:SetScript(): Cannot assign script handler for 'onclick' (script type not supported by this object)", 2)
    end
    -- Only Button (and its subclasses) supports OnClick: a plain Frame
    -- rejects it the same way ( playtest, the dropdown dismiss).
    if self.kind == "Frame" and name == "OnClick" then
        error("Frame:SetScript(): Cannot assign script handler for 'onclick' (script type not supported by this object)", 2)
    end
    if name == "OnEvent" then
        self.scripts.OnEvent = fn
        return
    end
    self.scripts[name] = fn
end
function frameMeta:GetScript(name) return self.scripts[name] end
-- Region/Button APIs the shipped ListHeader mixins call; no-ops here
-- (positions and hover state are not asserted for section headers).
function frameMeta:SetPushedTextOffset(...) end
function frameMeta:IsMouseMotionFocus() return false end
function frameMeta:AdjustPointsOffset(...) end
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

-- State textures mirror the client: a file asset becomes a child
-- texture the button owns, retrievable through Get*Texture() for
-- recoloring. A texture table passed in is kept as-is.
local function setStateTexture(self, field, texField, asset)
    self[field] = asset
    if type(asset) == "table" then
        self[texField] = asset
    else
        local tex = self:CreateTexture(nil, "ARTWORK")
        tex:SetTexture(asset)
        self[texField] = tex
    end
end
function frameMeta:SetNormalTexture(asset) setStateTexture(self, "normalTexture", "_normalTex", asset) end
function frameMeta:SetPushedTexture(asset) setStateTexture(self, "pushedTexture", "_pushedTex", asset) end
function frameMeta:SetHighlightTexture(asset) setStateTexture(self, "highlightTexture", "_highlightTex", asset) end
function frameMeta:SetDisabledTexture(asset) setStateTexture(self, "disabledTexture", "_disabledTex", asset) end
function frameMeta:GetNormalTexture() return self._normalTex end
function frameMeta:GetPushedTexture() return self._pushedTex end
function frameMeta:GetHighlightTexture() return self._highlightTex end
function frameMeta:GetDisabledTexture() return self._disabledTex end
-- Buttons own one FontString for their label; cache it so the
-- text color persists across SetText calls like on the client.
-- The client creates the FontString on the first SetText, so
-- GetFontString() before that returns nil: a factory that colors
-- the text before setting it silently colors nothing in game.
function frameMeta:GetFontString()
    -- A plain Button also needs a font object (SetNormalFontObject or
    -- a template's NormalFont): without one the client renders no
    -- label at all, however often SetText ran.
    if not self._hasText or not (self.normalFontObject or self.template) then return nil end
    if not self._fontString then
        self._fontString = self:CreateFontString(nil, "OVERLAY")
    end
    return self._fontString
end
function frameMeta:SetColorTexture(...)
    -- Mirror the client: SetColorTexture needs colorR/G/B (alpha optional).
    -- Lua truncates a function call that is not the last argument to a single
    -- value, so SetColorTexture(unpack(gold), 1) would pass only (gold[1], 1)
    -- and the client rejects it (the window-open crash).
    local r, g, b = ...
    if type(r) ~= "number" or type(g) ~= "number" or type(b) ~= "number" then
        error("SetColorTexture needs colorR/G/B numbers", 2)
    end
    self.colorTexture = { ... }
    -- A solid fill replaces any atlas art on the same texture.
    self.atlas = nil
end
function frameMeta:SetTexture(path, hWrap, vWrap)
    self.texture = path
    self.wrapModes = { hWrap, vWrap }
    -- A texture replaces any atlas art on the same region.
    self.atlas = nil
    -- The client takes the tile size when the texture is set; record
    -- whether both tile flags were already on so tests pin the
    -- points -> flags -> texture order.
    self.tileFlagsBeforeTexture = self.horizTile and self.vertTile
end
function frameMeta:SetTexCoord(...)
    -- The client rejects tex coords once a mask is attached.
    if self.masks then error("Texture:SetTextCoord(): Cannot set tex coords when texture has mask.", 2) end
    self.texCoords = { ... }
end
-- The client derives the tile size from the texture's current size;
-- setting the flags while the texture is still degenerate-size tiles
-- at 1px and stretches after the first tile. Record whether points
-- were already set so tests pin the order.
function frameMeta:SetHorizTile(v) self.horizTile = v; self.tileSetAfterPoints = next(self.points) ~= nil end
function frameMeta:SetVertTile(v) self.vertTile = v; self.tileSetAfterPoints = next(self.points) ~= nil end
-- Atlas natural sizes for the atlases the addon draws, from the
-- Forever atlas index. With useAtlasSize the client resizes the
-- texture to the atlas, so the fake must too: a caller that later
-- swaps to a solid fill without resetting the size keeps the
-- oversized texture in the real client, and only a size-modeling
-- fake can catch that.
local ATLAS_SIZES = {
    ["checkmark-minimal"] = { 30, 29 },
    ["perks-clock"] = { 15, 16 },
}
function frameMeta:SetAtlas(atlas, useAtlasSize)
    self.atlas = atlas
    -- Atlas art replaces any solid fill or texture on the same region.
    self.colorTexture = nil
    self.texture = nil
    if useAtlasSize and ATLAS_SIZES[atlas] then
        self.width, self.height = ATLAS_SIZES[atlas][1], ATLAS_SIZES[atlas][2]
    end
end
function frameMeta:SetNormalAtlas(atlas) self.normalAtlas = atlas end
function frameMeta:RegisterForClicks(...) self.clicksRegistered = { ... } end
function frameMeta:GetText() return self.text end
function frameMeta:SetTextColor(...) self.textColor = { ... } end
function frameMeta:SetText(text) self.text = text; self._hasText = true; self:InvalidateLayout() end
function frameMeta:SetFormattedText(format, ...)
    local text = string.format(tostring(format), ...)
    self.text = text
    return text
end
function frameMeta:GetTextHeight() return 14 end
function frameMeta:GetTextWidth() return #tostring(self.text or "") * 7 end
-- Measured string width, modeled on 12px FRIZQT advances: capitals
-- ~9.4px, lowercase and digits ~6.2px, space 3.4px, colon 4.2px,
-- anything else 5.2px. Production code prices the rate label from
-- this (the real client's GetStringWidth), never from a flat pitch.
function frameMeta:GetStringWidth()
    local width = 0
    for char in tostring(self.text or ""):gmatch(".") do
        if char:match("[A-Z]") then width = width + 9.4
        elseif char:match("[a-z0-9]") then width = width + 6.2
        elseif char == " " then width = width + 3.4
        elseif char == ":" then width = width + 4.2
        else width = width + 5.2 end
    end
    return width
end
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
-- CheckButton state. Forever's UICheckButtonTemplate does not
-- auto-toggle, so state is only what production sets; default unchecked.
function frameMeta:GetChecked() return self.checked and true or false end
function frameMeta:SetChecked(checked) self.checked = checked and true or false end
function frameMeta:SetNormalFontObject(font) self.normalFontObject = font end
function frameMeta:SetHighlightFontObject(font) self.highlightFontObject = font end
function frameMeta:StartMoving() self.moving = true end
function frameMeta:StopMovingOrSizing() self.moving = false end

local VALID_DRAW_LAYERS = {
    BACKGROUND = true, BORDER = true, ARTWORK = true,
    HIGHLIGHT = true, OVERLAY = true, TOOLTIP = true,
}

-- Child creation (labels, textures). Children inherit the frame methods.
-- The real client applies the template/font name passed as the third
-- argument; record it so tests can pin which font a label uses (the UI's
-- CreateLabel passes the font object here).
function frameMeta:CreateFontString(name, layer, template)
    if layer ~= nil and not VALID_DRAW_LAYERS[layer] then
        error("bad argument #2 to 'CreateFontString' (invalid draw layer '" .. tostring(layer) .. "')", 2)
    end
    local fs = NewControl(self.client, "FontString", name)
    fs.layer = layer
    if template then fs.fontObject = template end
    return fs
end
-- Draw layers are a closed set on the client: an unknown layer is a
-- bad-argument error (the "PUSHED" Modern crash). Reject it here so a
-- test that builds the window fails instead of passing offline.
function frameMeta:CreateTexture(name, layer, template)
    if layer ~= nil and not VALID_DRAW_LAYERS[layer] then
        error("bad argument #2 to 'CreateTexture' (invalid draw layer '" .. tostring(layer) .. "')", 2)
    end
    local tex = NewControl(self.client, "Texture", name)
    tex.layer = layer
    return tex
end

function frameMeta:CreateMaskTexture(name, layer)
    local mask = NewControl(self.client, "Texture", name)
    mask.layer = layer
    mask.isMaskTexture = true
    return mask
end

function frameMeta:AddMaskTexture(mask)
    self.masks = self.masks or {}
    self.masks[#self.masks + 1] = mask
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

-- Kind gates: a hand-written static table of kind-specific
-- methods (tools/gen-api-surface.py does not emit Lua; the
-- snapshot it writes feeds only tools/check.lua check 12). A
-- method whose gate excludes the frame's kind returns nil
-- through the metatable, exactly like the client, so
-- `type(x.Method) == "function"` guards still work and a direct
-- wrong-kind call errors instead of passing offline. Universal
-- Frame/Region/Script methods are not gated. DropdownButton
-- inherits the Button API. Add a gate here when a wrong-kind
-- call is caught in game, not by regenerating the snapshot.
local KIND_GATES = {
    SetTextColor = { FontString = true, EditBox = true },
    SetWordWrap = { FontString = true },
    SetAtlas = { Texture = true },
    SetColorTexture = { Texture = true },
    SetTexCoord = { Texture = true },
    SetHorizTile = { Texture = true },
    SetVertTile = { Texture = true },
    SetMask = { Texture = true },
    AddMaskTexture = { Texture = true },
    SetTexture = { Texture = true },
    GetFontString = { Button = true },
    GetDisabledTexture = { Button = true },
    GetHighlightTexture = { Button = true },
    GetNormalTexture = { Button = true },
    GetPushedTexture = { Button = true },
    GetTextHeight = { Button = true },
    GetTextWidth = { Button = true },
    RegisterForClicks = { Button = true },
    SetDisabledTexture = { Button = true },
    SetHighlightFontObject = { Button = true },
    SetHighlightTexture = { Button = true },
    SetNormalAtlas = { Button = true },
    SetNormalFontObject = { Button = true },
    SetNormalTexture = { Button = true },
    SetPushedTexture = { Button = true },
    GetChecked = { CheckButton = true },
    SetChecked = { CheckButton = true },
    ClearFocus = { EditBox = true },
    SetAutoFocus = { EditBox = true },
    SetMaxLetters = { EditBox = true },
    SetNumeric = { EditBox = true },
    GetValue = { Slider = true, StatusBar = true },
    SetValue = { Slider = true, StatusBar = true },
    SetMinMaxValues = { Slider = true, StatusBar = true },
    AddMessage = { MessageFrame = true },
    SetText = { FontString = true, Button = true, EditBox = true, Tooltip = true },
    GetText = { FontString = true, Button = true, EditBox = true, Tooltip = true },
    SetFont = { FontString = true, Button = true, EditBox = true },
    SetFontObject = { FontString = true, Button = true, EditBox = true },
    SetFormattedText = { FontString = true, Button = true },
    SetJustifyH = { FontString = true, EditBox = true },
    SetJustifyV = { FontString = true, EditBox = true },
    Disable = { Button = true, CheckButton = true, EditBox = true, Slider = true },
    Enable = { Button = true, CheckButton = true, EditBox = true, Slider = true },
    IsEnabled = { Button = true, CheckButton = true, EditBox = true, Slider = true },
    SetEnabled = { Button = true, CheckButton = true, EditBox = true, Slider = true },
}
local function gatedIndex(t, k)
    local gate = KIND_GATES[k]
    if gate then
        local kind = t.kind == "DropdownButton" and "Button" or t.kind
        if not gate[kind] then return nil end
    end
    return frameMeta[k]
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
    }, { __index = gatedIndex })
    -- SetVertexColor is SimpleRegionAPI on the real client: it exists on
    -- regions and textures, not on Button or Frame. Attach it only to
    -- Texture-kind controls so tests cannot hide a Button call that would
    -- error in-game (the minimap playtest error).
    if kind == "Texture" then
        frame.SetVertexColor = function(self, ...) self.vertexColor = { ... } end
    end
    -- Test option mirroring a client without Texture:SetAtlas (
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

H.worldMeta = worldMeta
H.clientMeta = clientMeta
H.frameMeta = frameMeta
H.NewControl = NewControl
