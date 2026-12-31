-- Slash command entry points.
local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

local Commands = NS.Module("Core.Commands", { "Core.Util", "Services.PortalServices", "Core.Mesh.Diagnostics", "Core.Mesh.Discovery", "Core.Mesh.Transport", "Core.Mesh.Presence", "UI.MainFrame", "UI.MinimapButton" })
NS.Commands = Commands
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local ServicesMod = NS.Mod("Services.PortalServices")
local DiagnosticsMod = NS.Mod("Core.Mesh.Diagnostics")
local DiscoveryMod = NS.Mod("Core.Mesh.Discovery")
local TransportMod = NS.Mod("Core.Mesh.Transport")
local PresenceMod = NS.Mod("Core.Mesh.Presence")
local ChannelMod = NS.Mod("Core.Mesh.Channel")
local UIMod = NS.Mod("UI.MainFrame")
local MinimapMod = NS.Mod("UI.MinimapButton")

local function ResolvePortal(value)
    if not value then return nil end
    return ConstantsMod.PortalByName[string.lower(value)]
end

function Commands.Help()
    UtilMod.Print("/muberx - open the MuberX window")
    UtilMod.Print("MuberX automatically joins MuberXMesh and announces client presence; portal advertising is separate and requires learned Portal spells.")
    UtilMod.Print("/muberx on | off - connect and offer portals, or stop offering (network stays connected)")
    UtilMod.Print("/muberx disconnect - leave the MuberX network (/muberx on or /muberx connect rejoins)")
    UtilMod.Print("/muberx test - run a single-client network self-test")
    UtilMod.Print("/muberx scan - ask other MuberX players to refresh their portal listings")
    UtilMod.Print("/muberx status - show network status")
    UtilMod.Print("/muberx peers - show verified contacts, direct clients, drivers and unverified suggestions by source")
    UtilMod.Print("/muberx price <gold> | price <destination> <gold>")
    UtilMod.Print("/muberx free | paid | dest <destination>")
    UtilMod.Print("/muberx accept <number> | decline <number>")
    UtilMod.Print("/muberx minimap reset - restore the default minimap button position (the button is draggable)")
    UtilMod.Print("Destinations: Stormwind, Ironforge, Darnassus, Orgrimmar, Undercity, Thunder Bluff")
end

-- Single rejoin path shared by the /muberx connect command and the
-- Network tab toggle button. Reconnect also clears an explicit disconnect
-- so presence can announce again.
function Commands.Connect()
    ChannelMod.Reconnect()
    NS.Mod("Core.Mesh.Presence").SetEnabled(true)
    UtilMod.Print("MuberX network presence enabled.")
    if UIMod then UIMod:Refresh() end
end

-- Single leave path shared by /muberx disconnect and the Network tab
-- toggle button. Services.Disconnect broadcasts offline, stops offering,
-- disables presence and leaves MuberXMesh.
function Commands.Disconnect()
    ServicesMod.Disconnect()
end

-- Single debug-report path shared by /muberx debug and the Settings
-- Diagnostics Debug button.
function Commands.Debug()
    ChannelMod.RefreshChannel()
    -- First line: bug reports are useless without knowing which build
    -- and wire layout the player is running.
    UtilMod.Print("MuberX version: " .. tostring(ConstantsMod.Version)
        .. " (protocol " .. tostring(ConstantsMod.ProtocolVersion) .. ")")
    UtilMod.Print("Realm identity: " .. tostring(UtilMod.RealmName() or "hidden by client")
        .. "; region: " .. tostring(UtilMod.RegionName() or "unknown")
        .. "; faction: " .. tostring(UtilMod.Faction()))
    UtilMod.Print("Automatic discovery: " .. DiscoveryMod.StatusText())
    UtilMod.Print("Presence: " .. PresenceMod.StatusText())
    -- Channel, channel ID, restriction flag and the rest live in
    -- Transport.DebugText alone; the old standalone lines duplicated it.
    UtilMod.Print("Transport diagnostics: " .. TransportMod.DebugText())
    UtilMod.Print("Valid incoming MuberX packets this session: " .. tostring(NS.State.validAddonMessages or 0))
    DiagnosticsMod.ReportInbound()
    DiagnosticsMod.ReportInvites()
    DiagnosticsMod.ReportRequestLists()
    -- The secret not-found counters belong here too, not only in
    -- the network self-test report, so /muberx debug shows them on its own.
    DiagnosticsMod.ReportSecretLines()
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
        -- Reconnect clears an explicit disconnect; otherwise this is
        -- the same as the old CheckChannel(true) retry.
        ChannelMod.Reconnect()
        UtilMod.Print("MuberX is checking its automatic MuberXMesh connection.")
    elseif command == "on" then
        ServicesMod.SetOnline(true)
    elseif command == "off" then
        ServicesMod.SetOnline(false)
    elseif command == "scan" then
        ServicesMod.ScanForDrivers()
    elseif command == "seed" or command == "community" then
        UtilMod.Print("Manual seeds and WoW Communities are no longer required. MuberX discovers peers automatically through MuberXMesh and verified whispers.")
    elseif command == "peers" or command == "peer" then
        DiagnosticsMod.ReportPeers()
    elseif command == "status" then
        UtilMod.Print("Portal service: " .. (MuberXDB.online and "OFFERING" or "NOT OFFERING") .. "; enabled portals: " .. #ServicesMod.EnabledPortals())
        UtilMod.Print("Network: " .. TransportMod.StatusText():gsub("|c%x%x%x%x%x%x%x%x", ""):gsub("|r", ""))
        UtilMod.Print("Automatic discovery: " .. DiscoveryMod.StatusText())
        UtilMod.Print("Valid incoming MuberX packets this session: " .. tostring(NS.State.validAddonMessages or 0))
    elseif command == "free" then
        ServicesMod.SetFree(true)
    elseif command == "paid" then
        ServicesMod.SetFree(false)
    elseif command == "price" then
        local destination, amount = rest:match("^(.-)%s+(%d*%.?%d+)$")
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
                UtilMod.Print("Usage: /muberx price <gold> OR /muberx price <destination> <gold>")
            end
        end
    elseif command == "dest" or command == "destination" then
        local portal = ResolvePortal(rest)
        if not portal then
            UtilMod.Print("Unknown destination. Use /muberx help to see the list.")
        elseif portal.faction ~= UtilMod.Faction() then
            UtilMod.Print("That portal is not available to your faction.")
        else
            ServicesMod.SetDestination(portal.code, not MuberXDB.destinations[portal.code])
        end
    elseif command == "accept" or command == "decline" then
        local index = tonumber(rest)
        if not index or index < 1 then
            UtilMod.Print("Usage: /muberx accept <number> OR /muberx decline <number>")
        else
            ServicesMod.ReplyToRequest(math.floor(index), command == "accept")
        end
    elseif command == "minimap" then
        if rest == "reset" then
            MinimapMod:ResetPosition()
            UtilMod.Print("Minimap button position reset.")
        else
            UtilMod.Print("Usage: /muberx minimap reset - restore the default minimap button position, or drag the button to move it.")
        end
    elseif command == "debug" then
        Commands.Debug()
    else
        Commands.Help()
    end
end

SLASH_MUBERX1 = "/muberx"
SLASH_MUBERX2 = "/mx"
SlashCmdList.MUBERX = function(input)
    local ok, err = pcall(HandleSlashCommand, input)
    if not ok then UtilMod.Print("Command failed: " .. tostring(err)) end
end
