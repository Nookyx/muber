-- Server Mage candidate discovery via the Blizzard WHO API.
-- SendWho is hardware-event restricted, so Start() must be called directly from
-- a real UI click. Results are candidates only; Net.Discovery verifies Muber users
-- through paced addon whispers before making them trusted peers.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local WhoDiscovery = NS.Module("Core.WhoDiscovery", { "Core.Util", "Core.Net.Discovery" }, { "UI.MainFrame" })
NS.WhoDiscovery = WhoDiscovery
local UtilMod = NS.Mod("Core.Util")
local DiscoveryMod = NS.Mod("Core.Net.Discovery")

local function RestoreWhoUI()
    local pending = NS.State and NS.State.whoScan
    if not pending then return end
    NS.State.whoScan = nil

    -- SetWhoToUi(false) keeps results out of the default panel. Muber does not
    -- unregister or replace events on Blizzard's FriendsFrame.
    local api = C_FriendList
    if api and type(api.SetWhoToUi) == "function" then
        pcall(api.SetWhoToUi, false)
    end
end

function WhoDiscovery.Start()
    local api = C_FriendList
    if not api or type(api.SendWho) ~= "function" or type(api.SetWhoToUi) ~= "function" or
        type(api.GetNumWhoResults) ~= "function" or type(api.GetWhoInfo) ~= "function" then
        UtilMod.Print("This client does not expose the WHO APIs needed for server-wide Mage discovery.")
        return false
    end
    if NS.State.whoScan then
        UtilMod.Print("Muber's Mage search is already running.")
        return false
    end
    local now = UtilMod.Now()
    if now - (NS.State.lastWhoScan or 0) < 60 then
        UtilMod.Print("Muber's server Mage search is cooling down. The local MuberNet scan still works.")
        return false
    end

    NS.State.lastWhoScan = now
    NS.State.whoScanSerial = (NS.State.whoScanSerial or 0) + 1
    local serial = NS.State.whoScanSerial
    NS.State.whoScan = {
        serial = serial,
    }

    local setOK, setError = pcall(api.SetWhoToUi, true)
    -- The Forever WHO wrapper has been inconsistent about the optional filters
    -- structure across client builds. Use the documented class query syntax
    -- instead of constructing SendWhoFilters (which caused a raceIDs schema
    -- validation error on this realm).
    local sendOK, sendError = pcall(api.SendWho, 'c-"Mage"')
    if not setOK or not sendOK then
        RestoreWhoUI()
        UtilMod.Print("The server Mage search could not start: " .. tostring(setError or sendError) .. ".")
        return false
    end

    UtilMod.After(20, function()
        if NS.State and NS.State.whoScan and NS.State.whoScan.serial == serial then
            RestoreWhoUI()
            UtilMod.Print("The server Mage search did not return results (the server may have throttled /who).")
        end
    end, "WHO timeout")
    UtilMod.Print("Searching the server's online Mage list. Muber will quietly verify addon users it finds.")
    return true
end

function WhoDiscovery.HandleResults()
    if not NS.State or not NS.State.whoScan then return end
    RestoreWhoUI()

    local api = C_FriendList
    local okCount, count, total = pcall(api.GetNumWhoResults)
    if not okCount then
        UtilMod.Print("Muber could not read the server Mage search results.")
        return
    end
    count = math.min(UtilMod.Num(count, 0) or 0, 50)
    total = UtilMod.Num(total, 0) or count

    local discovered, unique = 0, {}
    for index = 1, count do
        local okInfo, info = pcall(api.GetWhoInfo, index)
        if okInfo and type(info) == "table" then
            local name = UtilMod.Str(info.fullName or info.name, 80)
            local classToken = UtilMod.Str(info.filename, 20)
            classToken = classToken and classToken:upper() or nil
            -- WHO names are an untrusted suggestion. Only a later reply to a
            -- MUBER whisper can make the character a verified client.
            local display = name and UtilMod.CleanPlayerName(name)
            local key = display and UtilMod.NameKey(display)
            if display and (not classToken or classToken == "MAGE") and
                not unique[key] and not UtilMod.IsPlayerName(display) then
                unique[key] = true
                if DiscoveryMod.Discover(display, "WHO", nil, display) then discovered = discovered + 1 end
            end
        end
    end

    UtilMod.Print(string.format("Server Mage search returned %d of %d result(s); %d new Muber contact(s) queued for quiet verification.",
        count, total, discovered))
    if total > count then
        UtilMod.Print("The WHO directory is capped at 50 visible results. MuberNet and verified-peer gossip can add more candidates over time.")
    end
    local queued = DiscoveryMod.WhisperRound("confirm", true)
    UtilMod.Print(queued .. " paced Muber verification request(s) queued. WHO results are not treated as contacts until they reply.")
    NS.Mod("UI.MainFrame"):Refresh()
end

