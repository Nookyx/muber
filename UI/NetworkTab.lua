-- Network tab: the MuberNet status lines, the connect/leave toggle, the
-- network self-test and the help footer. Split out of UI/MainFrame.lua so
-- each tab owns its build and refresh in one file; the methods live on the
-- UI table (NS.UI) so the Refresh dispatch and the tests see them like
-- every other tab's methods.

local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

NS.Module("UI.NetworkTab", { "Core.Constants", "Core.Net.Transport", "Core.Net.Presence", "Core.Net.Discovery", "Core.Net.Diagnostics", "UI.Widgets", "UI.MainFrame" }, { "Core.Commands" })
local ConstantsMod = NS.Mod("Core.Constants")
local TransportMod = NS.Mod("Core.Net.Transport")
local PresenceMod = NS.Mod("Core.Net.Presence")
local DiscoveryMod = NS.Mod("Core.Net.Discovery")
local DiagnosticsMod = NS.Mod("Core.Net.Diagnostics")
local WidgetsMod = NS.Mod("UI.Widgets")
local UI = NS.UI
local CreateLabel = WidgetsMod.CreateLabel
local CreateButton = WidgetsMod.CreateButton
local SetControlTooltip = WidgetsMod.SetControlTooltip

-- Status line and footer width: the content width minus the 12px side
-- margins, the same rule as the Find list. Kept local like the other tab
-- geometry.
local NETWORK_WIDTH = 1228

-- Built once from UI:Show() through the addTab closure, which registers
-- the tab and returns its content frame.
function UI:BuildNetworkTab(addTab)
    local tabIcons = ConstantsMod.TabIcons
    -- The taller window lets the status lines breathe (24px pitch) and
    -- pushes the buttons and footer paragraph down with them.
    local network = addTab("network", "Network", tabIcons.Network)
    self.networkLines = {}
    for index = 1, 3 do
        self.networkLines[index] = CreateLabel(network, "", 12, -12 - (index - 1) * 24, NETWORK_WIDTH, "GameFontHighlightSmall")
    end
    -- The network toggle is the primary control on this tab, so
    -- it sits first; Network Test and Help follow. The label and tooltip
    -- flip with the channel state in RefreshNetwork().
    self.networkButton = CreateButton(network, "Leave MuberNet", 12, -92, 150, 26, function()
        if TransportMod.OnNetwork() then
            NS.Mod("Core.Commands").Disconnect()
        else
            NS.Mod("Core.Commands").Connect()
        end
    end, "Leave MuberNet: stop all Muber traffic and stop offering portals. Rejoin with this button; offering restarts only from My Portals.")
    CreateButton(network, "Network Test", 170, -92, 110, 26, function() DiagnosticsMod.Run() end,
        "Run the local network self-test.")
    -- MUB-54: the Help button's default tooltip ("Click to Help.") said
    -- nothing about what the help looks like; name the payload instead.
    self.networkHelpButton = CreateButton(network, "Help", 288, -92, 80, 26, function() NS.Mod("Core.Commands").Help() end,
        "Show the slash-command help in chat: window, connect, pricing, scan, peers and status commands.")

    -- The old footer paragraph, moved here as wrapped grey help text.
    -- It explains the network concepts once, on the tab about them.
    -- MUB-54 moved the "Portal casting, grouping, and payment remain
    -- manual." sentence to the bottom of the Find tab, where a rider reads
    -- it right after the request flow.
    local footer = CreateLabel(network,
        "Muber network presence is separate from portal advertising: you can connect and help peer discovery without knowing any Portal spells. A Network Test checks local protocol handling and outgoing API acceptance; a second Muber client is required to confirm remote delivery.",
        12, -140, NETWORK_WIDTH, "GameFontDisableSmall")
    footer:SetWordWrap(true)
    self.networkFooter = footer
end

function UI:RefreshNetwork()
    self.networkLines[1]:SetText(PresenceMod.StatusText())
    self.networkLines[2]:SetText(TransportMod.StatusText())
    self.networkLines[3]:SetText(DiscoveryMod.StatusText())
    -- The toggle mirrors the channel state. The tooltip explains the
    -- action and why network presence and portal offering are separate
    -- controls (short and precise).
    if TransportMod.OnNetwork() then
        self.networkButton:SetText("Leave MuberNet")
        SetControlTooltip(self.networkButton,
            "Leave MuberNet: stop all Muber traffic and stop offering portals. Rejoin with this button; offering restarts only from My Portals.")
    else
        self.networkButton:SetText("Rejoin MuberNet")
        SetControlTooltip(self.networkButton,
            "Rejoin MuberNet: resume presence and discovery traffic. Offering stays off until you restart it on My Portals.")
    end
end
