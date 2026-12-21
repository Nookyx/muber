-- Slash command entry points.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local Commands = NS.Module("Core.Commands", { "Core.Util", "Services.PortalServices", "Core.Net.Diagnostics", "Core.Net.Discovery", "Core.Net.Transport", "Core.Net.Presence", "UI.MainFrame", "UI.MinimapButton" })
NS.Commands = Commands
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local ServicesMod = NS.Mod("Services.PortalServices")
local DiagnosticsMod = NS.Mod("Core.Net.Diagnostics")
local DiscoveryMod = NS.Mod("Core.Net.Discovery")
local TransportMod = NS.Mod("Core.Net.Transport")
local UIMod = NS.Mod("UI.MainFrame")
local MinimapMod = NS.Mod("UI.MinimapButton")

local function ResolvePortal(value)
    if not value then return nil end
    return ConstantsMod.PortalByName[string.lower(value)]
end

function Commands.Help()
    UtilMod.Print("/muber - open the Muber window")
    UtilMod.Print("Muber automatically joins MuberNet and announces client presence; portal advertising is separate and requires learned Portal spells.")
    UtilMod.Print("/muber on | off - connect and offer portals, or stop offering (network stays connected)")
    UtilMod.Print("/muber disconnect - leave the Muber network (/muber on or /muber connect rejoins)")
    UtilMod.Print("/muber test - run a single-client network self-test")
    UtilMod.Print("/muber scan - refresh MuberNet and known whisper contacts")
    UtilMod.Print("/muber status - show network status")
    UtilMod.Print("/muber peers - show verified contacts, direct clients, providers and unverified suggestions by source")
    UtilMod.Print("/muber price <gold> | price <destination> <gold>")
    UtilMod.Print("/muber free | paid | dest <destination>")
    UtilMod.Print("/muber accept <number> | decline <number>")
    UtilMod.Print("/muber minimap reset - restore the default minimap button position (the button is draggable)")
    UtilMod.Print("Destinations: Stormwind, Ironforge, Darnassus, Orgrimmar, Undercity, Thunder Bluff")
end

-- MUB-29: single rejoin path shared by the /muber connect command and the
-- Network tab toggle button. MUB-21: Reconnect also clears an explicit
-- disconnect so presence can announce again.
function Commands.Connect()
    TransportMod.Reconnect()
    NS.Mod("Core.Net.Presence").SetEnabled(true)
    UtilMod.Print("Muber network presence enabled.")
    if UIMod then UIMod:Refresh() end
end

-- MUB-29: single leave path shared by /muber disconnect and the Network tab
-- toggle button. Services.Disconnect broadcasts offline, stops offering,
-- disables presence and leaves MuberNet.
function Commands.Disconnect()
    ServicesMod.Disconnect()
end

local function HandleSlashCommand(input)
    local command, rest = tostring(input or ""):match("^(%S*)%s*(.-)$")
    command = string.lower(command or "")

    if command == "" or command == "show" then
        UIMod:Show()
    elseif command == "help" then
        Commands.Help()
    elseif command == "test" or command == "nettest" then
        DiagnosticsMod.Run()
    elseif command == "connect" then
        Commands.Connect()
    elseif command == "disconnect" then
        Commands.Disconnect()
    elseif command == "join" or command == "retry" then
        -- MUB-21: Reconnect clears an explicit disconnect; otherwise this is
        -- the same as the old CheckChannel(true) retry.
        TransportMod.Reconnect()
        UtilMod.Print("Muber is checking its automatic MuberNet connection.")
    elseif command == "on" then
        ServicesMod.SetOnline(true)
    elseif command == "off" then
        ServicesMod.SetOnline(false)
    elseif command == "scan" then
        ServicesMod.ScanForMages()
    elseif command == "seed" or command == "community" then
        UtilMod.Print("Manual seeds and WoW Communities are no longer required. Muber discovers peers automatically through MuberNet and verified whispers.")
    elseif command == "peers" or command == "peer" then
        DiagnosticsMod.ReportPeers()
    elseif command == "status" then
        UtilMod.Print("Portal service: " .. (MuberDB.online and "OFFERING" or "NOT OFFERING") .. "; enabled portals: " .. #ServicesMod.EnabledPortals())
        UtilMod.Print("Network: " .. TransportMod.StatusText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
        UtilMod.Print("Automatic discovery: " .. DiscoveryMod.StatusText())
        UtilMod.Print("Valid incoming Muber packets this session: " .. tostring(NS.State.validAddonMessages or 0))
    elseif command == "free" then
        ServicesMod.SetFree(true)
    elseif command == "paid" then
        ServicesMod.SetFree(false)
    elseif command == "price" then
        local destination, amount = rest:match("^(.-)%s+(%d+)$")
        if destination and amount then
            local portal = ResolvePortal(destination)
            if portal then
                ServicesMod.SetPrice(portal.code, amount)
            else
                UtilMod.Print("Unknown portal destination: " .. destination)
            end
        else
            local amountOnly = tonumber(rest)
            if amountOnly then
                ServicesMod.SetPrice(nil, amountOnly)
            else
                UtilMod.Print("Usage: /muber price <gold> OR /muber price <destination> <gold>")
            end
        end
    elseif command == "dest" or command == "destination" then
        local portal = ResolvePortal(rest)
        if not portal then
            UtilMod.Print("Unknown destination. Use /muber help to see the list.")
        elseif portal.faction ~= UtilMod.Faction() then
            UtilMod.Print("That portal is not available to your faction.")
        else
            ServicesMod.SetDestination(portal.code, not MuberDB.destinations[portal.code])
        end
    elseif command == "accept" or command == "decline" then
        local index = tonumber(rest)
        if not index or index < 1 then
            UtilMod.Print("Usage: /muber accept <number> OR /muber decline <number>")
        else
            ServicesMod.ReplyToRequest(math.floor(index), command == "accept")
        end
    elseif command == "minimap" then
        if rest == "reset" then
            MinimapMod:ResetPosition()
            UtilMod.Print("Minimap button position reset.")
        else
            UtilMod.Print("Usage: /muber minimap reset - restore the default minimap button position, or drag the button to move it.")
        end
    elseif command == "debug" then
        TransportMod.RefreshChannel()
        UtilMod.Print("Realm identity: " .. tostring(UtilMod.RealmName() or "hidden by client")
            .. "; region: " .. tostring(UtilMod.RegionName() or "unknown")
            .. "; faction: " .. tostring(UtilMod.Faction()))
        UtilMod.Print("Network channel: " .. tostring(NS.NetworkChannel) .. "; local channel ID: " .. tostring(TransportMod.channelID))
        UtilMod.Print("Automatic discovery: " .. DiscoveryMod.StatusText())
        local restricted = "unknown"
        if C_ChatInfo and C_ChatInfo.AreOutgoingAddonChatMessagesRestricted then
            local ok, value = pcall(C_ChatInfo.AreOutgoingAddonChatMessagesRestricted)
            if ok then restricted = tostring(value) end
        end
        UtilMod.Print("Outgoing addon messaging restriction flag (diagnostic only): " .. restricted)
        UtilMod.Print("Transport diagnostics: " .. TransportMod.DebugText())
        DiagnosticsMod.ReportInbound()
        -- MUB-1: the secret not-found counters belong here too, not only in
        -- the network self-test report, so /muber debug shows them on its own.
        DiagnosticsMod.ReportSecretLines()
    else
        Commands.Help()
    end
end

SLASH_MUBER1 = "/muber"
SLASH_MUBER2 = "/mu"
SlashCmdList.MUBER = function(input)
    local ok, err = pcall(HandleSlashCommand, input)
    if not ok then UtilMod.Print("Command failed: " .. tostring(err)) end
end
