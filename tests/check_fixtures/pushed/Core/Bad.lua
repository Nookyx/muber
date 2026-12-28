local ADDON_NAME, NS = ...
local Bad = NS.Module("Core.Bad", {})
local function build(frame)
    frame:CreateTexture(nil, "PUSHED")
end
