-- Offline harness part: absolute-rect resolution for geometry
-- invariant tests (no overlap, no cutoff). Loaded by harness.lua
-- against the shared context table H.
--
-- The fake frames record raw anchor points (tests/harness_world.lua)
-- and sizes, but never resolve them: CreateFrame does not even
-- record the parent. Rect therefore follows the FIRST anchor's
-- relativeTo chain (the primary anchor in the client; any second
-- point is a constraint the first already satisfies in this UI)
-- until a frame with no points, which is taken as the window
-- origin (0, 0) at its own width/height.
--
-- Coordinates are y-down, { left, top, right, bottom }. A control
-- with no recorded width/height resolves to a zero-area rect at
-- its anchor: FontStrings auto-size to their text in the client
-- and the harness does not measure text, so text fit is proven
-- arithmetically from pitch constants (see ui_find_test.lua
-- MUB-78), never from a resolved label width.
local H = ...

local function anchorOf(rect, anchor)
    local midX = (rect.left + rect.right) / 2
    local midY = (rect.top + rect.bottom) / 2
    if anchor == "TOPLEFT" then return rect.left, rect.top
    elseif anchor == "TOP" then return midX, rect.top
    elseif anchor == "TOPRIGHT" then return rect.right, rect.top
    elseif anchor == "LEFT" then return rect.left, midY
    elseif anchor == "RIGHT" then return rect.right, midY
    elseif anchor == "BOTTOMLEFT" then return rect.left, rect.bottom
    elseif anchor == "BOTTOM" then return midX, rect.bottom
    elseif anchor == "BOTTOMRIGHT" then return rect.right, rect.bottom
    else return midX, midY end -- CENTER and anything else
end

local function resolve(frame, seen)
    if seen[frame] then error("anchor cycle resolving rect") end
    seen[frame] = true
    local w, h = frame.width or 0, frame.height or 0
    local point = frame.points and frame.points[1]
    local relativeTo = point and point[2]
    if not point or type(relativeTo) ~= "table" or not relativeTo.points then
        return { left = 0, top = 0, right = w, bottom = h }
    end
    local base = resolve(relativeTo, seen)
    local ax, ay = anchorOf(base, point[3])
    -- WoW offsets: +x right, +y up. Convert to y-down.
    local ownX, ownY = ax + (point[4] or 0), ay - (point[5] or 0)
    local left, top
    local anchor = point[1]
    if anchor == "TOPLEFT" then left, top = ownX, ownY
    elseif anchor == "TOP" then left, top = ownX - w / 2, ownY
    elseif anchor == "TOPRIGHT" then left, top = ownX - w, ownY
    elseif anchor == "LEFT" then left, top = ownX, ownY - h / 2
    elseif anchor == "RIGHT" then left, top = ownX - w, ownY - h / 2
    elseif anchor == "BOTTOMLEFT" then left, top = ownX, ownY - h
    elseif anchor == "BOTTOM" then left, top = ownX - w / 2, ownY - h
    elseif anchor == "BOTTOMRIGHT" then left, top = ownX - w, ownY - h
    else left, top = ownX - w / 2, ownY - h / 2 end -- CENTER
    return { left = left, top = top, right = left + w, bottom = top + h }
end

function H.Rect(frame) return resolve(frame, {}) end

-- Strict interior intersection: sharing an edge is not overlap,
-- and zero-area rects (auto-sized text) never overlap anything.
function H.Overlaps(a, b)
    return a.left < b.right and b.left < a.right
        and a.top < b.bottom and b.top < a.bottom
end

function H.Within(inner, outer)
    return inner.left >= outer.left and inner.right <= outer.right
        and inner.top >= outer.top and inner.bottom <= outer.bottom
end

H.harness.rect = H.Rect
H.harness.overlaps = H.Overlaps
H.harness.within = H.Within
