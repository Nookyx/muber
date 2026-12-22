-- Offline harness part: the scroll-frame emulation.
-- Loaded by harness.lua against the shared context table H (see there for
-- the assembly and what flows between parts).
local H = ...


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
    local bar = H.NewControl(frame.client, "Slider")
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

H.InstallScrollFrame = InstallScrollFrame
