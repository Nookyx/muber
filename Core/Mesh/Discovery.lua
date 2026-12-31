-- Core.Mesh.Discovery
-- Known-peer rounds, direct sender tracking, bounded gossip and offline back-off.
-- Only CHAT_MSG_ADDON's sender argument can create a directly heard peer.
local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

local Discovery = NS.Module("Core.Mesh.Discovery", { "Core.Constants", "Core.Util", "Core.Database", "Core.Protocol", "Core.Mesh.Transport", "Core.Mesh.Presence" }, { "UI.MainFrame", "Core.Mesh.NotFound" })
NS.Mesh = NS.Mesh or {}
NS.Mesh.Discovery = Discovery
local UtilMod = NS.Mod("Core.Util")
local ProtocolMod = NS.Mod("Core.Protocol")
local TransportMod = NS.Mod("Core.Mesh.Transport")
local ConstantsMod = NS.Mod("Core.Constants")

local qHistory = {}
local gossipHistory = {}
local lastRoundAt = -1000
local lastMaintainAt = 0
local lastGossipAt = {}
local lastGossipReplyAt = {}
local MAX_DISPLAY = 40
local SOURCE_RANK = { GOSSIP = 1, HELPER = 2, SEED = 3, LEGACY = 4, UNKNOWN = 5 }

local function Now() return UtilMod.Now() end
local function Key(name) return UtilMod.NameKey(name) or "" end
local function CleanName(name) return UtilMod.CleanPlayerName(name) end

local function BestSource(sources, fallback)
    local best, bestRank = fallback or "UNKNOWN", SOURCE_RANK[fallback or "UNKNOWN"] or 99
    for source, present in pairs(sources or {}) do
        local rank = SOURCE_RANK[source] or 99
        if present and rank < bestRank then best, bestRank = source, rank end
    end
    return best
end

local function NetworkTables()
    MuberXDB.network = MuberXDB.network or {}
    local network = MuberXDB.network
    network.peers = type(network.peers) == "table" and network.peers or {}
    network.direct = type(network.direct) == "table" and network.direct or {}
    network.candidates = type(network.candidates) == "table" and network.candidates or {}
    network.offline = type(network.offline) == "table" and network.offline or {}
    network.seenDrivers = type(network.seenDrivers) == "table" and network.seenDrivers or {}
    return network.peers, network.direct, network.candidates, network.offline, network.seenDrivers
end

-- The bounce-count table, kept separate from the offline table so
-- the escalating cooldown survives the offline record expiring or being
-- cleaned. Entry shape: { n = consecutive bounces, at = last bounce time }.
local function BounceTable()
    MuberXDB.network = MuberXDB.network or {}
    local network = MuberXDB.network
    network.bounces = type(network.bounces) == "table" and network.bounces or {}
    return network.bounces
end

local function RemoveSelfEntries(tbl)
    for key, entry in pairs(tbl) do
        local name = type(entry) == "table" and (entry.name or entry.displayName) or key
        if UtilMod.IsPlayerName(name) then tbl[key] = nil end
    end
end

local function PruneTable(tbl, limit, ttl, timestampKey)
    local now, entries = Now(), {}
    for key, entry in pairs(tbl) do
        local at = type(entry) == "table" and UtilMod.Num(entry[timestampKey]) or nil
        if not at or now - at > ttl or at > now + ConstantsMod.Network.FutureTolerance then
            tbl[key] = nil
        else
            entries[#entries + 1] = { key = key, at = at }
        end
    end
    table.sort(entries, function(a, b) return a.at < b.at end)
    while #entries > limit do
        local old = table.remove(entries, 1)
        tbl[old.key] = nil
    end
end

local function TouchOffline(key)
    local peers, direct, candidates, offline = NetworkTables()
    if offline[key] then offline[key] = nil end
    -- Inbound traffic from the name ends the bounce streak.
    BounceTable()[key] = nil
    local peer, directEntry, candidate = peers[key], direct[key], candidates[key]
    if peer then
        peer.offlineUntil, peer.rejectedUntil = nil, nil
        peer.tries, peer.lastQueryAt = 0, nil
    end
    if directEntry then
        directEntry.seenAt = Now()
        directEntry.offlineUntil, directEntry.rejectedUntil = nil, nil
        directEntry.tries, directEntry.lastQueryAt = 0, nil
    end
    if candidate then
        candidate.offlineUntil, candidate.rejectedUntil = nil, nil
        candidate.tries, candidate.lastQueryAt = 0, nil
    end
end

local function CleanEntry(entry, key)
    if type(entry) ~= "table" then return nil end
    local display = CleanName(entry.name or entry.displayName or key)
    if not display or UtilMod.IsPlayerName(display) then return nil end
    entry.name, entry.displayName = display, display
    entry.key, entry.canonicalKey = Key(display), Key(display)
    entry.address = UtilMod.Str(entry.whisperAddress or entry.address or display, 80) or display
    entry.whisperAddress = entry.address
    return entry
end

local function SanitizeTables()
    local peers, direct, candidates, offline, drivers = NetworkTables()
    for _, tbl in ipairs({ peers, direct, candidates, offline, drivers }) do RemoveSelfEntries(tbl) end
    for key, entry in pairs(peers) do
        if not CleanEntry(entry, key) then peers[key] = nil else entry.verified = true end
    end
    for key, entry in pairs(direct) do
        if not CleanEntry(entry, key) then direct[key] = nil end
    end
    for key, entry in pairs(candidates) do
        if not CleanEntry(entry, key) then
            candidates[key] = nil
        else
            entry.source = entry.source or "LEGACY"
            entry.sources = type(entry.sources) == "table" and entry.sources or { [entry.source] = true }
            entry.tries = UtilMod.Num(entry.tries, 0) or 0
        end
    end
    for key, entry in pairs(offline) do
        if type(entry) ~= "table" or not CleanName(entry.name or key) then offline[key] = nil end
    end
    for key, entry in pairs(drivers) do
        if not CleanEntry(entry, key) then drivers[key] = nil end
    end
    return peers, direct, candidates, offline, drivers
end

function Discovery.RemoveSelfEntries()
    SanitizeTables()
end

function Discovery.RememberDirect(sender, address, via, kind)
    -- sender is always the sender argument from CHAT_MSG_ADDON; never a payload name.
    local display = CleanName(sender)
    local addr = UtilMod.Str(address or sender, 80)
    if not display or not addr or UtilMod.IsPlayerName(display) then return false end
    local _, direct = NetworkTables()
    local key, now = Key(display), Now()
    local entry = direct[key] or {}
    entry.name, entry.displayName, entry.key, entry.canonicalKey = display, display, key, key
    entry.address, entry.whisperAddress = addr, addr
    entry.seenAt = now
    entry.via, entry.kind = via or "CHANNEL", kind or "H"
    direct[key] = entry
    TouchOffline(key)
    local _, _, candidates = NetworkTables()
    candidates[key] = nil
    PruneTable(direct, ConstantsMod.Network.MaxDirect, ConstantsMod.Network.PeerTTL, "seenAt")
    return true
end

function Discovery.RememberPeer(sender, address, via)
    -- A verified contact requires a real inbound addon WHISPER event from sender.
    local display = CleanName(sender)
    local addr = UtilMod.Str(address or sender, 80)
    if not display or not addr or UtilMod.IsPlayerName(display) then return false end
    local peers = NetworkTables()
    local key, now = Key(display), Now()
    local entry = peers[key] or {}
    entry.name, entry.displayName, entry.key, entry.canonicalKey = display, display, key, key
    entry.address, entry.whisperAddress = addr, addr
    entry.verified, entry.seenAt = true, now
    entry.tries, entry.lastQueryAt = 0, nil
    entry.via = via or "WHISPER"
    peers[key] = entry
    Discovery.RememberDirect(display, addr, "WHISPER", "CONTACT")
    local _, _, candidates = NetworkTables()
    candidates[key] = nil
    PruneTable(peers, ConstantsMod.Network.MaxPeers, ConstantsMod.Network.PeerTTL, "seenAt")
    return true
end

function Discovery.RememberDriver(sender, via, address)
    -- A D beacon from the event sender is the only way to become a portal driver.
    local display = CleanName(sender)
    local addr = UtilMod.Str(address or sender, 80)
    if not display or not addr or UtilMod.IsPlayerName(display) then return false end
    local _, _, _, _, drivers = NetworkTables()
    local key, now = Key(display), Now()
    drivers[key] = {
        name = display, displayName = display, key = key, canonicalKey = key,
        address = addr, whisperAddress = addr,
        seenAt = now, via = via or "CHANNEL",
    }
    Discovery.RememberDirect(display, addr, via or "CHANNEL", "D")
    PruneTable(drivers, ConstantsMod.Network.MaxPeers, ConstantsMod.Network.PeerTTL, "seenAt")
    return true
end

function Discovery.ForgetDriver(sender)
    local display = CleanName(sender)
    if not display then return false end
    local _, _, _, _, drivers = NetworkTables()
    drivers[Key(display)] = nil
    return true
end

function Discovery.ForgetDirect(sender)
    local display = CleanName(sender)
    if not display then return false end
    local _, direct = NetworkTables()
    direct[Key(display)] = nil
    return true
end

function Discovery.Discover(name, source, sourceName, address)
    -- Gossip, helper and static seed entries are candidates only.
    local display = CleanName(name)
    local addr = UtilMod.Str(address or name, 80)
    if not display or not addr or UtilMod.IsPlayerName(display) then return false end
    local peers, direct, candidates, offline = NetworkTables()
    local key, now = Key(display), Now()
    if peers[key] and peers[key].verified and now - (peers[key].seenAt or 0) <= ConstantsMod.Network.PeerTTL then return false end
    if direct[key] and now - (direct[key].seenAt or 0) <= ConstantsMod.Network.ChannelFresh then return false end
    local blocked = offline[key]
    if blocked and ((blocked.untilAt or 0) > now or (blocked.rejectedUntil or 0) > now) then return false end
    local existing = candidates[key]
    if existing and ((existing.offlineUntil or 0) > now or (existing.rejectedUntil or 0) > now) then return false end
    local entry = existing or {
        name = display, displayName = display, key = key, canonicalKey = key,
        address = addr, whisperAddress = addr,
        addedAt = now, suggestedAt = now, tries = 0, sources = {},
    }
    entry.name, entry.displayName, entry.key, entry.canonicalKey = display, display, key, key
    entry.address = entry.address or addr
    entry.whisperAddress = entry.address
    entry.addedAt = entry.addedAt or now
    entry.suggestedAt = now
    entry.sources = type(entry.sources) == "table" and entry.sources or {}
    entry.sources[source or entry.source or "UNKNOWN"] = true
    entry.source = BestSource(entry.sources, entry.source)
    if sourceName then entry.suggestedBy = CleanName(sourceName) end
    candidates[key] = entry
    PruneTable(candidates, ConstantsMod.Network.MaxCandidates, ConstantsMod.Network.CandidateTTL, "suggestedAt")
    return true
end

local function ListFromTable(tbl, mode)
    local out, now = {}, Now()
    for key, entry in pairs(tbl) do
        if type(entry) == "table" and type(entry.name) == "string" then
            local at = entry.seenAt or entry.suggestedAt or entry.addedAt or 0
            if now - at <= ConstantsMod.Network.PeerTTL and not UtilMod.IsPlayerName(entry.name) then
                out[#out + 1] = {
                    key = key, canonicalKey = entry.canonicalKey or key,
                    name = entry.name, displayName = entry.displayName or entry.name,
                    address = entry.whisperAddress or entry.address or entry.name,
                    whisperAddress = entry.whisperAddress or entry.address or entry.name,
                    seenAt = entry.seenAt, suggestedAt = entry.suggestedAt or entry.addedAt,
                    verified = mode == "CONTACT", source = entry.source, sources = entry.sources,
                    suggestedBy = entry.suggestedBy, via = entry.via, kind = entry.kind,
                    tries = entry.tries or 0, lastQueryAt = entry.lastQueryAt or 0,
                    offlineUntil = entry.offlineUntil or entry.untilAt,
                    rejectedUntil = entry.rejectedUntil, reason = entry.reason,
                }
            end
        end
    end
    table.sort(out, function(a, b)
        local aa, bb = a.seenAt or a.suggestedAt or 0, b.seenAt or b.suggestedAt or 0
        if aa ~= bb then return aa > bb end
        return a.key < b.key
    end)
    return out
end

function Discovery.Contacts()
    local peers = NetworkTables()
    return ListFromTable(peers, "CONTACT")
end

function Discovery.DirectClients()
    local _, direct = NetworkTables()
    return ListFromTable(direct, "DIRECT")
end

function Discovery.Candidates(source)
    local _, _, candidates = NetworkTables()
    local out = ListFromTable(candidates, "CANDIDATE")
    if not source then return out end
    local filtered = {}
    for _, entry in ipairs(out) do
        if entry.source == source or (type(entry.sources) == "table" and entry.sources[source]) then
            filtered[#filtered + 1] = entry
        end
    end
    return filtered
end

function Discovery.Drivers()
    local _, _, _, _, drivers = NetworkTables()
    local all, active, now = ListFromTable(drivers, "DRIVER"), {}, Now()
    for _, entry in ipairs(all) do
        local ttl = ConstantsMod.ListingTTLFor(entry)
        if entry.seenAt and now - entry.seenAt <= ttl then active[#active + 1] = entry end
    end
    return active
end

-- One shared test for "this name is in an active offline cooldown":
-- the not-found back-off record (untilAt) or the rejection record
-- (rejectedUntil) still lies in the future. Readers: Discovery.Probe,
-- Discovery.WhisperRound and the beacon rider gate in Core.Mesh.Beacons.
function Discovery.IsOffline(name)
    local display = CleanName(name)
    if not display then return false end
    local _, _, _, offline = NetworkTables()
    local blocked = offline[Key(display)]
    if not blocked then return false end
    local now = Now()
    return (blocked.untilAt or 0) > now or (blocked.rejectedUntil or 0) > now
end

function Discovery.Offline()
    local _, _, _, offline = NetworkTables()
    local now, active = Now(), {}
    for key, entry in pairs(offline) do
        local untilAt = entry.untilAt or entry.offlineUntil or 0
        local rejectedUntil = entry.rejectedUntil or 0
        if untilAt > now or rejectedUntil > now then
            active[key] = entry
        else
            offline[key] = nil
        end
    end
    return ListFromTable(active, "OFFLINE")
end

function Discovery.ListPeers(includeCandidates)
    local out, seen = {}, {}
    for _, entry in ipairs(Discovery.Contacts()) do
        out[#out + 1] = entry
        seen[entry.key] = true
    end
    if includeCandidates then
        for _, entry in ipairs(Discovery.DirectClients()) do
            if not seen[entry.key] then out[#out + 1] = entry; seen[entry.key] = true end
        end
        for _, entry in ipairs(Discovery.Candidates()) do
            if not seen[entry.key] then out[#out + 1] = entry; seen[entry.key] = true end
        end
    end
    return out
end

local function CapLeft(history, maxCount, window)
    local now = Now()
    for index = #history, 1, -1 do
        if now - history[index] >= window then table.remove(history, index) end
    end
    return math.max(0, maxCount - #history)
end

local function WasHeardOnChannelRecently(key)
    local _, direct = NetworkTables()
    local entry = direct[key]
    return entry and entry.via == "CHANNEL" and Now() - (entry.seenAt or 0) < ConstantsMod.Network.ChannelFresh
end

local function QueryGap(entry, contact, direct)
    if contact then return ConstantsMod.Network.ContactGap end
    if direct then return ConstantsMod.Network.QueryGap end
    if (entry.tries or 0) > 0 then return ConstantsMod.Network.CandidateRetryGap end
    return ConstantsMod.Network.QueryGap
end

local function CandidateRecord(name, address, source)
    local _, _, candidates = NetworkTables()
    local key = Key(name)
    local entry = candidates[key]
    if not entry then
        entry = {
            name = name, displayName = name, key = key, canonicalKey = key,
            address = address or name, whisperAddress = address or name, source = source or "UNKNOWN",
            sources = { [source or "UNKNOWN"] = true }, suggestedAt = Now(), addedAt = Now(), tries = 0,
        }
        candidates[key] = entry
    end
    return key, entry
end

function Discovery.Probe(name, force, address, source)
    local display = CleanName(name)
    local addr = UtilMod.Str(address or name, 80)
    if not display or not addr or UtilMod.IsPlayerName(display) or not TransportMod then return false end
    local peers, direct, candidates = NetworkTables()
    local key, now = Key(display), Now()
    -- Check cooldown before CandidateRecord: a forced scan must never recreate
    -- an active candidate for a name that the server just reported missing.
    if Discovery.IsOffline(display) then return false end
    local peer, directEntry, candidate = peers[key], direct[key], candidates[key]
    local record = peer or candidate or directEntry
    if not record then
        key, record = CandidateRecord(display, addr, source)
        candidate = record
    end
    if record.offlineUntil and record.offlineUntil > now then return false end
    if record.rejectedUntil and record.rejectedUntil > now then return false end
    if WasHeardOnChannelRecently(key) then return false end
    if not peer and not directEntry and (record.tries or 0) >= ConstantsMod.Network.CandidateTries then
        return false
    end
    if CapLeft(qHistory, ConstantsMod.Network.QueryCap, ConstantsMod.Network.QueryCapWindow) <= 0 then return false end
    local gap = force and 15 or QueryGap(record, peer and peer.verified == true, directEntry ~= nil)
    if now - (record.lastQueryAt or 0) < gap then return false end

    local faction = UtilMod.FactionCode()
    if faction == "" then return false end
    local fields = { "Q", ConstantsMod.ProtocolVersion, faction }
    local ok = TransportMod.SendWhisper(record.address or record.whisperAddress or addr, fields, "query:" .. key)
    if ok then
        record.lastQueryAt = now
        record.tries = (record.tries or 0) + 1
        qHistory[#qHistory + 1] = now
        NS.Mod("Core.Mesh.NotFound").ProbeSent(now) -- opens the flow window for the suspect streak.
    end
    return ok
end

-- Freshness gate on probe targets. A non-contact, non-direct
-- candidate is only probe-eligible while its latest suggestion is fresh:
-- LEGACY and UNKNOWN entries are persisted saves or unsourced remnants that
-- go stale fastest, HELPER/SEED are volunteer lists, GOSSIP is added fresh
-- already and gets the generous bound. Trusted contacts and directly heard
-- peers keep their existing bounds and are never gated.
local function ProbeFreshLimit(source)
    if source == "HELPER" or source == "SEED" then return ConstantsMod.Network.ProbeFreshHelper end
    if source == "GOSSIP" then return ConstantsMod.Network.ProbeFreshGossip end
    return ConstantsMod.Network.ProbeFreshLegacy
end

local function KnownForRound(scope)
    local list, seen = {}, {}
    local function add(entry, category)
        if not entry or not entry.key or seen[entry.key] then return end
        list[#list + 1] = {
            key = entry.key, name = entry.name, address = entry.address or entry.whisperAddress or entry.name,
            seenAt = entry.seenAt or entry.suggestedAt or entry.addedAt or 0,
            contact = category == "CONTACT", direct = category == "DIRECT",
            source = BestSource(entry.sources, entry.source or "UNKNOWN"),
            tries = entry.tries or 0, lastQueryAt = entry.lastQueryAt or 0,
        }
        seen[entry.key] = true
    end
    for _, entry in ipairs(Discovery.Contacts()) do add(entry, "CONTACT") end
    for _, entry in ipairs(Discovery.DirectClients()) do add(entry, "DIRECT") end
    local sourceOrder = scope == "core" and { "GOSSIP", "HELPER", "SEED" } or { "GOSSIP", "HELPER", "SEED", "LEGACY" }
    for _, source in ipairs(sourceOrder) do
        for _, entry in ipairs(Discovery.Candidates(source)) do add(entry, "CANDIDATE") end
    end
    table.sort(list, function(a, b)
        local rank = { GOSSIP = 3, HELPER = 4, SEED = 5, LEGACY = 6 }
        local ar = a.contact and 1 or (a.direct and 2 or (rank[a.source] or 8))
        local br = b.contact and 1 or (b.direct and 2 or (rank[b.source] or 8))
        if ar ~= br then return ar < br end
        if a.seenAt ~= b.seenAt then return a.seenAt > b.seenAt end
        return a.key < b.key
    end)
    return list
end

function Discovery.WhisperRound(scope, force)
    if not MuberXDB or TransportMod.cantSend then return 0 end
    local now = Now()
    -- While the suspect flag is armed, automatic rounds pause and
    -- send nothing; a forced scan (the player's own /muberx scan) still
    -- answers. The check runs before lastRoundAt is set, so the first round
    -- after the pause fires immediately.
    if not force and NS.State and (NS.State.notFoundSuspectUntil or 0) > now then return 0 end
    if not force and now - lastRoundAt < ConstantsMod.Network.WhisperRoundGap then return 0 end
    local left = CapLeft(qHistory, ConstantsMod.Network.QueryCap, ConstantsMod.Network.QueryCapWindow)
    if left <= 0 then return 0 end
    lastRoundAt = now
    local selected, cap = {}, math.min(ConstantsMod.Network.QueryRoundMax, left)
    local list = KnownForRound(scope or "core")
    for _, entry in ipairs(list) do
        if #selected >= cap then break end
        if not WasHeardOnChannelRecently(entry.key) then
            local peers, direct, candidates = NetworkTables()
            local record = peers[entry.key] or candidates[entry.key] or direct[entry.key] or entry
            local blockedNow = Discovery.IsOffline(entry.name)
            local maxed = not entry.contact and not entry.direct and (record.tries or 0) >= ConstantsMod.Network.CandidateTries
            -- A suggestion that went stale is not a probe target
            -- anymore. This is the storm defense: 49 stale candidates,
            -- most logged out long before the round, must not be re-whispered
            -- every retry gap just because they survived in the table.
            local stale = not entry.contact and not entry.direct and
                now - (entry.seenAt or 0) > ProbeFreshLimit(entry.source)
            local gap = QueryGap(record, entry.contact, entry.direct)
            if not blockedNow and not maxed and not stale and
                not (record.offlineUntil and record.offlineUntil > now) and
                not (record.rejectedUntil and record.rejectedUntil > now) and
                now - (record.lastQueryAt or 0) >= (force and 15 or gap) then
                if (entry.contact or entry.direct) and (record.tries or 0) >= ConstantsMod.Network.SilentProbeLimit then
                    -- A trusted peer that would be probed now but has
                    -- already used its probe budget is taken offline with reason
                    -- SILENT instead of being re-probed. On Forever the not-found
                    -- line can arrive as an unreadable secret value, so the
                    -- reactive not-found back-off never runs for such peers and
                    -- rounds would otherwise whisper them every round forever.
                    Discovery.MarkOffline(entry.name, "SILENT")
                else
                    selected[#selected + 1] = entry
                end
            end
        end
    end
    for _, entry in ipairs(selected) do Discovery.Probe(entry.name, force, entry.address, entry.source) end
    return #selected
end

local function GossipNames(exceptName)
    -- Gossip is built ONLY from names in direct, populated by the actual event
    -- sender of a valid MUBERX packet. Helper/seed/gossip suggestions never leak.
    local _, direct = NetworkTables()
    local now, except, seen, entries = Now(), Key(exceptName), {}, {}
    for key, entry in pairs(direct) do
        local at = entry.seenAt or 0
        if key ~= except and not Discovery.IsOffline(entry.name) and at > 0 and now - at <= ConstantsMod.Network.GossipFresh and
            not UtilMod.IsPlayerName(entry.name) and not seen[key] then
            entries[#entries + 1] = { key = key, name = entry.name, seenAt = at }
            seen[key] = true
        end
    end
    table.sort(entries, function(a, b)
        if a.seenAt ~= b.seenAt then return a.seenAt > b.seenAt end
        return a.key < b.key
    end)
    local names = {}
    for index = 1, math.min(#entries, ConstantsMod.Network.GossipNames) do
        names[#names + 1] = entries[index].name
    end
    return names
end

function Discovery.SendGossip(target, force)
    local display = CleanName(target)
    if not display or UtilMod.IsPlayerName(display) then return false end
    local key, now = Key(display), Now()
    if not force and now - (lastGossipAt[key] or 0) < ConstantsMod.Network.GossipGap then return false end
    if CapLeft(gossipHistory, ConstantsMod.Network.GossipCap, ConstantsMod.Network.GossipCapWindow) <= 0 then return false end
    local names = GossipNames(display)
    if #names == 0 then return false end
    local fields = { "K", ConstantsMod.ProtocolVersion, UtilMod.FactionCode() }
    for _, name in ipairs(names) do fields[#fields + 1] = name end
    local payload = ProtocolMod.Pack(fields)
    while not payload and #fields > 3 do
        table.remove(fields)
        payload = ProtocolMod.Pack(fields)
    end
    if not payload then return false end
    local ok = TransportMod.SendWhisper(display, fields, "gossip:" .. key)
    if ok then
        lastGossipAt[key] = now
        gossipHistory[#gossipHistory + 1] = now
    end
    return ok
end

function Discovery.ReceiveGossip(sender, fields)
    local faction = UtilMod.FactionCode()
    if faction == "" or fields[3] ~= faction then return 0 end
    local added, sourceName = 0, CleanName(sender)
    for index = 4, math.min(#fields, 3 + ConstantsMod.Network.GossipNames) do
        local name = CleanName(fields[index])
        if name and Discovery.Discover(name, "GOSSIP", sourceName, name) then added = added + 1 end
    end
    local now, sourceKey = Now(), Key(sender)
    if added > 0 and now - (lastGossipReplyAt[sourceKey] or 0) >= ConstantsMod.Network.GossipGap then
        lastGossipReplyAt[sourceKey] = now
        Discovery.SendGossip(sender, false)
        Discovery.WhisperRound("confirm", false)
    end
    NS.Mod("UI.MainFrame"):RequestRefresh()
    return added
end

function Discovery.OnWhisperContact(sender)
    if not Discovery.RememberPeer(sender, sender, "WHISPER") then return false end
    Discovery.SendGossip(sender, false)
    return true
end

function Discovery.OnChannelJoined()
    Discovery.WhisperRound("core", false)
end

function Discovery.MarkOffline(name, reason)
    local display = CleanName(name)
    if not display or UtilMod.IsPlayerName(display) then return false end
    local peers, direct, candidates, offline = NetworkTables()
    local key, now = Key(display), Now()
    local record = candidates[key] or direct[key] or peers[key]
    local tries = record and (record.tries or 0) or 0
    local rejectedUntil = tries >= ConstantsMod.Network.CandidateTries and now + ConstantsMod.Network.RejectedCooldown or nil
    -- Escalating back-off, mirrored from Wuber's OFFLINE_FOR /
    -- OFFLINE_FOUNDER / OFFLINE_AGAIN. The first not-found bounce cools down
    -- for OfflineCooldown, a second consecutive bounce for
    -- OfflineCooldownSecond, a third or later for OfflineCooldownThird. The
    -- count lives in network.bounces (not in the offline record, which is
    -- deleted when the cooldown expires) and a record older than
    -- OfflineBounceDecay no longer counts toward the streak, so a name quiet
    -- for a full day starts over at the flat cooldown. Inbound traffic resets
    -- the count in TouchOffline.
    local bounces = BounceTable()
    local bounce = bounces[key]
    if not bounce or now - (bounce.at or 0) > ConstantsMod.Network.OfflineBounceDecay then
        bounce = { n = 0 }
        bounces[key] = bounce
    end
    bounce.n = (bounce.n or 0) + 1
    bounce.at = now
    local cooldown = ConstantsMod.Network.OfflineCooldown
    if bounce.n >= 3 then
        cooldown = ConstantsMod.Network.OfflineCooldownThird
    elseif bounce.n == 2 then
        cooldown = ConstantsMod.Network.OfflineCooldownSecond
    end
    local untilAt = now + cooldown
    offline[key] = {
        name = display, key = key, address = record and (record.address or record.whisperAddress) or display,
        untilAt = untilAt, rejectedUntil = rejectedUntil, reason = reason or "NOT_FOUND", seenAt = now,
    }
    -- An offline/not-found peer is retained only in the cooldown table. It must
    -- not continue appearing as a direct client, verified contact or driver.
    peers[key], direct[key], candidates[key] = nil, nil, nil
    local _, _, _, _, drivers = NetworkTables()
    drivers[key] = nil
    if NS.State then
        NS.State.offlineEvents = (NS.State.offlineEvents or 0) + 1
        if NS.State.presence then NS.State.presence[key] = nil end
        if NS.State.listings then NS.State.listings[key] = nil end
    end
    local ui = NS.Modules and NS.Modules["UI.MainFrame"]
    if ui and type(ui.Refresh) == "function" then pcall(ui.Refresh, ui) end
    return true
end

local function ExpireSilentCandidates(now)
    local peers, direct, candidates = NetworkTables()
    local expired, seen = {}, {}
    local function collect(tbl)
        for key, entry in pairs(tbl) do
            local tries = UtilMod.Num(entry.tries, 0) or 0
            local lastQueryAt = UtilMod.Num(entry.lastQueryAt, 0) or 0
            if not seen[key] and tries >= ConstantsMod.Network.CandidateTries and lastQueryAt > 0 and
                now - lastQueryAt >= ConstantsMod.Network.CandidateRetryGap and
                (entry.rejectedUntil or 0) <= now then
                seen[key] = true
                expired[#expired + 1] = entry.whisperAddress or entry.address or entry.name
            end
        end
    end
    collect(candidates)
    collect(direct)
    collect(peers)
    for _, address in ipairs(expired) do Discovery.MarkOffline(address, "NO_REPLY") end
end

function Discovery.Maintain()
    if not MuberXDB then return end
    local peers, direct, candidates, offline, drivers = SanitizeTables()
    PruneTable(peers, ConstantsMod.Network.MaxPeers, ConstantsMod.Network.PeerTTL, "seenAt")
    PruneTable(direct, ConstantsMod.Network.MaxDirect, ConstantsMod.Network.PeerTTL, "seenAt")
    PruneTable(candidates, ConstantsMod.Network.MaxCandidates, ConstantsMod.Network.CandidateTTL, "suggestedAt")
    PruneTable(drivers, ConstantsMod.Network.MaxPeers, ConstantsMod.Network.PeerTTL, "seenAt")
    -- The TTL must outlive the longest block a record can carry: the
    -- escalated OfflineCooldownThird and the RejectedCooldown set
    -- when a candidate exhausted its tries.
    PruneTable(offline, ConstantsMod.Network.MaxCandidates, ConstantsMod.Network.OfflineCooldownThird + 60, "seenAt")
    -- Bounce counts older than the decay window no longer count toward a
    -- streak (MarkOffline also resets them independently), so prune them.
    PruneTable(BounceTable(), ConstantsMod.Network.MaxCandidates, ConstantsMod.Network.OfflineBounceDecay, "at")

    local now = Now()
    ExpireSilentCandidates(now)
    if now - lastMaintainAt >= 15 then
        lastMaintainAt = now
        local open = NS.Mod("Core.Mesh.Presence").IsEnabled()
        local interval = open and ConstantsMod.Network.MaintainOpenInterval or ConstantsMod.Network.MaintainClosedInterval
        if now - lastRoundAt >= interval then Discovery.WhisperRound(open and "full" or "core", false) end
    end
end

function Discovery.QueryKnown()
    return Discovery.WhisperRound("full", true)
end

-- Active listings, the same TTL rule Services.ListingsSorted uses:
-- the driver count the status bubble used to carry, counted here
-- directly so Discovery stays independent of the Services module.
-- Kept beside the discovery-known driver count above, which the
-- TTL of the seen-drivers table can leave behind the listings.
local function ActiveListingCount()
    local count, now = 0, Now()
    for _, listing in pairs((NS.State and NS.State.listings) or {}) do
        if now - (listing.seen or 0) <= ConstantsMod.ListingTTLFor(listing) then count = count + 1 end
    end
    return count
end

function Discovery.StatusText()
    local contacts = #Discovery.Contacts()
    local direct = #Discovery.DirectClients()
    local gossip = #Discovery.Candidates("GOSSIP")
    local helper = #Discovery.Candidates("HELPER") + #Discovery.Candidates("SEED")
    local offline = #Discovery.Offline()
    return string.format("%d whisper contacts, %d directly heard clients, %d drivers, %d gossip, %d helper/seed and %d cooling down; %d driver listing(s)",
        contacts, direct, #Discovery.Drivers(), gossip, helper, offline, ActiveListingCount())
end
