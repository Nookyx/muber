-- Offline harness part: the WowScrollBox + MinimalScrollBar emulation.
-- Loaded by harness.lua against the shared context table H.
local H = ...

-- Mirrors the Forever ScrollBox model (Blizzard_SharedXML/Shared/Scroll):
-- scrolling is percentage based. The derived extent is the scrollable
-- child's height, the visible extent is the box height, and the wheel
-- pans by the pan-extent percentage times the wheel scalar (2.0, the
-- ScrollController default). FullUpdate clamps the percentage to the
-- new range but retains it, so a refresh never resets the view to the
-- top; a child resize triggers a full update like the client's
-- OnScrollTargetSizeChanged. The managed visibility behavior shows
-- the bar exactly when the content overflows the viewport.
local function InstallScrollBox(frame)
    frame.scrollPercentage = 0
    frame.panExtent = nil
    frame.view = nil
    frame.scrollTarget = nil
    frame.scrollBoxCallbacks = {}

    local function FindScrollTarget()
        if frame.scrollTarget then return frame.scrollTarget end
        local client = frame.client
        if not client then return nil end
        for _, candidate in ipairs(client.frames or {}) do
            if candidate ~= frame and candidate.scrollable and candidate.parent == frame then
                frame.scrollTarget = candidate
                -- The client re-layouts on scroll-target resize; hook it
                -- once so the range tracks the child in tests.
                if not candidate.__scrollBoxResizeHooked then
                    candidate.__scrollBoxResizeHooked = true
                    local baseSetSize, baseSetHeight = candidate.SetSize, candidate.SetHeight
                    candidate.SetSize = function(self, w, h)
                        baseSetSize(self, w, h)
                        if frame.view then frame:FullUpdate(true) end
                    end
                    candidate.SetHeight = function(self, h)
                        baseSetHeight(self, h)
                        if frame.view then frame:FullUpdate(true) end
                    end
                end
                return candidate
            end
        end
        return nil
    end
    frame.__FindScrollTarget = FindScrollTarget

    function frame:Init(view)
        self:SetView(view)
        self:ScrollToBegin()
    end
    function frame:SetView(view)
        local oldView = self.view
        self.view = view
        if oldView then self:FullUpdate(true) end
    end
    function frame:GetView() return self.view end
    function frame:GetScrollTarget() return FindScrollTarget() end
    function frame:GetVisibleExtent() return self.height or 0 end
    function frame:GetDerivedExtent()
        local target = FindScrollTarget()
        return target and (target.height or 0) or 0
    end
    function frame:GetDerivedScrollRange()
        local range = self:GetDerivedExtent() - self:GetVisibleExtent()
        return range > 0 and range or 0
    end
    function frame:GetDerivedScrollOffset()
        return self:GetDerivedScrollRange() * self:GetScrollPercentage()
    end
    function frame:GetScrollPercentage() return self.scrollPercentage or 0 end
    function frame:SetScrollPercentage(percentage)
        percentage = math.max(0, math.min(1, percentage or 0))
        self.scrollPercentage = percentage
    end
    function frame:ScrollToBegin() self:SetScrollPercentage(0) end
    function frame:ScrollToEnd() self:SetScrollPercentage(1) end
    function frame:ScrollToOffset(offset)
        local range = self:GetDerivedScrollRange()
        if range > 0 then self:SetScrollPercentage(offset / range) end
    end
    function frame:HasScrollableExtent()
        local visible = self:GetVisibleExtent()
        local extent = self:GetDerivedExtent()
        return extent > visible and visible > 0
    end
    function frame:GetVisibleExtentPercentage()
        local extent = self:GetDerivedExtent()
        return extent > 0 and self:GetVisibleExtent() / extent or 0
    end
    function frame:GetPanExtent()
        if self.panExtent then return self.panExtent end
        return self:GetDerivedExtent()
    end
    function frame:SetPanExtent(panExtent) self.panExtent = panExtent end
    function frame:GetPanExtentPercentage()
        local range = self:GetDerivedScrollRange()
        if range > 0 then return self:GetPanExtent() / range end
        return 0.1
    end
    function frame:CalculatePanExtentPercentage()
        local range = self:GetDerivedScrollRange()
        if range > 0 then return self:GetPanExtent() / range end
        return 0
    end
    function frame:GetWheelPanPercentage()
        local percentage = self:GetPanExtentPercentage() * 2.0
        return math.max(0, math.min(1, percentage))
    end
    function frame:RegisterCallback(event, callback, arg)
        self.scrollBoxCallbacks[#self.scrollBoxCallbacks + 1] = { event, callback, arg }
    end
    function frame:EnableMouseWheel(enabled) self.mouseWheelEnabled = enabled and true or false end
    function frame:FullUpdate()
        FindScrollTarget()
        if self:GetDerivedScrollRange() == 0 then
            self.scrollPercentage = 0
        end
        if self.ScrollBar and self.managedVisibility then
            self.ScrollBar:SetShown(self:HasScrollableExtent())
        end
    end

    -- ScrollBox.xml OnMouseWheel -> ScrollControllerMixin.OnMouseWheel:
    -- down pans increase, up pans decrease.
    frame:SetScript("OnMouseWheel", function(self, value)
        local pan = self:GetWheelPanPercentage()
        if value < 0 then
            self:SetScrollPercentage(self:GetScrollPercentage() + pan)
        else
            self:SetScrollPercentage(self:GetScrollPercentage() - pan)
        end
    end)

    -- A resize re-layouts in the client; mirror it when a view is set.
    local baseSetSize = frame.SetSize
    frame.SetSize = function(self, w, h)
        baseSetSize(self, w, h)
        if self.view then self:FullUpdate(true) end
    end
end

-- MinimalScrollBar is an EventFrame (VerticalScrollBarTemplate). The
-- production code only wires it through ScrollUtil, so the emulation
-- records the Init extents ScrollUtil passes and nothing more.
local function InstallMinimalScrollBar(frame)
    frame.scrollBarVisibleExtent = nil
    frame.scrollBarPanExtent = nil
    function frame:Init(visibleExtentPercentage, panExtentPercentage)
        self.scrollBarVisibleExtent = visibleExtentPercentage
        self.scrollBarPanExtent = panExtentPercentage
    end
end

H.InstallScrollBox = InstallScrollBox
H.InstallMinimalScrollBar = InstallMinimalScrollBar
