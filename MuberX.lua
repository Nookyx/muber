-- Addon lifecycle and event wiring. All event handlers are protected at the boundary.
local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

local frame = CreateFrame("Frame")
for _, event in ipairs({
    "ADDON_LOADED", "PLAYER_LOGIN", "PLAYER_ENTERING_WORLD", "CHAT_MSG_ADDON",
    "CHAT_MSG_SYSTEM", "CHANNEL_UI_UPDATE",
    "CHAT_MSG_CHANNEL_NOTICE", "CHAT_MSG_CHANNEL_NOTICE_USER", "ZONE_CHANGED_NEW_AREA",
    "SPELLS_CHANGED", "GROUP_ROSTER_UPDATE", "PLAYER_MONEY", "PLAYER_REGEN_ENABLED",
    "BAG_UPDATE",
}) do
    frame:RegisterEvent(event)
end

local tickersStarted = false
local bootstrapLoaded = false

local function StartMaintenance()
    if tickersStarted or not C_Timer or type(C_Timer.NewTicker) ~= "function" then return end
    tickersStarted = true
    local ok, err = pcall(C_Timer.NewTicker, 5, function()
        local ran, failure = pcall(function()
            if not MuberXDB or not NS.State or not NS.State.initialized then return end
            -- Local bookkeeping first, so unanswered requests age out
            -- even while the instance pause mutes network traffic.
            NS.Services.ExpireStaleRequests()
            -- Self-heal the instance pause every tick. The zone
            -- events cover entries and exits; the tick covers teleports and
            -- any missed event.
            NS.Mesh.Channel.EvaluateInstancePause()
            if NS.Transport.instancePaused then
                -- Paused inside an instance: local bookkeeping only, no
                -- network traffic of any kind.
                NS.Services.PruneListings()
                return
            end
            -- Idempotent: retries only if the ADDON_LOADED install failed or
            -- the filter API was not available yet on this client build.
            NS.Mesh.Channel.InstallFilters()
            -- the maintenance ticker is an automatic join attempt;
            -- the settings switch gates it like the login refresh does.
            NS.Mesh.Channel.CheckChannel(NS.Mesh.Channel.AutoJoinEnabled())
            NS.Mesh.Discovery.Maintain()
            NS.Mesh.Beacons.Tick()
            NS.Mesh.Presence.Tick()
            NS.Services.PruneListings()
        end)
        if not ran then NS.Util.Print("Network maintenance failed: " .. tostring(failure)) end
    end)
    if not ok then NS.Util.Print("Could not start network maintenance: " .. tostring(err)) end
end

local function RefreshAfterLogin()
    -- Re-evaluate the pause here too, because this runs on login
    -- (possibly inside an instance) and on every world entry.
    NS.Mesh.Channel.EvaluateInstancePause()
    NS.Services.InitializeLearnedPortals()
    NS.Services.EvaluateRuneGuard()
    NS.Services.WatchMoneyReset()
    NS.Transport.RegisterPrefix()
    if NS.Transport.instancePaused then
        -- Inside a dungeon, raid or battleground: keep the local
        -- initialization, skip every network step.
        if NS.UI then NS.UI:Refresh() end
        return
    end
    -- the login refresh is the automatic join the settings switch
    -- gates; an explicit Connect (Channel.Reconnect) is never gated.
    NS.Mesh.Channel.CheckChannel(NS.Mesh.Channel.AutoJoinEnabled())
    NS.Mesh.Discovery.RemoveSelfEntries()
    NS.Mesh.Discovery.WhisperRound("full", false)
    if NS.UI then NS.UI:Refresh() end
end

local function HandleEvent(event, ...)
    if event == "ADDON_LOADED" then
        local loadedAddon = ...
        if loadedAddon ~= ADDON_NAME then return end
        NS.Database.Initialize()
        NS.Transport.RegisterPrefix()
        NS.Services.InitializeLearnedPortals()
        NS.Mesh.Channel.InstallFilters()
        NS.Util.Print("Loaded v" .. NS.Version .. ". Type /muberx to open the window.")
        if not NS.Util.IsMage() then
            NS.Util.Print("This character is not a Mage. You can find portal drivers, but cannot advertise services.")
        end
        NS.Util.Print("MuberX joins MuberXMesh and announces network presence; the Settings tab controls auto-join, the request sound and the minimap button. Portal advertising is separate and requires learned Portal spells.")

    elseif event == "PLAYER_LOGIN" then
        StartMaintenance()
        if not bootstrapLoaded then
            bootstrapLoaded = true
            NS.Mesh.Bootstrap.Initialize()
        end
        RefreshAfterLogin()
        -- the settings switch decides whether the login creates
        -- the minimap button at all (UpdateVisibility handles both).
        if NS.MinimapButton then NS.MinimapButton:UpdateVisibility() end
        NS.Util.After(8, function() NS.Mesh.Discovery.WhisperRound("full", false) end, "initial discovery round")
        -- Baseline the group roster now, then run the version scan
        -- (prune + re-warn + broadcast) a few seconds after login.
        NS.Mesh.VersionCheck.OnPlayerLogin()
        NS.Util.After(NS.Constants.Network.VersionLoginDelay, NS.Mesh.VersionCheck.OnLogin, "version login scan")

    elseif event == "PLAYER_ENTERING_WORLD" then
        NS.Util.After(2, RefreshAfterLogin, "world-entry refresh")

    elseif event == "CHAT_MSG_ADDON" then
        NS.Mesh.Inbox.OnAddonMessage(...)

    elseif event == "CHAT_MSG_SYSTEM" then
        local message = ...
        NS.Mesh.NotFound.OnSystemMessage(message)
        if NS.Services and type(NS.Services.OnSystemMessage) == "function" then
            NS.Services.OnSystemMessage(message)
        end

    elseif event == "CHANNEL_UI_UPDATE" or event == "CHAT_MSG_CHANNEL_NOTICE" or
        event == "CHAT_MSG_CHANNEL_NOTICE_USER" then
        NS.Mesh.Channel.OnChannelEvent()
        if NS.UI then NS.UI:RequestRefresh() end

    elseif event == "ZONE_CHANGED_NEW_AREA" then
        -- Re-evaluate the pause before the channel event, so the
        -- gated re-join check sees the fresh flag.
        NS.Mesh.Channel.EvaluateInstancePause()
        NS.Mesh.Channel.OnChannelEvent()
        if NS.UI then NS.UI:RequestRefresh() end

    elseif event == "SPELLS_CHANGED" then
        NS.Services.InitializeLearnedPortals()
        if MuberXDB.online then NS.Services.BroadcastListing(true) end
        if NS.UI then NS.UI:RequestRefresh() end

    elseif event == "GROUP_ROSTER_UPDATE" then
        -- A growing group may hold outdated players; re-announce.
        NS.Mesh.VersionCheck.OnRosterUpdate()

    elseif event == "PLAYER_MONEY" then
        -- No documented payload; the handler reads GetMoney() and
        -- diffs against the cached previous value.
        NS.Services.OnPlayerMoney()

    elseif event == "PLAYER_REGEN_ENABLED" then
        NS.Util.FlushAfterCombat()

    elseif event == "BAG_UPDATE" then
        -- The rune guard re-evaluates against the live bag count;
        -- the refresh also repaints the header count. The handler
        -- mutates no frames itself: RequestRefresh defers in combat.
        NS.Services.EvaluateRuneGuard()
        if NS.UI then NS.UI:RequestRefresh() end
    end
end

frame:SetScript("OnEvent", function(_, event, ...)
    local ok, err = pcall(HandleEvent, event, ...)
    if not ok then NS.Util.Print("Event " .. tostring(event) .. " failed: " .. tostring(err)) end
end)
