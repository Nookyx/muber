-- Booking flow for PortalServices: incoming and outgoing requests,
-- replies, the payment watch, reviews, and the courtesy chat touches
-- around a booking. PortalServices re-exports these entry points so
-- existing callers keep using NS.Services.
local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

local Bookings = NS.Module("Services.Bookings", { "Core.Constants", "Core.Util", "Core.Mesh.Transport", "Services.PortalServices", "Services.Sounds" }, { "UI.MainFrame" })
NS.Bookings = Bookings
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local TransportMod = NS.Mod("Core.Mesh.Transport")
local PortalServicesMod = NS.Mod("Services.PortalServices")
local SoundsMod = NS.Mod("Services.Sounds")


-- All addon protocol traffic uses the shared throttled addon-message outbox;
-- MuberX never carries protocol data in a normal chat line or a text-encoded
-- booking. The only plain-chat sends are the courtesy whispers.
local function SendBookingReply(target, fields, onDone)
    return TransportMod.SendWhisper(target, fields, "booking:" .. UtilMod.NameKey(target) .. ":" .. fields[1], onDone)
end

-- The plain-chat sends MuberX makes are the courtesy whispers
-- around a booking: the request and accept agreement notes, the
-- payment confirmation, decline and cancel whispers, and the
-- invite-failure whispers. The booking protocol itself stays on
-- the addon outbox. While chat messaging is locked a whisper is
-- skipped, not queued: the outbox defers and retries the booking
-- on its own, and a late plain chat would arrive out of order.
local function ChatWhisper(target, text)
    if type(target) ~= "string" or target == "" then return end
    if type(text) ~= "string" or text == "" then return end
    if UtilMod.ChatMessagingLocked() then return end
    if type(SendChatMessage) ~= "function" then return end
    pcall(SendChatMessage, text, "WHISPER", nil, target)
end

-- The total a request costs: the portal price plus the price of
-- each requested Muber Eats. The friendly whispers state this total,
-- so the rider hears one number that matches the request row. The
-- caller supplies the eats prices: the rider reads the listing's
-- advertised food/water, the driver reads its own EatsPrice.
local function RequestTotal(portalPrice, muberxXEats, foodPrice, waterPrice)
    local total = tonumber(portalPrice) or 0
    if muberxXEats then
        if muberxXEats:find("F", 1, true) then total = total + (tonumber(foodPrice) or 0) end
        if muberxXEats:find("W", 1, true) then total = total + (tonumber(waterPrice) or 0) end
    end
    return total
end

local function PortalName(portalCode)
    local portal = ConstantsMod.PortalByCode[portalCode]
    return portal and portal.name or portalCode
end

local function BookedEats(muberxXEats)
    local kinds = {}
    if type(muberxXEats) == "string" then
        if muberxXEats:find("F", 1, true) then kinds[#kinds + 1] = "food" end
        if muberxXEats:find("W", 1, true) then kinds[#kinds + 1] = "water" end
    end
    return kinds
end

-- The request and accept agreement notes. The free marker always
-- binds to the component that is free: a free portal with paid eats
-- says "free portal", never a free ride, and a mixed pair names the
-- paid eat first, then "and free" plus the other. The bare total is
-- the agreed total (portal plus booked eats) in every case.
local function AgreementNote(kind, portalName, portalPrice, muberxXEats, foodPrice, waterPrice)
    local gold = UtilMod.FormatGold(RequestTotal(portalPrice, muberxXEats, foodPrice, waterPrice)) .. "g"
    local portalFree = (tonumber(portalPrice) or 0) <= 0
    local kinds = BookedEats(muberxXEats)
    if #kinds == 0 then
        if kind == "request" then
            if portalFree then return "Hey, a free MuberX ride to " .. portalName .. ", please?" end
            return "Hey, a MuberX ride to " .. portalName .. ", please? " .. gold .. "."
        end
        if portalFree then
            return "Hey, your free MuberX ride to " .. portalName .. " is confirmed. Join my party, and I will get you there."
        end
        return "Hey, your MuberX ride to " .. portalName .. " is confirmed, " .. gold .. ". Join my party, and I will get you there."
    end
    local prices = { food = foodPrice, water = waterPrice }
    local freeCount, paidKind, freeKind = 0, nil, nil
    for _, eat in ipairs(kinds) do
        if UtilMod.MuberXEatsIsFree(prices[eat]) then
            freeCount = freeCount + 1
            freeKind = eat
        else
            paidKind = eat
        end
    end
    local phrase = kinds[1]
    if #kinds > 1 then phrase = kinds[1] .. " and " .. kinds[2] end
    if freeCount == #kinds then
        if kind == "request" then
            if portalFree then return "Hey, a MuberX ride to " .. portalName .. ", plus " .. phrase .. ". All free, thank you <3" end
            return "Hey, a MuberX ride to " .. portalName .. ", plus free " .. phrase .. ". " .. gold .. " for the portal."
        end
        if portalFree then
            return "Hey, your MuberX ride to " .. portalName .. " is confirmed, plus " .. phrase .. ", all free. Join my party, and I will get you there."
        end
        return "Hey, your MuberX ride to " .. portalName .. " is confirmed, plus free " .. phrase .. ", " .. gold .. ". Join my party, and I will get you there."
    end
    if freeCount == 0 then
        if kind == "request" then
            if portalFree then
                return "Hey, a MuberX ride to " .. portalName .. ", free portal, plus " .. phrase .. ", please? " .. gold .. "."
            end
            return "Hey, a MuberX ride to " .. portalName .. ", plus " .. phrase .. ", please? " .. gold .. "."
        end
        if portalFree then
            return "Hey, your MuberX ride to " .. portalName .. " is confirmed, free portal, plus " .. phrase .. ", " .. gold .. ". Join my party, and I will get you there."
        end
        return "Hey, your MuberX ride to " .. portalName .. " is confirmed, plus " .. phrase .. ", " .. gold .. ". Join my party, and I will get you there."
    end
    if kind == "request" then
        if portalFree then
            return "Hey, a MuberX ride to " .. portalName .. ", free portal, plus " .. paidKind .. ", and free " .. freeKind .. ". " .. gold .. "."
        end
        return "Hey, a MuberX ride to " .. portalName .. ", plus " .. paidKind .. ", and free " .. freeKind .. ". " .. gold .. "."
    end
    if portalFree then
        return "Hey, your MuberX ride to " .. portalName .. " is confirmed, free portal, plus " .. paidKind .. ", and free " .. freeKind .. ", " .. gold .. ". Join my party, and I will get you there."
    end
    return "Hey, your MuberX ride to " .. portalName .. " is confirmed, plus " .. paidKind .. ", and free " .. freeKind .. ", " .. gold .. ". Join my party, and I will get you there."
end

local function DeclineWhisperText(code, portalName)
    if code == "Busy" then return "Sorry, I'm busy right now, so " .. portalName .. " isn't possible." end
    if code == "Wrong zone" then return "Sorry, wrong zone for " .. portalName .. " right now." end
    if code == "No runes" then return "Sorry, out of Runes of Portals right now." end
    if code == "Changed mind" then return "Sorry, I changed my mind on " .. portalName .. "." end
    return "Sorry, I can't take that one right now."
end

local function RiderCancelText(portalName)
    return "Sorry, I need to cancel my " .. portalName .. " request."
end

local function DriverCancelText(portalName)
    return "Sorry, I need to cancel the " .. portalName .. " portal. Apologies, and thanks for understanding."
end

-- The auto-invite on accept. C_PartyInfo.InviteUnit is the published
-- entry point; the legacy global is the fallback where the namespace is
-- missing. Wrapped in pcall (the client refuses invites in some contexts)
-- and the accept whisper never depends on its outcome. Invites are
-- protected actions: during combat lockdown the invite defers to
-- PLAYER_REGEN_ENABLED through the after-combat queue instead of firing
-- and raising ADDON_ACTION_BLOCKED; pcall does not prevent that.
-- The checked attempt pre-filters the two cases the client can answer
-- locally: a rider already in the group (the whole roster, up to the
-- 40-member raid cap) needs no invite, and a full party must not be
-- called at all. Everything else goes through InviteUnit and reports
-- "sent" or "failed". The invite API returns no failure signal on this
-- client (a missing rider is only reported by a system line), so a
-- "sent" attempt is unverified until OnSystemMessage correlates a
-- "Cannot find player" line with it. A rider in combat is not a
-- failure: the invite popup has no combat gate, so they can accept
-- or decline like anyone else.
local function InvitePlayerDirect(name)
    local api = C_PartyInfo and type(C_PartyInfo.InviteUnit) == "function" and C_PartyInfo.InviteUnit or nil
    if not api and type(InviteUnit) == "function" then api = InviteUnit end
    if not api or type(name) ~= "string" or name == "" then return "failed" end
    local ok, result = pcall(api, name)
    return ok and result ~= false and "sent" or "failed"
end

-- Sent invites awaiting a failure-line verdict, keyed by rider key.
-- Cleared on correlation or expiry; a secret system line cannot be
-- read and leaves the attempt unverified, by design.
local pendingInviteChecks = {}

local function PruneInviteChecks(now)
    for key, check in pairs(pendingInviteChecks) do
        if now - (check.at or 0) > ConstantsMod.Network.InviteFailureWindow then
            pendingInviteChecks[key] = nil
        end
    end
end

local function RegisterInviteCheck(request, accepted)
    local key = request and UtilMod.NameKey(request.rider)
    if not key then return end
    local now = UtilMod.Now()
    PruneInviteChecks(now)
    pendingInviteChecks[key] = { request = request, accepted = accepted, at = now }
end

-- Both wordings the client uses for a missing invite target; field
-- data showed one accept emitting the first and a manual re-invite
-- emitting both, so either marks the attempt.
local function InviteFailureName(message)
    local rest = message:match("^Cannot find player%s+(.+)$")
        or message:match("^No player named%s+['\"‘’“”]?(.-)['\"‘’“”]?%s+is currently playing%.?$")
    if not rest then return nil end
    rest = rest:gsub("^['\"‘’“”]+", ""):gsub("['\"‘’“”%.]+$", "")
    if rest == "" then return nil end
    return rest
end

-- Whether a recent invite attempt (verdict still open or just
-- resolved) explains a not-found line for this name. NotFound uses
-- it so invite failures do not count as broken probe correlation.
function Bookings.HasPendingInviteCheck(name)
    if type(name) ~= "string" or name == "" then return false end
    local key = UtilMod.NameKey(name)
    if not key then return false end
    PruneInviteChecks(UtilMod.Now())
    return pendingInviteChecks[key] ~= nil
end

-- Whether the named rider is already a group member. The roster is
-- scanned by token (partyN for a party, raidN for a raid) up to the
-- 40-member raid cap; a missing or failing API reads as "not grouped"
-- and falls through to InviteUnit, matching the guarded-API rule.
local function IsRiderInGroup(name)
    if type(name) ~= "string" or name == "" or type(UnitName) ~= "function" then return false end
    local targetKey = UtilMod.NameKey(name)
    if not targetKey then return false end
    local prefix = "party"
    if type(IsInRaid) == "function" then
        local ok, inRaid = pcall(IsInRaid)
        if ok and inRaid then prefix = "raid" end
    end
    for index = 1, 40 do
        -- UnitName returns (firstname, surname) as two values on this
        -- client; joining them rebuilds the full display name the
        -- roster entry was recorded under.
        local results = { pcall(UnitName, prefix .. index) }
        if results[1] then
            local parts = {}
            for partIndex = 2, #results do
                if type(results[partIndex]) == "string" then parts[#parts + 1] = results[partIndex] end
            end
            if UtilMod.NameKey(table.concat(parts, " ")) == targetKey then return true end
        end
    end
    return false
end

-- Whether the party is full. C_PartyInfo.IsPartyFull is the published
-- answer; the fallback counts members against the 5-player party cap
-- (a raid's 40 cap is the IsInRaid guard). Unknown reads as not full.
local function PartyIsFull()
    local api = C_PartyInfo and type(C_PartyInfo.IsPartyFull) == "function" and C_PartyInfo.IsPartyFull or nil
    if api then
        local ok, full = pcall(api)
        if ok then return full == true end
    end
    if type(GetNumGroupMembers) ~= "function" then return false end
    local ok, count = pcall(GetNumGroupMembers)
    if not ok or type(count) ~= "number" or count < 5 then return false end
    if type(IsInRaid) == "function" then
        local okRaid, inRaid = pcall(IsInRaid)
        if okRaid and inRaid then return false end
    end
    return true
end

-- One checked invite attempt, out of combat only. Returns "sent",
-- "already", "full" or "failed".
local function TryInvite(name)
    if IsRiderInGroup(name) then return "already" end
    if PartyIsFull() then return "full" end
    return InvitePlayerDirect(name)
end

-- Invite with the combat deferral. Returns "deferred" when queued for
-- PLAYER_REGEN_ENABLED, otherwise the attempt outcome. onDone fires
-- exactly once with the final outcome, immediately or on flush.
local function InvitePlayer(name, onDone)
    if not UtilMod.CanMutateUI() then
        if type(name) == "string" and name ~= "" then
            UtilMod.AfterCombat("invite:" .. (UtilMod.NameKey(name) or name), function()
                if type(onDone) == "function" then onDone(TryInvite(name)) end
            end)
            return "deferred"
        end
        if type(onDone) == "function" then onDone("failed") end
        return "failed"
    end
    local outcome = TryInvite(name)
    if type(onDone) == "function" then onDone(outcome) end
    return outcome
end

-- The chat line for a manual (non-accept) invite outcome, shared by
-- the re-invite on an Accepted row and the context-menu Invite.
local function PrintInviteOutcome(name, outcome)
    if outcome == "sent" then
        UtilMod.Print("Invite sent to " .. UtilMod.ShortName(name) .. ".")
    elseif outcome == "already" then
        UtilMod.Print(UtilMod.ShortName(name) .. " is already in your group.")
    elseif outcome == "full" then
        UtilMod.Print("Your party is full, so " .. UtilMod.ShortName(name) .. " could not be invited.")
    else
        UtilMod.Print("The invite to " .. UtilMod.ShortName(name) .. " could not be sent.")
    end
end

-- Invite a named character by display name, for the context-menu
-- Invite entry. The name must be in First Last form: a whisper
-- address, a concatenated key, or a hyphenated form is refused, so a
-- wrong name never reaches the invite API. The attempt goes through
-- the same checked, combat-deferred path as the auto-invite, but
-- carries no request record: no inviteState, no failure check, and no
-- whisper to the target. Returns false for a malformed name.
function Bookings.InviteName(name)
    local display = UtilMod.CleanPlayerName(name)
    if not display then return false end
    InvitePlayer(display, function(finalOutcome)
        PrintInviteOutcome(display, finalOutcome)
    end)
    return true
end

-- The invite outcome on a request: "sent" and "already" clear the
-- state (a sent invite is unverified until a failure line lands),
-- "full" and "failed" mark it so the Accepted row shows the Invite
-- button, and the driver hears the real reason. A rider whisper goes
-- out only for full and failed, once per attempt, through
-- ChatWhisper's lockdown gate.
local function HandleInviteOutcome(request, outcome, accepted)
    local rider = request and request.rider
    if type(rider) ~= "string" or rider == "" then return end
    if outcome == "sent" or outcome == "already" then
        request.inviteState = nil
    else
        request.inviteState = "failed"
    end
    if outcome == "full" or outcome == "failed" then
        if type(NS.State) ~= "table" then NS.State = {} end
        NS.State.inviteFailures = (tonumber(NS.State.inviteFailures) or 0) + 1
        NS.State.lastInviteFailure = outcome
    end
    if outcome == "sent" then RegisterInviteCheck(request, accepted) end
    if accepted then
        if outcome == "sent" then
            UtilMod.Print("Accepted " .. UtilMod.ShortName(rider) .. " and sent them an invite; casting remains manual.")
        elseif outcome == "already" then
            UtilMod.Print("Accepted " .. UtilMod.ShortName(rider) .. "; they are already in your group. Casting remains manual.")
        elseif outcome == "full" then
            UtilMod.Print("Accepted " .. UtilMod.ShortName(rider) .. " but your party is full, so the invite could not be sent; invite them manually when a slot frees up.")
        else
            UtilMod.Print("Accepted " .. UtilMod.ShortName(rider) .. " but the invite could not be sent; invite them manually.")
        end
    else
        PrintInviteOutcome(rider, outcome)
    end
    if outcome == "full" then
        ChatWhisper(rider, "I accepted, but my party is full right now, so I cannot invite you yet. I will invite you again as soon as a slot frees up.")
    elseif outcome == "failed" then
        ChatWhisper(rider, "I accepted, but my invite did not go through. Please stay nearby; I will invite you again shortly.")
    end
end

-- A not-found system line is the only failure signal the invite
-- API gives on this client. Correlate it with a recently sent
-- invite to the same rider: mark the record failed, count it, tell
-- the driver, whisper the rider, and refresh so the Invite button
-- appears. Secret lines cannot be read and leave the attempt
-- unverified, by design.
function Bookings.OnSystemMessage(message)
    if type(message) ~= "string" then return end
    local name = InviteFailureName(message)
    if not name then return end
    local key = UtilMod.NameKey(name)
    if not key then return end
    local now = UtilMod.Now()
    PruneInviteChecks(now)
    local check = pendingInviteChecks[key]
    if not check or check.done or check.request.status ~= "Accepted" or check.request.inviteState == "failed" then return end
    -- Keep the entry until the window expires so a second wording of
    -- the same failure does not read as an unexplained not-found line.
    check.done = true
    local request = check.request
    request.inviteState = "failed"
    if type(NS.State) ~= "table" then NS.State = {} end
    NS.State.inviteFailures = (tonumber(NS.State.inviteFailures) or 0) + 1
    NS.State.lastInviteFailure = "failed"
    if check.accepted then
        UtilMod.Print("Accepted " .. UtilMod.ShortName(request.rider) .. " but the invite could not be sent; invite them manually.")
    else
        UtilMod.Print("The invite to " .. UtilMod.ShortName(request.rider) .. " could not be sent.")
    end
    ChatWhisper(request.rider, "I accepted, but my invite did not go through. Please stay nearby; I will invite you again shortly.")
    local ui = NS.Mod and NS.Mod("UI.MainFrame")
    if ui and type(ui.RequestRefresh) == "function" then ui:RequestRefresh() end
end

-- Manual re-invite for an Accepted ride: the same checked attempt as
-- the auto-invite, but explicit, so it ignores the autoInvite setting.
-- Returns false for a record that is not an Accepted incoming ride.
function Bookings.InviteRider(request)
    if type(request) ~= "table" or request.status ~= "Accepted" then return false end
    if type(request.rider) ~= "string" or request.rider == "" then return false end
    local outcome = InvitePlayer(request.rider, function(finalOutcome)
        HandleInviteOutcome(request, finalOutcome, false)
        NS.Mod("UI.MainFrame"):RequestRefresh()
    end)
    if outcome == "deferred" then request.inviteState = "deferred" end
    NS.Mod("UI.MainFrame"):RequestRefresh()
    return true
end

-- Cap notices fire once when a list approaches its limit and
-- re-arm when the count falls back below the threshold. They are
-- evaluated here, which runs only on insert, with per-side
-- latches in NS.State.
local INCOMING_WARN_AT = 90
local OUTGOING_WARN_AT = 45

local function PortalDisplayName(code)
    local portal = ConstantsMod.PortalByCode[code]
    return portal and portal.name or tostring(code or "")
end

local function EvictionCount(field)
    if type(NS.State) ~= "table" then return end
    if type(NS.State.trimEvictions) ~= "table" then
        NS.State.trimEvictions = { incomingTerminal = 0, incomingOpen = 0,
            outgoingDead = 0, outgoingRated = 0, outgoingUnrated = 0, outgoingLive = 0 }
    end
    NS.State.trimEvictions[field] = (tonumber(NS.State.trimEvictions[field]) or 0) + 1
end

-- Incoming is a work queue: live New and Accepted records, plus
-- unrated Completed rides still awaiting a rating, are exempt
-- from the history cap. Only terminal history counts toward
-- NS.RequestLimit, evicted oldest first and silently. The live
-- queue itself is bounded by NS.LiveIncomingLimit as a safety
-- valve, with a named notice for each evicted open record.
local function IsTerminalIncoming(request)
    if request.status == "Declined" or request.status == "Cancelled" or request.status == "Expired" then return true end
    return request.status == "Completed" and (request.reviewed or request.reviewSkipped)
end

local function IsOpenIncoming(request)
    if request.status == "New" or request.status == "Accepted" then return true end
    return request.status == "Completed" and not request.reviewed and not request.reviewSkipped
end

local function TrimIncoming()
    local function terminalCount()
        local count = 0
        for _, request in ipairs(MuberXDB.incoming) do
            if IsTerminalIncoming(request) then count = count + 1 end
        end
        return count
    end
    while terminalCount() > ConstantsMod.RequestLimit do
        for index = #MuberXDB.incoming, 1, -1 do
            if IsTerminalIncoming(MuberXDB.incoming[index]) then
                table.remove(MuberXDB.incoming, index)
                EvictionCount("incomingTerminal")
                break
            end
        end
    end
    local function openCount()
        local count = 0
        for _, request in ipairs(MuberXDB.incoming) do
            if IsOpenIncoming(request) then count = count + 1 end
        end
        return count
    end
    while openCount() > ConstantsMod.LiveIncomingLimit do
        for index = #MuberXDB.incoming, 1, -1 do
            if IsOpenIncoming(MuberXDB.incoming[index]) then
                local request = MuberXDB.incoming[index]
                table.remove(MuberXDB.incoming, index)
                EvictionCount("incomingOpen")
                local rider = UtilMod.ShortName(request.rider)
                local portal = PortalDisplayName(request.portalCode)
                if request.status == "New" then
                    UtilMod.Print("The oldest unanswered request, from " .. rider .. " to " .. portal ..
                        ", is no longer on your list. The list keeps the 100 most recent open requests, so ask " .. rider .. " to request again.")
                elseif request.status == "Accepted" then
                    UtilMod.Print("The oldest accepted ride, from " .. rider .. " to " .. portal ..
                        ", is no longer on your list. The list keeps the 100 most recent open requests, so you cannot cast the portal for it from MuberX.")
                else
                    UtilMod.Print("The oldest finished ride, from " .. rider .. " to " .. portal ..
                        ", is no longer on your list. The list keeps the 100 most recent open requests; this ride will stay unrated.")
                end
                break
            end
        end
    end
end

-- Outgoing is history, capped at NS.RequestLimit on insert, but
-- evicted by class, oldest within a class first: dead records,
-- then rated or skipped Completed rides, then unrated Completed
-- rides, then live statuses last. Evicting an unrated Completed
-- ride or a live record prints a named notice; dead and rated
-- evictions are silent.
local function OutgoingEvictionClass(request)
    if request.status == "Declined" or request.status == "Cancelled" or request.status == "Expired" then
        return 1, "outgoingDead"
    end
    if request.status == "Completed" then
        if request.reviewed or request.reviewSkipped then return 2, "outgoingRated" end
        return 3, "outgoingUnrated"
    end
    return 4, "outgoingLive"
end

local function TrimOutgoing()
    while #MuberXDB.outgoing > ConstantsMod.RequestLimit do
        local evicted
        for class = 1, 4 do
            for index = #MuberXDB.outgoing, 1, -1 do
                local recordClass, field = OutgoingEvictionClass(MuberXDB.outgoing[index])
                if recordClass == class then
                    evicted = MuberXDB.outgoing[index]
                    table.remove(MuberXDB.outgoing, index)
                    EvictionCount(field)
                    break
                end
            end
            if evicted then break end
        end
        if not evicted then break end
        if OutgoingEvictionClass(evicted) == 3 or OutgoingEvictionClass(evicted) == 4 then
            local driver = UtilMod.ShortName(evicted.driver)
            local portal = PortalDisplayName(evicted.portalCode)
            if evicted.status == "Completed" then
                UtilMod.Print("The oldest finished ride, to " .. driver .. " for " .. portal ..
                    ", is no longer in your history. Your history keeps the latest 50 requests; this ride will stay unrated.")
            elseif evicted.status == "Accepted" then
                UtilMod.Print("The oldest accepted ride, to " .. driver .. " for " .. portal ..
                    ", is no longer in your history. Your history keeps the latest 50 requests; you can no longer rate this driver from MuberX.")
            else
                UtilMod.Print("The oldest open request, to " .. driver .. " for " .. portal ..
                    ", is no longer in your history. Your history keeps the latest 50 requests; the driver may still reply, but you will not see it here.")
            end
        end
    end
end

local function CheckCapNotices()
    if type(NS.State) ~= "table" then return end
    local incomingOpen, outgoingOpen = 0, 0
    for _, request in ipairs(MuberXDB.incoming) do
        if IsOpenIncoming(request) then incomingOpen = incomingOpen + 1 end
    end
    for _, request in ipairs(MuberXDB.outgoing) do
        if request.status == "Queued" or request.status == "Pending" or request.status == "Accepted" then
            outgoingOpen = outgoingOpen + 1
        end
    end
    if incomingOpen >= INCOMING_WARN_AT then
        if not NS.State.trimWarnIncoming then
            NS.State.trimWarnIncoming = true
            UtilMod.Print("Your list of open requests is nearly full: 90 of 100. The oldest open requests will be removed as new ones arrive.")
        end
    else
        NS.State.trimWarnIncoming = false
    end
    if outgoingOpen >= OUTGOING_WARN_AT then
        if not NS.State.trimWarnOutgoing then
            NS.State.trimWarnOutgoing = true
            UtilMod.Print("Your sent requests are piling up: 45 of 50 are still open. The oldest open requests will be removed as new ones arrive.")
        end
    else
        NS.State.trimWarnOutgoing = false
    end
end

local function TrimRequests()
    TrimIncoming()
    TrimOutgoing()
    CheckCapNotices()
end

local function FindIncoming(sender, portalCode)
    local senderKey = UtilMod.NameKey(sender)
    for _, request in ipairs(MuberXDB.incoming) do
        if UtilMod.NameKey(request.rider) == senderKey and
            request.portalCode == portalCode and request.status == "New" then return request end
    end
end

local function SendUnavailable(sender, portalCode, reason)
    TransportMod.SendWhisper(sender, { "N", ConstantsMod.ProtocolVersion, portalCode or "", reason or "Unavailable" },
        "booking-unavailable:" .. string.lower(sender))
end

-- Per-sender request throttle, mirroring the query quiet: one
-- request per sender per QueryQuiet window, so a spamming or
-- broken client cannot flood the driver's request pool. The
-- throttle drops silently (no decline whisper back, which
-- would amplify the flood).
local lastRequestAt = {}

local function HandleIncomingRequest(sender, fields, requestTransport)
    -- Field 4 is the listing's advertised price (the requester pays it).
    local portalCode, price = fields[3], UtilMod.ClampGold(fields[4], 0)
    local requesterFaction = fields[5]
    -- Field 6 carries the rider's Muber Eats request ("F", "W" or
    -- "FW"); anything else (absent, empty, malformed) means nothing requested,
    -- so a bad flag can never sink the request itself.
    local muberxXEats = fields[6]
    if muberxXEats ~= "F" and muberxXEats ~= "W" and muberxXEats ~= "FW" then muberxXEats = nil end
    -- Fields 7/8 quote the listing's advertised food/water prices at
    -- request time, so the pending row and the accept total use what
    -- the rider was quoted, not the driver's later eats prices. A
    -- malformed or absent field falls back per kind to the live price.
    local quotedEatsPrices
    if muberxXEats then
        local food, water = tonumber(fields[7]), tonumber(fields[8])
        if food or water then quotedEatsPrices = { food = food, water = water } end
    end
    -- Fields 9/10 carry the rider's own average and review count,
    -- parsed unconditionally (not gated on the eats flag above) but
    -- stored only when well-formed: a malformed rating must never
    -- sink the request, and a bad value must never print.
    local riderRating, riderRatingCount
    local ratingAverage, ratingCount = tonumber(fields[9]), tonumber(fields[10])
    if ratingAverage and ratingAverage > 0 and ratingAverage <= 5
        and ratingCount and ratingCount >= 1 and ratingCount == math.floor(ratingCount) then
        riderRating, riderRatingCount = fields[9], ratingCount
    end
    local portal = ConstantsMod.PortalByCode[portalCode]
    if requesterFaction ~= UtilMod.FactionCode() then
        SendUnavailable(sender, portalCode, "Different faction")
        return false
    end
    if not portal or portal.faction ~= UtilMod.Faction() then
        SendUnavailable(sender, portalCode, "Destination not available for your faction")
        return false
    end
    if not UtilMod.IsMage() or not MuberXDB.online then
        SendUnavailable(sender, portalCode, "Driver is offline")
        return false
    end
    -- A request arriving while the rune guard is paused at zero is
    -- held, not refused: the driver may restock at a vendor inside
    -- the grace window, and the accept path has no rune check. The
    -- stamp below bounds the hold; ExpireStaleRequests declines it
    -- if the driver is still paused when the window closes.
    if not MuberXDB.destinations[portalCode] or PortalServicesMod.IsPortalLearned(portal) == false then
        SendUnavailable(sender, portalCode, "Portal not listed")
        return false
    end
    -- The claimed price is informational; payment is handled manually
    -- in-game and must never be enforced by the addon.
    local senderKey = UtilMod.NameKey(sender)
    local now = UtilMod.Now()
    if senderKey then
        local window = lastRequestAt[senderKey]
        if not window or now - window.at >= ConstantsMod.Network.QueryQuiet then
            lastRequestAt[senderKey] = { at = now, count = 1 }
        elseif window.count >= 3 then
            return false
        else
            window.count = window.count + 1
        end
    end
    if FindIncoming(sender, portalCode) then return true end

    table.insert(MuberXDB.incoming, 1, {
        rider = sender, portalCode = portalCode, price = price, muberxXEats = muberxXEats,
        quotedEatsPrices = quotedEatsPrices, rating = riderRating, ratingCount = riderRatingCount,
        status = "New", transport = requestTransport or "ADDON", created = now,
        runeHoldUntil = PortalServicesMod.RunePaused() and (now + ConstantsMod.RuneHoldSeconds) or nil,
    })
    -- Count only requests that became incoming records: the gates,
    -- duplicate and rate-limit returns above excluded them, so the
    -- acceptance rate is over requests the driver could act on.
    -- No portal code: the per-city table is unchanged.
    PortalServicesMod.BumpStats("driver", "requestsReceived", nil)
    TrimRequests()
    UtilMod.Print("Portal request: " .. UtilMod.ShortName(sender) .. " → " .. portal.name .. " (pays " .. UtilMod.FormatGold(price) .. "g).")
    SoundsMod.PlayRequestSound()
    NS.Mod("UI.MainFrame"):RequestRefresh()
    return true
end

local function SamePlayer(a, b)
    local aKey, bKey = UtilMod.NameKey(a), UtilMod.NameKey(b)
    if aKey and bKey and aKey == bKey then return true end
    return UtilMod.NameKey(UtilMod.ShortName(a)) == UtilMod.NameKey(UtilMod.ShortName(b))
end

-- Decline reasons ride N field 4 as fixed codes, but the same packet
-- also carries the free-text reasons SendUnavailable sends. A known
-- code displays its mapped text, a known unavailable reason prints
-- verbatim, and anything else is a broken or forged decline.
local UNAVAILABLE_REASONS = {
    ["Different faction"] = true,
    ["Destination not available for your faction"] = true,
    ["Driver is offline"] = true,
    ["No Runes of Portals"] = true,
    ["Portal not listed"] = true,
}

local function DeclineCodeOrDefault(reasonCode)
    for _, reason in ipairs(ConstantsMod.DeclineReasons) do
        if reason.code == reasonCode then return reason.code end
    end
    return "Other"
end

local function IsDeclineCode(reason)
    for _, entry in ipairs(ConstantsMod.DeclineReasons) do
        if entry.code == reason then return true end
    end
    return false
end

local function DeclineDisplay(reason)
    for _, entry in ipairs(ConstantsMod.DeclineReasons) do
        if entry.code == reason then return entry.display end
    end
    return "Driver declined"
end

local function UpdateOutgoing(sender, status, portalCode, reason)
    for _, request in ipairs(MuberXDB.outgoing) do
        if SamePlayer(request.driver, sender) and request.portalCode == portalCode and
            (request.status == "Pending" or request.status == "Queued") then
            request.status, request.response, request.updated = status, reason, UtilMod.Now()
            -- The rider hears the answer: this branch only runs for a
            -- live record, so stale replies stay silent like the print.
            SoundsMod.PlayResponseSound(status)
            if status == "Accepted" then
                PortalServicesMod.BumpStats("rider", "accepted", request.portalCode)
                UtilMod.Print(UtilMod.ShortName(sender) .. " accepted. Join their party or invite them so they can open the portal.")
            elseif status == "Declined" then
                if IsDeclineCode(reason) then
                    UtilMod.Print(UtilMod.ShortName(sender) .. " declined that portal: " .. DeclineDisplay(reason) .. ".")
                elseif reason == "No Runes of Portals" then
                    UtilMod.Print(UtilMod.ShortName(sender) .. " is out of Runes of Portals and cannot provide that portal right now. " ..
                        "They may be back shortly; use Request again when their listing returns.")
                elseif UNAVAILABLE_REASONS[reason] then
                    UtilMod.Print(UtilMod.ShortName(sender) .. " cannot provide that portal: " .. tostring(reason) .. ".")
                else
                    UtilMod.Print(UtilMod.ShortName(sender) .. " declined that portal: Driver declined.")
                end
            end
            NS.Mod("UI.MainFrame"):RequestRefresh()
            return true
        end
    end
    return false -- Ignore stale or spoofed replies that do not match a live booking.
end

-- Payment watch. PLAYER_MONEY is a synchronous event with no
-- documented payload, so the handler reads GetMoney() through the secret-value
-- guard and diffs against the cached previous value. The cache is
-- runtime-only (NS.State.moneyWatch) and baselined at login.
local function ReadMoney()
    if type(GetMoney) ~= "function" then return nil end
    local ok, raw = pcall(GetMoney)
    if not ok then return nil end
    return UtilMod.Plain(raw)
end

-- The agreed total a payment is matched against: the frozen
-- acceptedTotal snapshot on an incoming record when the accept
-- captured one, otherwise the portal price plus the quoted eats
-- prices for the booked kinds. A kind with no quote contributes
-- zero, so a legacy record without a snapshot still matches on
-- what the rider was quoted.
local function AgreedTotal(request)
    if type(request.acceptedTotal) == "number" then return request.acceptedTotal end
    local total = tonumber(request.price) or 0
    local quoted = type(request.quotedEatsPrices) == "table" and request.quotedEatsPrices or nil
    if type(request.muberxXEats) == "string" then
        if request.muberxXEats:find("F", 1, true) then total = total + (tonumber(quoted and quoted.food) or 0) end
        if request.muberxXEats:find("W", 1, true) then total = total + (tonumber(quoted and quoted.water) or 0) end
    end
    return total
end

-- Pick the unpaid Accepted booking whose agreed total the delta
-- plausibly pays: within 50% to 150% of the total, preferring the
-- closest match. Any other delta (loot, vendors, mail, tips) is
-- ignored on purpose; PLAYER_MONEY fires on every money change, so
-- crediting the first booking whatever the delta was fabricated
-- payment confirmations.
local function BestPaymentMatch(requests, copper)
    local best, bestDistance
    for _, request in ipairs(requests) do
        local total = AgreedTotal(request)
        if request.status == "Accepted" and not request.paidAt and total > 0 then
            local ratio = copper / (total * 10000)
            if ratio >= 0.5 and ratio <= 1.5 then
                local distance = math.abs(ratio - 1)
                if not bestDistance or distance < bestDistance then
                    best, bestDistance = request, distance
                end
            end
        end
    end
    return best
end

-- Match received gold (copper) against a plausibly-paying accepted
-- booking, mark it, and whisper the rider a confirmation.
local function RecordPaymentReceived(copper)
    if type(MuberXDB) ~= "table" then return end
    local request = BestPaymentMatch(MuberXDB.incoming, copper)
    if not request then return end
    request.paidAt = UtilMod.Now()
    local gold = copper / 10000
    PortalServicesMod.BumpStats("driver", "gold", request.portalCode, gold)
    ChatWhisper(request.rider, "Hey, got your " .. UtilMod.FormatGold(gold) ..
        "g for " .. PortalName(request.portalCode) .. ". Thank you <3 Enjoy your MuberX ride and safe travels!")
end

-- Mark the rider's own spend against the most plausibly-paying
-- accepted booking they have not paid for yet. Bookkeeping only;
-- no wire traffic.
local function RecordPaymentSent(copper)
    if type(MuberXDB) ~= "table" then return end
    local request = BestPaymentMatch(MuberXDB.outgoing, copper)
    if not request then return end
    request.paidAt = UtilMod.Now()
    PortalServicesMod.BumpStats("rider", "gold", request.portalCode, copper / 10000)
end

-- Baseline the money cache once per session (login). Never diffs, so a
-- re-call cannot turn a login-time money change into a false confirmation.
function Bookings.WatchMoneyReset()
    if not NS.State then NS.State = {} end
    if NS.State.moneyWatch then return end
    NS.State.moneyWatch = ReadMoney()
end

function Bookings.OnPlayerMoney()
    if not NS.State then NS.State = {} end
    local money = ReadMoney()
    if type(money) ~= "number" then return end
    local previous = NS.State.moneyWatch
    NS.State.moneyWatch = money
    if type(previous) ~= "number" then return end -- first observation baselines
    local delta = money - previous
    if delta > 0 then
        RecordPaymentReceived(delta)
    elseif delta < 0 then
        RecordPaymentSent(-delta)
    end
end

function Bookings.HasPendingOutgoing(sender, portalCode)
    for _, request in ipairs(MuberXDB and MuberXDB.outgoing or {}) do
        if SamePlayer(request.driver, sender) and request.portalCode == portalCode and
            (request.status == "Pending" or request.status == "Queued") then
            return true
        end
    end
    return false
end

-- A correlated not-found line is proof the whisper never reached the
-- driver, so every live outgoing record to them settles at once
-- instead of hanging as a phantom Pending until the RequestTTL. X
-- and G withdrawals do not settle: the driver can still accept an
-- existing booking after stopping advertising, a rune pause, or a
-- disconnect. Only this not-found path expires records.
function Bookings.SettleOutgoingNotFound(address)
    if not MuberXDB or type(MuberXDB.outgoing) ~= "table" then return 0 end
    local now, settled = UtilMod.Now(), 0
    for _, request in ipairs(MuberXDB.outgoing) do
        if (request.status == "Pending" or request.status == "Queued")
            and (SamePlayer(request.driver, address) or SamePlayer(request.whisperAddress, address)) then
            request.status, request.updated = "Expired", now
            settled = settled + 1
            local portal = ConstantsMod.PortalByCode[request.portalCode]
            UtilMod.Print("Your request to " .. UtilMod.ShortName(request.driver) ..
                " for " .. (portal and portal.name or request.portalCode) ..
                " did not reach them: " .. UtilMod.ShortName(request.driver) ..
                " is not currently playing. It has been withdrawn.")
        end
    end
    -- Refresh synchronously, not through the coalesced front door:
    -- the coalescing window would leave Cancel on screen for a
    -- split second after the request settles, which reads as a
    -- withdrawable request that is no longer live. UI:Refresh
    -- still defers its tab pass under combat lockdown.
    if settled > 0 then NS.Mod("UI.MainFrame"):Refresh() end
    return settled
end

-- A booking the sender can withdraw: a New incoming request when the
-- sender is the rider, or an Accepted outgoing ride when the sender is
-- the driver. The Inbox gate for C uses this; the handler below applies
-- the same live-only rule before changing any record.
function Bookings.HasCancellableBooking(sender, portalCode)
    for _, request in ipairs(MuberXDB and MuberXDB.incoming or {}) do
        if SamePlayer(request.rider, sender) and request.portalCode == portalCode
            and request.status == "New" then return true end
    end
    for _, request in ipairs(MuberXDB and MuberXDB.outgoing or {}) do
        if SamePlayer(request.driver, sender) and request.portalCode == portalCode
            and request.status == "Accepted" then return true end
    end
    return false
end

-- A booking the sender can complete: an Accepted outgoing ride
-- whose driver is the sender. The Inbox gate for E uses this; the
-- handler below applies the same live-only rule before changing
-- any record.
function Bookings.HasCompletableBooking(sender, portalCode)
    for _, request in ipairs(MuberXDB and MuberXDB.outgoing or {}) do
        if SamePlayer(request.driver, sender) and request.portalCode == portalCode
            and request.status == "Accepted" then return true end
    end
    return false
end

-- Apply a remote completion. The sender is the only identity
-- trusted: a driver's completion matches an Accepted outgoing
-- record. Anything else is a stale or spoofed packet and is ignored.
local function HandleComplete(sender, portalCode)
    for _, request in ipairs(MuberXDB.outgoing) do
        if SamePlayer(request.driver, sender) and request.portalCode == portalCode
            and request.status == "Accepted" then
            request.status, request.updated = "Completed", UtilMod.Now()
            UtilMod.Print(UtilMod.ShortName(sender) .. " completed the ride.")
            NS.Mod("UI.MainFrame"):RequestRefresh()
            return true
        end
    end
    return false
end

-- Apply a remote cancel. The sender is the only identity trusted: a
-- rider's cancel matches a New incoming record, a driver's cancel
-- matches an Accepted outgoing record. Anything else is a stale or
-- spoofed packet and is ignored.
local function HandleCancel(sender, portalCode)
    for _, request in ipairs(MuberXDB.incoming) do
        if SamePlayer(request.rider, sender) and request.portalCode == portalCode
            and request.status == "New" then
            request.status, request.updated = "Cancelled", UtilMod.Now()
            UtilMod.Print(UtilMod.ShortName(sender) .. " cancelled their request.")
            NS.Mod("UI.MainFrame"):RequestRefresh()
            return true
        end
    end
    for _, request in ipairs(MuberXDB.outgoing) do
        if SamePlayer(request.driver, sender) and request.portalCode == portalCode
            and request.status == "Accepted" then
            request.status, request.updated = "Cancelled", UtilMod.Now()
            UtilMod.Print(UtilMod.ShortName(sender) .. " cancelled the ride.")
            NS.Mod("UI.MainFrame"):RequestRefresh()
            return true
        end
    end
    return false
end

function Bookings.HandleBookingMessage(sender, fields)
    local command = fields[1]
    if fields[2] ~= ConstantsMod.ProtocolVersion then return end
    if command == "R" then
        HandleIncomingRequest(sender, fields, "ADDON")
    elseif command == "A" then
        UpdateOutgoing(sender, "Accepted", fields[3])
    elseif command == "N" then
        UpdateOutgoing(sender, "Declined", fields[3], fields[4])
    elseif command == "C" then
        HandleCancel(sender, fields[3])
    elseif command == "E" then
        HandleComplete(sender, fields[3])
    end
end

-- Rider cancels an unanswered request. The record flips only when the
-- cancel whisper is delivered, mirroring ReplyToRequest: a queued or
-- refused send leaves the request live for a retry.
function Bookings.CancelOutgoingRequest(driver, portalCode)
    for _, request in ipairs(MuberXDB.outgoing) do
        if SamePlayer(request.driver, driver) and request.portalCode == portalCode
            and (request.status == "Pending" or request.status == "Queued") then
            local sent = SendBookingReply(driver, { "C", ConstantsMod.ProtocolVersion, portalCode }, function()
                request.status, request.updated = "Cancelled", UtilMod.Now()
                ChatWhisper(driver, RiderCancelText(PortalName(portalCode)))
                UtilMod.Print("Request to " .. UtilMod.ShortName(driver) .. " cancelled.")
                NS.Mod("UI.MainFrame"):RequestRefresh()
            end)
            if not sent then
                UtilMod.Print("Could not send cancel. Request remains pending.")
                return false
            end
            return true
        end
    end
    return false
end

-- Driver cancels an accepted ride. The nth Accepted incoming record
-- (or a record passed directly) is the target, mirroring
-- ReplyToRequest's nth-New selection.
function Bookings.CancelIncomingRide(requestOrIndex)
    local request
    if type(requestOrIndex) == "table" then
        request = requestOrIndex
    else
        local wanted, seen = tonumber(requestOrIndex) or 0, 0
        for _, candidate in ipairs(MuberXDB.incoming) do
            if candidate.status == "Accepted" then
                seen = seen + 1
                if seen == wanted then request = candidate; break end
            end
        end
    end
    if not request or request.status ~= "Accepted" then return false end

    local rider = request.rider
    local sent = SendBookingReply(rider, { "C", ConstantsMod.ProtocolVersion, request.portalCode }, function()
        request.status, request.updated = "Cancelled", UtilMod.Now()
        ChatWhisper(rider, DriverCancelText(PortalName(request.portalCode)))
        UtilMod.Print("Cancelled " .. UtilMod.ShortName(rider) .. "'s ride.")
        NS.Mod("UI.MainFrame"):RequestRefresh()
    end)
    if not sent then
        UtilMod.Print("Could not send cancel. Ride remains accepted.")
        return false
    end
    return true
end

-- Driver completes an accepted ride. The nth Accepted incoming
-- record (or a record passed directly) is the target, mirroring
-- CancelIncomingRide. The record flips only when the completion
-- whisper is delivered, like the cancel: a queued or refused send
-- leaves the ride accepted for a retry.
function Bookings.CompleteIncomingRide(requestOrIndex)
    local request
    if type(requestOrIndex) == "table" then
        request = requestOrIndex
    else
        local wanted, seen = tonumber(requestOrIndex) or 0, 0
        for _, candidate in ipairs(MuberXDB.incoming) do
            if candidate.status == "Accepted" then
                seen = seen + 1
                if seen == wanted then request = candidate; break end
            end
        end
    end
    if not request or request.status ~= "Accepted" then return false end

    local rider = request.rider
    local sent = SendBookingReply(rider, { "E", ConstantsMod.ProtocolVersion, request.portalCode }, function()
        request.status, request.updated = "Completed", UtilMod.Now()
        UtilMod.Print("Completed " .. UtilMod.ShortName(rider) .. "'s ride.")
        NS.Mod("UI.MainFrame"):Refresh()
    end)
    if not sent then
        UtilMod.Print("Could not send completion. Ride remains accepted.")
        return false
    end
    return true
end

-- Local cleanup for a Completed incoming record only: no packet
-- and no stats change, since accept, complete, and payment have
-- already counted. The handler takes the row's table reference
-- and refuses any record whose status is not Completed, so a
-- live or pending record can never be deleted locally and desync
-- the peer. Deleting an unrated Completed record forfeits its
-- rating opportunity.
function Bookings.RemoveCompletedRide(request)
    if type(request) ~= "table" or request.status ~= "Completed" then return false end
    for index, candidate in ipairs(MuberXDB.incoming or {}) do
        if candidate == request then
            table.remove(MuberXDB.incoming, index)
            NS.Mod("UI.MainFrame"):RequestRefresh()
            return true
        end
    end
    return false
end

-- Session TTL for unanswered requests, run from the maintenance
-- ticker. Only New incoming and Pending/Queued outgoing records age
-- out; Accepted rides end only through cancel or completion. The
-- rider's own outgoing expiry gets a chat line; incoming expiry is
-- silent, as the request was never the local player's own. Terminal
-- Declined/Cancelled/Expired records are deleted once RequestTTL has
-- passed since updated (falling back to created), iterating
-- backwards; Completed records never TTL-delete.
function Bookings.ExpireStaleRequests()
    if not MuberXDB then return 0 end
    local now, changed = UtilMod.Now(), 0
    -- Grace hold: a request that arrived while the rune guard was
    -- paused declines with the runes reason if the driver is still
    -- paused when its window closes, so the rider gets a Declined
    -- (and Request again) instead of a silent TTL expiry. Restock
    -- inside the window clears the stamp and the request accepts
    -- normally. A failed send leaves the record New for the next
    -- maintenance pass.
    for _, request in ipairs(MuberXDB.incoming) do
        if request.status == "New" and type(request.runeHoldUntil) == "number"
            and now >= request.runeHoldUntil then
            if PortalServicesMod.RunePaused() then
                local sent = TransportMod.SendWhisper(request.rider,
                    { "N", ConstantsMod.ProtocolVersion, request.portalCode, "No Runes of Portals" },
                    "booking-unavailable:" .. string.lower(request.rider),
                    function() ChatWhisper(request.rider, DeclineWhisperText("No runes")) end)
                if sent then
                    request.status, request.updated = "Declined", now
                    changed = changed + 1
                    UtilMod.Print("Declined " .. UtilMod.ShortName(request.rider) .. "'s held request: out of Runes of Portals.")
                end
            else
                request.runeHoldUntil = nil
            end
        end
    end
    for _, request in ipairs(MuberXDB.incoming) do
        if request.status == "New" and type(request.created) == "number"
            and now - request.created > ConstantsMod.RequestTTL then
            request.status, request.updated = "Expired", now
            changed = changed + 1
        end
    end
    for _, request in ipairs(MuberXDB.outgoing) do
        if (request.status == "Pending" or request.status == "Queued")
            and type(request.created) == "number" and now - request.created > ConstantsMod.RequestTTL then
            request.status, request.updated = "Expired", now
            changed = changed + 1
            local portal = ConstantsMod.PortalByCode[request.portalCode]
            UtilMod.Print("Your request to " .. UtilMod.ShortName(request.driver) ..
                " for " .. (portal and portal.name or request.portalCode) .. " expired without an answer.")
        end
    end
    local function staleTerminalStamp(request)
        if request.status ~= "Declined" and request.status ~= "Cancelled" and request.status ~= "Expired" then
            return nil
        end
        if type(request.updated) == "number" then return request.updated end
        if type(request.created) == "number" then return request.created end
        return nil
    end
    for _, listName in ipairs({ "incoming", "outgoing" }) do
        local list = MuberXDB[listName]
        if type(list) == "table" then
            for index = #list, 1, -1 do
                local stamp = staleTerminalStamp(list[index])
                if stamp and now - stamp > ConstantsMod.RequestTTL then
                    table.remove(list, index)
                    changed = changed + 1
                end
            end
        end
    end
    if changed > 0 then NS.Mod("UI.MainFrame"):RequestRefresh() end
    return changed
end

-- No tip rider anymore. The request carries the listing's advertised
-- price for the destination (field 3 keeps its wire position), and the
-- requester pays that price; the driver's per-city last-price memory stays a
-- driver-side affordance only.
-- The rider's own rating summary for trailing R fields 9/10:
-- the one-decimal average and the review count, or nil when the
-- rider has no reviews yet. Reads the rider stats counters only.
local function RiderRatingWire()
    local stats = type(MuberXDB) == "table" and MuberXDB.stats or nil
    local rider = type(stats) == "table" and stats.rider or nil
    local count = tonumber(rider and rider.reviewsReceived) or 0
    local points = tonumber(rider and rider.reviewPoints) or 0
    if count < 1 or points <= 0 then return nil end
    local average = points / count
    if average <= 0 or average > 5 then return nil end
    return string.format("%.1f", average), tostring(math.floor(count))
end

function Bookings.RequestPortal(driver, portalCode, muberxXEats)
    local portal = ConstantsMod.PortalByCode[portalCode]
    local driverKey = UtilMod.NameKey(driver)
    local listing = driverKey and NS.State.listings[driverKey]
    if not driver or driver == "" or not portal or not listing or UtilMod.Now() - listing.seen > ConstantsMod.ListingTTLFor(listing) then
        UtilMod.Print("Select a current Driver listing and destination first.")
        return false
    end
    if listing.prices[portalCode] == nil then
        UtilMod.Print("That Driver does not advertise this destination.")
        return false
    end
    if Bookings.HasPendingOutgoing(driver, portalCode) then
        local portal = ConstantsMod.PortalByCode[portalCode]
        UtilMod.Print("You already have a pending request to " .. UtilMod.ShortName(driver) ..
            " for " .. (portal and portal.name or portalCode) .. ".")
        return false
    end
    -- The rider may request the driver's conjured food and water.
    -- The flag rides as wire field 6, only when something is requested
    -- ("F", "W" or "FW"); anything else is ignored so a malformed flag can
    -- never sink the portal request itself.
    if muberxXEats ~= "F" and muberxXEats ~= "W" and muberxXEats ~= "FW" then muberxXEats = nil end
    local price = UtilMod.ClampGold(listing.prices[portalCode])
    local fields = { "R", ConstantsMod.ProtocolVersion, portalCode, tostring(price), UtilMod.FactionCode() }
    -- Quote the listing's advertised eats prices in fields 7/8 so the
    -- driver prices the pending row from the quote, not its settings.
    local quotedEatsPrices
    if muberxXEats then
        fields[6] = muberxXEats
        fields[7] = listing.food or ""
        fields[8] = listing.water or ""
        local food, water = tonumber(listing.food), tonumber(listing.water)
        if food or water then quotedEatsPrices = { food = food, water = water } end
    end
    -- The rider's own rating rides as trailing fields 9 and 10
    -- whenever they have reviews, keeping fields 6 to 8 as empty
    -- placeholders when no eats are requested so 9 and 10 stay
    -- contiguous for the receiver's parse.
    local average, count = RiderRatingWire()
    if average then
        if not muberxXEats then fields[6], fields[7], fields[8] = "", "", "" end
        fields[9], fields[10] = average, count
    end
    local target = listing.whisperAddress or listing.name
    -- The record starts Queued and only advances to Pending when the
    -- outbox accepts the send: enqueue success is not delivery, so a
    -- deferred or hard-failed request never claims to be sent. The
    -- record is inserted before the send because FlushQueue can fire
    -- the delivery callback synchronously.
    local request = {
        driver = listing.name, whisperAddress = target, portalCode = portalCode, price = price, transport = "ADDON",
        muberxXEats = muberxXEats, quotedEatsPrices = quotedEatsPrices, status = "Queued", created = UtilMod.Now(),
    }
    table.insert(MuberXDB.outgoing, 1, request)
    TrimRequests()
    local function dropQueuedRecord()
        for index, candidate in ipairs(MuberXDB.outgoing) do
            if candidate == request then table.remove(MuberXDB.outgoing, index) break end
        end
    end
    local sent = TransportMod.SendWhisper(target, fields, "booking:" .. UtilMod.NameKey(target) .. ":R", function()
        request.status, request.updated = "Pending", UtilMod.Now()
        PortalServicesMod.BumpStats("rider", "requests", portalCode)
        if muberxXEats then PortalServicesMod.BumpStats("rider", "muberxXEatsRequested", portalCode) end
        UtilMod.Print("Portal request sent to " .. UtilMod.ShortName(driver) .. ".")
        -- A short friendly note so the driver knows the destination and
        -- the total the requester pays (portal plus requested eats).
        -- Plain chat, never the booking path.
        ChatWhisper(target, AgreementNote("request", portal.name, price, muberxXEats, listing.food, listing.water))
        NS.Mod("UI.MainFrame"):Refresh()
    end, function(reason)
        dropQueuedRecord()
        UtilMod.Print("Portal request to " .. UtilMod.ShortName(driver) ..
            " could not be sent" .. (reason and (": " .. tostring(reason)) or "") .. ". It has not been sent.")
        NS.Mod("UI.MainFrame"):Refresh()
    end)
    if not sent then
        dropQueuedRecord()
        UtilMod.Print("Portal request could not be sent through MuberX's addon-message outbox. Try again when addon messaging is available.")
        return false
    end
    NS.Mod("UI.MainFrame"):Refresh()
    return true
end

function Bookings.ReplyToRequest(requestOrIndex, accept, reasonCode)
    local request
    if type(requestOrIndex) == "table" then
        request = requestOrIndex
    else
        local wanted, pending = tonumber(requestOrIndex) or 0, 0
        for _, candidate in ipairs(MuberXDB.incoming) do
            if candidate.status == "New" then
                pending = pending + 1
                if pending == wanted then request = candidate; break end
            end
        end
    end
    if not request or request.status ~= "New" then return false end

    local fields, declineCode
    if accept then
        fields = { "A", ConstantsMod.ProtocolVersion, request.portalCode }
    else
        declineCode = DeclineCodeOrDefault(reasonCode)
        fields = { "N", ConstantsMod.ProtocolVersion, request.portalCode, declineCode }
    end
    -- The booking state advances only when the reply is actually
    -- accepted by the client (delivery callback), never on enqueue:
    -- a queued accept is still a pending request until it goes out.
    local rider, portalCode, price, muberxXEats = request.rider, request.portalCode, request.price, request.muberxXEats
    local sent = SendBookingReply(request.rider, fields, function()
        request.status = accept and "Accepted" or "Declined"
        request.responseTransport, request.updated = "ADDON", UtilMod.Now()
        if accept then
            PortalServicesMod.BumpStats("driver", "portals", portalCode)
            -- A booking that carried a Muber Eats request also counts
            -- as a Muber Eats served; a plain booking counts as the portal only.
            if muberxXEats then PortalServicesMod.BumpStats("driver", "muberxXEats", portalCode) end
            -- A short friendly reply with the destination and the total
            -- the requester pays (portal plus requested eats). Plain
            -- chat, never the booking path.
            local quoted = type(request.quotedEatsPrices) == "table" and request.quotedEatsPrices or nil
            local function eatsPriceFor(kind)
                if quoted and type(quoted[kind]) == "number" then return quoted[kind] end
                return PortalServicesMod.EatsPrice(kind)
            end
            local foodPrice, waterPrice = eatsPriceFor("food"), eatsPriceFor("water")
            local portal = ConstantsMod.PortalByCode[portalCode]
            ChatWhisper(rider, AgreementNote("accept", portal and portal.name or portalCode, price, muberxXEats, foodPrice, waterPrice))
            -- Freeze the promised amount on the record: Offer Rides shows
            -- accepted lines from this snapshot, so a later eats price
            -- change cannot move what this rider was told to pay.
            request.acceptedTotal = RequestTotal(price, muberxXEats, foodPrice, waterPrice)
            request.acceptedEatsPrices = { food = tonumber(foodPrice) or 0, water = tonumber(waterPrice) or 0 }
            -- The invite rides with the accept, after the confirmation
            -- whisper, so the rider gets the invite and the terms together.
            -- The print follows the invite's real outcome: in combat the
            -- invite is deferred, and a refused invite must not be claimed.
            -- With autoInvite off no attempt goes out; the record marks
            -- "off" so the Accepted row shows the manual Invite button.
            local settings = MuberXDB and MuberXDB.settings
            if settings and settings.autoInvite == false then
                request.inviteState = "off"
                UtilMod.Print("Accepted " .. UtilMod.ShortName(rider) .. "; auto-invite is off, invite them manually. Casting remains manual.")
            else
                local outcome = InvitePlayer(rider, function(finalOutcome)
                    HandleInviteOutcome(request, finalOutcome, true)
                end)
                if outcome == "deferred" then
                    request.inviteState = "deferred"
                    UtilMod.Print("Accepted " .. UtilMod.ShortName(rider) .. "; the invite will follow when combat ends. Casting remains manual.")
                end
            end
        else
            ChatWhisper(rider, DeclineWhisperText(declineCode, PortalName(portalCode)))
            UtilMod.Print("Declined " .. UtilMod.ShortName(rider) .. "'s request (" .. declineCode .. ").")
        end
        NS.Mod("UI.MainFrame"):Refresh()
    end)
    if not sent then
        UtilMod.Print("Could not send booking response. Request remains pending.")
        return false
    end
    return true
end

-- The rider rates the driver once per accepted ride. The rating rides
-- as a whisper-only S packet {S, ver, rating, faction}; the driver
-- folds it into the stats (a global count and average, no per-city row,
-- DECISIONS.md). The sender is matched by NameKey, never by a name carried in
-- the payload (hard rule 12), and the record is only marked reviewed once the
-- send succeeds, so a refused rating never burns the ride.
function Bookings.SendReview(rating)
    rating = tonumber(rating)
    if not rating or rating ~= math.floor(rating) or rating < 1 or rating > 5 then return false end
    rating = math.floor(rating)
    local request
    for _, candidate in ipairs(MuberXDB.outgoing) do
        if (candidate.status == "Accepted" or candidate.status == "Completed") and not candidate.reviewed and not candidate.reviewSkipped then request = candidate; break end
    end
    if not request then return false end
    local fields = { "S", ConstantsMod.ProtocolVersion, tostring(rating), UtilMod.FactionCode() }
    local target = request.whisperAddress or request.driver
    -- Mark reviewed only on an accepted send, so a refused or
    -- merely queued rating never burns the ride. An unreachable
    -- driver (TargetOffline) is the exception: the pending rating
    -- is dropped permanently, so it cannot head-of-line block the
    -- rest of the unrated list.
    local sent = TransportMod.SendWhisper(target, fields, "review:" .. UtilMod.NameKey(target), function()
        request.reviewed, request.rating = true, rating
        UtilMod.Print("Rating sent to " .. UtilMod.ShortName(request.driver) .. ".")
        NS.Mod("UI.MainFrame"):Refresh()
    end, function(reason)
        if reason == "target offline" then
            request.reviewSkipped = true
            UtilMod.Print("Rating for " .. UtilMod.ShortName(request.driver) .. " could not be sent: the driver is offline. The pending rating was dropped.")
            NS.Mod("UI.MainFrame"):Refresh()
        end
    end)
    if not sent then
        UtilMod.Print("Rating could not be sent through MuberX's addon-message outbox. Try again when addon messaging is available.")
        return false
    end
    return true
end

-- The driver side. Match the sender against a recorded accepted ride
-- (NameKey, newest first) and fold the rating into the driver stats. A rider
-- with no matching accepted incoming record is counted by the inbox diagnostics
-- but not attributed here (DECISIONS.md); the matched record is marked
-- ratedByRider so a duplicate S packet can never double-count. The
-- inbound mark is separate from `reviewed`, which tracks the driver's
-- own rating of the rider: either side may rate first.
function Bookings.HandleReview(sender, fields)
    local rating = tonumber(fields[3])
    if not rating or rating ~= math.floor(rating) or rating < 1 or rating > 5 then return end
    rating = math.floor(rating)
    for _, request in ipairs(MuberXDB.incoming) do
        if (request.status == "Accepted" or request.status == "Completed") and not request.ratedByRider and SamePlayer(request.rider, sender) then
            request.ratedByRider, request.receivedRating = true, rating
            PortalServicesMod.BumpStats("driver", "reviewsReceived", request.portalCode)
            PortalServicesMod.BumpStats("driver", "reviewPoints", request.portalCode, rating)
            UtilMod.Print(UtilMod.ShortName(sender) .. " rated the ride " .. rating .. "/5.")
            NS.Mod("UI.MainFrame"):Refresh()
            return
        end
    end
end

-- Skip the newest unreviewed Accepted/Completed outgoing ride:
-- the same predicate SendReview scans. Local-only and permanent,
-- so the ride leaves the rate queue instead of blocking every
-- newer ride behind it.
function Bookings.SkipReview()
    for _, request in ipairs(MuberXDB.outgoing) do
        if (request.status == "Accepted" or request.status == "Completed") and not request.reviewed and not request.reviewSkipped then
            request.reviewSkipped = true
            NS.Mod("UI.MainFrame"):Refresh()
            return true
        end
    end
    return false
end

-- Skip every unreviewed Accepted/Completed outgoing ride at once.
function Bookings.SkipAllReviews()
    local changed = false
    for _, request in ipairs(MuberXDB.outgoing) do
        if (request.status == "Accepted" or request.status == "Completed") and not request.reviewed and not request.reviewSkipped then
            request.reviewSkipped = true
            changed = true
        end
    end
    if changed then NS.Mod("UI.MainFrame"):Refresh() end
    return changed
end

-- The driver rates the rider once per accepted ride, from the
-- row's own record: a newest-first scan would rate a different
-- rider than the row clicked when several rides are unrated.
-- The rating rides as a whisper-only T packet {T, ver, rating,
-- faction}, mirroring SendReview; the record is only marked
-- reviewed once the send is accepted, and a target offline
-- failure drops the pending rating permanently (reviewSkipped),
-- exactly as SendReview does.
function Bookings.SendRiderReview(request, rating)
    rating = tonumber(rating)
    if not rating or rating ~= math.floor(rating) or rating < 1 or rating > 5 then return false end
    rating = math.floor(rating)
    if type(request) ~= "table" or not request.rider then return false end
    if (request.status ~= "Accepted" and request.status ~= "Completed") or request.reviewed or request.reviewSkipped then return false end
    local fields = { "T", ConstantsMod.ProtocolVersion, tostring(rating), UtilMod.FactionCode() }
    local sent = TransportMod.SendWhisper(request.rider, fields, "riderReview:" .. UtilMod.NameKey(request.rider), function()
        -- Gate plus display: request.rating carries the rider's
        -- request-time average, so the rating just given is stored
        -- separately as givenRating for the row's blend display.
        request.reviewed = true
        request.givenRating = rating
        UtilMod.Print("Rating sent to " .. UtilMod.ShortName(request.rider) .. ".")
        NS.Mod("UI.MainFrame"):Refresh()
    end, function(reason)
        if reason == "target offline" then
            request.reviewSkipped = true
            UtilMod.Print("Rating for " .. UtilMod.ShortName(request.rider) .. " could not be sent: the rider is offline. The pending rating was dropped.")
            NS.Mod("UI.MainFrame"):Refresh()
        end
    end)
    if not sent then
        UtilMod.Print("Rating could not be sent through MuberX's addon-message outbox. Try again when addon messaging is available.")
        return false
    end
    return true
end

-- The rider side. Match the sender against a recorded accepted
-- ride (NameKey, newest first) and fold the rating into the rider
-- stats as global counters only: the average needs no per-city row.
-- A T for a still-Pending request, or for a sender with no accepted
-- ride, is dropped, so a rating never counts for a ride the driver
-- cancelled before casting it.
function Bookings.HandleRiderReview(sender, fields)
    local rating = tonumber(fields[3])
    if not rating or rating ~= math.floor(rating) or rating < 1 or rating > 5 then return end
    rating = math.floor(rating)
    for _, request in ipairs(MuberXDB.outgoing) do
        if (request.status == "Accepted" or request.status == "Completed") and not request.ratedByDriver and SamePlayer(request.driver, sender) then
            request.ratedByDriver, request.receivedRating = true, rating
            PortalServicesMod.BumpStats("rider", "reviewsReceived")
            PortalServicesMod.BumpStats("rider", "reviewPoints", nil, rating)
            UtilMod.Print(UtilMod.ShortName(sender) .. " rated you " .. rating .. "/5.")
            NS.Mod("UI.MainFrame"):Refresh()
            return
        end
    end
end
