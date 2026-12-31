-- Booking chime playback: the saved kit resolution and the guarded
-- SOUNDKIT play, split out of PortalServices. PortalServices
-- re-exports these entry points so existing callers keep using
-- NS.Services.
local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

local Sounds = NS.Module("Services.Sounds", { "Core.Constants", "Core.Util" })
NS.Sounds = Sounds
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")

-- The driver-side chime for a new portal request is Mage-only; the
-- rider-side response chimes work for every class. The Settings tab
-- builds the switch and the kit pickers per class, and both persist
-- per character; the sound APIs are guarded like every optional
-- client surface, so a client without SOUNDKIT simply stays silent.

-- The saved kit resolved against the grounded Constants.RequestSounds
-- list: a missing, corrupt or unknown choice falls back to the given
-- default, so a bad save can never silence a chime.
local function ResolveSoundKit(field, fallback)
    local settings = MuberXDB and MuberXDB.settings
    local kit = settings and settings[field]
    if type(kit) == "string" then
        for _, entry in ipairs(ConstantsMod.RequestSounds or {}) do
            if entry.kit == kit then return kit end
        end
    end
    return fallback
end

function Sounds.ResolveRequestSoundKit()
    return ResolveSoundKit("requestSoundKit", ConstantsMod.DefaultRequestSoundKit)
end

function Sounds.ResolveAcceptSoundKit()
    return ResolveSoundKit("acceptSoundKit", ConstantsMod.DefaultAcceptSoundKit)
end

function Sounds.ResolveDeclineSoundKit()
    return ResolveSoundKit("declineSoundKit", ConstantsMod.DefaultDeclineSoundKit)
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

-- The request chime is a driver affordance: a non-mage never plays it.
local function PlayForDriver(kit)
    if not UtilMod.IsMage() then return false end
    return PlaySoundKit(kit)
end

function Sounds.PlayRequestSound()
    local settings = MuberXDB and MuberXDB.settings
    if not settings or not settings.requestSound then return false end
    return PlayForDriver(Sounds.ResolveRequestSoundKit())
end

-- Audition for the Settings Play button: plays the given kit, or the
-- resolved saved kit with none, regardless of the on/off switch, so the
-- player can hear a candidate before choosing it.
function Sounds.PlaySoundTest(kit)
    return PlayForDriver(type(kit) == "string" and kit or Sounds.ResolveRequestSoundKit())
end

-- The rider-side chime when a request is answered: the accept kit on
-- "Accepted", the decline kit on "Declined". Any other status stays
-- silent. Riders are any class, so this path has no Mage gate.
function Sounds.PlayResponseSound(status)
    local settings = MuberXDB and MuberXDB.settings
    if not settings or not settings.responseSound then return false end
    if status == "Accepted" then return PlaySoundKit(Sounds.ResolveAcceptSoundKit()) end
    if status == "Declined" then return PlaySoundKit(Sounds.ResolveDeclineSoundKit()) end
    return false
end

-- Audition for the response kit pickers, for every class: plays the
-- given kit, or the resolved saved accept kit with none, regardless
-- of the on/off switch.
function Sounds.PlayResponseSoundTest(kit)
    return PlaySoundKit(type(kit) == "string" and kit or Sounds.ResolveAcceptSoundKit())
end
