local ADDON_NAME, NS = ...
local Bad = NS.Module("Core.Bad", {})
local function read(frame)
    return frame.width
end
