-- Request-sound playback for booking chimes: the saved kit
-- resolution and the guarded SOUNDKIT play, split out of
-- PortalServices. PortalServices re-exports these entry points
-- so existing callers keep using NS.Services.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local Sounds = NS.Module("Services.Sounds", { "Core.Constants", "Core.Util" })
NS.Sounds = Sounds
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")

-- the driver-side chime for a new portal request. The Settings tab
-- only builds the switch and the kit picker for Mages, and both persist per
-- character; the sound APIs are guarded like every optional client surface,
-- so a client without SOUNDKIT simply stays silent.

-- The saved kit resolved against the grounded Constants.RequestSounds list:
-- a missing, corrupt or unknown choice falls back to the default invite
-- chime, so a bad save can never silence the request sound.
function Sounds.ResolveRequestSoundKit()
    local settings = MuberDB and MuberDB.settings
    local kit = settings and settings.requestSoundKit
    if type(kit) == "string" then
        for _, entry in ipairs(ConstantsMod.RequestSounds or {}) do
            if entry.kit == kit then return kit end
        end
    end
    return ConstantsMod.DefaultRequestSoundKit
end

-- Play one kit by SOUNDKIT name; guarded like the client's sound surface,
-- so a client without PlaySound or without the kit stays silent.
local function PlaySoundKit(kit)
    if type(PlaySound) ~= "function" or type(SOUNDKIT) ~= "table" then return false end
    local id = SOUNDKIT[kit]
    if not id then return false end
    pcall(PlaySound, id)
    return true
end

function Sounds.PlayRequestSound()
    if not UtilMod.IsMage() then return false end
    local settings = MuberDB and MuberDB.settings
    if not settings or not settings.requestSound then return false end
    return PlaySoundKit(Sounds.ResolveRequestSoundKit())
end

-- Distinct accept chime (Quest Complete) so an accepted booking
-- reads differently from the incoming-request chime. Same guards:
-- driver-only, the request-sound switch, guarded sound APIs.
function Sounds.PlayAcceptSound()
    if not UtilMod.IsMage() then return false end
    local settings = MuberDB and MuberDB.settings
    if not settings or not settings.requestSound then return false end
    return PlaySoundKit("IG_QUEST_LIST_COMPLETE")
end

-- Audition for the Settings Play button: plays the given kit, or the
-- resolved saved kit with none, regardless of the on/off switch, so the
-- player can hear a candidate before choosing it.
function Sounds.PlaySoundTest(kit)
    if not UtilMod.IsMage() then return false end
    return PlaySoundKit(type(kit) == "string" and kit or Sounds.ResolveRequestSoundKit())
end
