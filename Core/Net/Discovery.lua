-- Net.Discovery
-- Known-peer rounds, direct sender tracking, bounded gossip and offline back-off.
-- Only CHAT_MSG_ADDON's sender argument can create a directly heard peer.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local Discovery = NS.Module("Core.Net.Discovery", { "Core.Constants", "Core.Util", "Core.Database", "Core.Protocol", "Core.Net.Transport", "Core.Net.Presence" }, { "UI.MainFrame" })
NS.Net = NS.Net or {}
NS.Net.Discovery = Discovery
local UtilMod = NS.Mod("Core.Util")
local ProtocolMod = NS.Mod("Core.Protocol")
local TransportMod = NS.Mod("Core.Net.Transport")
local ConstantsMod = NS.Mod("Core.Constants")

local qHistory = {}
local gossipHistory = {}
local lastRoundAt = -1000
local lastMaintainAt = 0
local lastGossipAt = {}
local lastGossipReplyAt = {}
-- MUB-3 B3: when the last probe whisper was sent, and the streak of
-- not-found-shaped lines that matched no recent whisper while probes were
-- flowing. The streak trips the suspect flag (NS.State.notFoundSuspectUntil);
-- both reset when a line correlates or the flow window closes.
-- Sentinel: no probe sent yet, so no flow window is open (0 would be inside
-- the window for a client whose clock has not advanced far).
local lastProbeAt = -math.huge
local suspectStreak = 0
Discovery.suppressedNotFound = {}
local MAX_DISPLAY = 40
local SOURCE_RANK = { GOSSIP = 1, HELPER = 2, SEED = 3, WHO = 4, LEGACY = 5, UNKNOWN = 6 }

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
    MuberDB.network = MuberDB.network or {}
    local network = MuberDB.network
    network.peers = type(network.peers) == "table" and network.peers or {}
    network.direct = type(network.direct) == "table" and network.direct or {}
    network.candidates = type(network.candidates) == "table" and network.candidates or {}
    network.offline = type(network.offline) == "table" and network.offline or {}
    network.seenMages = type(network.seenMages) == "table" and network.seenMages or {}
    return network.peers, network.direct, network.candidates, network.offline, network.seenMages
end

-- MUB-3 B2: the bounce-count table, kept separate from the offline table so
-- the escalating cooldown survives the offline record expiring or being
-- cleaned. Entry shape: { n = consecutive bounces, at = last bounce time }.
local function BounceTable()
    MuberDB.network = MuberDB.network or {}
    local network = MuberDB.network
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
        if not at or now - at > ttl or at > now + 300 then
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
    -- MUB-3 B2: inbound traffic from the name ends the bounce streak.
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
    local peers, direct, candidates, offline, providers = NetworkTables()
    for _, tbl in ipairs({ peers, direct, candidates, offline, providers }) do RemoveSelfEntries(tbl) end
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
    for key, entry in pairs(providers) do
        if not CleanEntry(entry, key) then providers[key] = nil end
    end
    return peers, direct, candidates, offline, providers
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

function Discovery.RememberMage(sender, via, address)
    -- A D beacon from the event sender is the only way to become a portal provider.
    local display = CleanName(sender)
    local addr = UtilMod.Str(address or sender, 80)
    if not display or not addr or UtilMod.IsPlayerName(display) then return false end
    local _, _, _, _, providers = NetworkTables()
    local key, now = Key(display), Now()
    providers[key] = {
        name = display, displayName = display, key = key, canonicalKey = key,
        address = addr, whisperAddress = addr,
        seenAt = now, via = via or "CHANNEL",
    }
    Discovery.RememberDirect(display, addr, via or "CHANNEL", "D")
    PruneTable(providers, ConstantsMod.Network.MaxPeers, ConstantsMod.Network.PeerTTL, "seenAt")
    return true
end

function Discovery.ForgetProvider(sender)
    local display = CleanName(sender)
    if not display then return false end
    local _, _, _, _, providers = NetworkTables()
    providers[Key(display)] = nil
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
    -- WHO, gossip, helper and static seed entries are candidates only.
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

function Discovery.Providers()
    local _, _, _, _, providers = NetworkTables()
    local all, active, now = ListFromTable(providers, "PROVIDER"), {}, Now()
    for _, entry in ipairs(all) do
        local ttl = entry.via == "WHISPER" and ConstantsMod.WhisperListingTTL or ConstantsMod.ListingTTL
        if entry.seenAt and now - entry.seenAt <= ttl then active[#active + 1] = entry end
    end
    return active
end

-- MUB-4: one shared test for "this name is in an active offline cooldown":
-- the not-found back-off record (untilAt) or the rejection record
-- (rejectedUntil) still lies in the future. Readers: Discovery.Probe,
-- Discovery.WhisperRound and the beacon rider gate in Net.Beacons.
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

function Discovery.Count()
    return #Discovery.Contacts(), #Discovery.Candidates()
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

    local faction = UtilMod.Faction() == "Alliance" and "A" or "H"
    local fields = { "Q", ConstantsMod.ProtocolVersion, faction, UtilMod.RealmName() or "" }
    local ok = TransportMod.SendWhisper(record.address or record.whisperAddress or addr, fields, "query:" .. key)
    if ok then
        record.lastQueryAt = now
        record.tries = (record.tries or 0) + 1
        qHistory[#qHistory + 1] = now
        lastProbeAt = now -- MUB-3 B3: opens the flow window for the suspect streak.
        if NS.State then NS.State.querySent[key] = now end
    end
    return ok
end

-- MUB-3 B1: freshness gate on probe targets. A non-contact, non-direct
-- candidate is only probe-eligible while its latest suggestion is fresh:
-- WHO/LEGACY entries are snapshots or persisted saves that go stale fastest,
-- HELPER/SEED are volunteer lists, GOSSIP is added fresh already and gets the
-- generous bound. Trusted contacts and directly heard peers keep their
-- existing bounds and are never gated.
local function ProbeFreshLimit(source)
    if source == "HELPER" or source == "SEED" then return ConstantsMod.Network.ProbeFreshHelper end
    if source == "GOSSIP" then return ConstantsMod.Network.ProbeFreshGossip end
    return ConstantsMod.Network.ProbeFreshWHO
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
    local sourceOrder = scope == "core" and { "GOSSIP", "HELPER", "SEED" } or { "GOSSIP", "HELPER", "SEED", "WHO", "LEGACY" }
    for _, source in ipairs(sourceOrder) do
        for _, entry in ipairs(Discovery.Candidates(source)) do add(entry, "CANDIDATE") end
    end
    table.sort(list, function(a, b)
        local rank = { GOSSIP = 3, HELPER = 4, SEED = 5, WHO = 6, LEGACY = 7 }
        local ar = a.contact and 1 or (a.direct and 2 or (rank[a.source] or 8))
        local br = b.contact and 1 or (b.direct and 2 or (rank[b.source] or 8))
        if ar ~= br then return ar < br end
        if a.seenAt ~= b.seenAt then return a.seenAt > b.seenAt end
        return a.key < b.key
    end)
    return list
end

function Discovery.WhisperRound(scope, force)
    if not MuberDB or TransportMod.cantSend then return 0 end
    local now = Now()
    -- MUB-3 B3: while the suspect flag is armed, automatic rounds pause and
    -- send nothing; a forced scan (the player's own /muber scan) still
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
            -- MUB-3 B1: a suggestion that went stale is not a probe target
            -- anymore. This is the beta.9 storm defense: 49 WHO candidates,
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
                    -- MUB-1: a trusted peer that would be probed now but has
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
    -- sender of a valid MUBER packet. WHO/helper/seed/gossip suggestions never leak.
    local _, direct, _, offline = NetworkTables()
    local now, except, seen, entries = Now(), Key(exceptName), {}, {}
    for key, entry in pairs(direct) do
        local at = entry.seenAt or 0
        local blocked = offline[key]
        local offlineNow = blocked and ((blocked.untilAt or 0) > now or (blocked.rejectedUntil or 0) > now)
        if key ~= except and not offlineNow and at > 0 and now - at <= ConstantsMod.Network.GossipFresh and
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

function Discovery.GossipNamesForTest(exceptName)
    return GossipNames(exceptName)
end

function Discovery.SendGossip(target, force)
    local display = CleanName(target)
    if not display or UtilMod.IsPlayerName(display) then return false end
    local key, now = Key(display), Now()
    if not force and now - (lastGossipAt[key] or 0) < ConstantsMod.Network.GossipGap then return false end
    if CapLeft(gossipHistory, ConstantsMod.Network.GossipCap, ConstantsMod.Network.GossipCapWindow) <= 0 then return false end
    local names = GossipNames(display)
    if #names == 0 then return false end
    local fields = { "K", ConstantsMod.ProtocolVersion, UtilMod.Faction() == "Alliance" and "A" or "H" }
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
    local faction = UtilMod.Faction() == "Alliance" and "A" or "H"
    if fields[3] ~= faction then return 0 end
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
    NS.Mod("UI.MainFrame"):Refresh()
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
    -- MUB-3 B2: escalating back-off, mirrored from Wuber's OFFLINE_FOR /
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
    -- not continue appearing as a direct client, verified contact or provider.
    peers[key], direct[key], candidates[key] = nil, nil, nil
    local _, _, _, _, providers = NetworkTables()
    providers[key] = nil
    if NS.State then
        NS.State.offlineEvents = (NS.State.offlineEvents or 0) + 1
        if NS.State.presence then NS.State.presence[key] = nil end
        if NS.State.listings then NS.State.listings[key] = nil end
    end
    local ui = NS.Modules and NS.Modules["UI.MainFrame"]
    if ui and type(ui.Refresh) == "function" then pcall(ui.Refresh, ui) end
    return true
end

-- The server may wrap the missing name in ASCII quotes, in UTF-8 curly quotes
-- (U+2018/U+2019/U+201C/U+201D) or in none at all. Beta.9 field data showed
-- plain, prefix-matching lines that still failed correlation, so the extractor
-- must not depend on one quote style. Read the text between the known prefix
-- and suffix, then trim quote characters from both ends. Trimming matches
-- whole UTF-8 sequences, so apostrophes and dashes inside the name survive.
local NOT_FOUND_QUOTES = {
    "\226\128\152", -- U+2018 left single quote
    "\226\128\153", -- U+2019 right single quote
    "\226\128\156", -- U+201C left double quote
    "\226\128\157", -- U+201D right double quote
}

local function ExtractNotFoundName(message)
    local inner = message:match("[Nn]o player named (.-) is currently playing%.?")
    if not inner then return nil end
    local changed = true
    while changed do
        changed = false
        for _, quote in ipairs(NOT_FOUND_QUOTES) do
            if inner:sub(1, #quote) == quote then
                inner = inner:sub(#quote + 1)
                changed = true
            end
            if #inner >= #quote and inner:sub(-#quote) == quote then
                inner = inner:sub(1, #inner - #quote)
                changed = true
            end
        end
    end
    inner = inner:gsub("^['\"]+", ""):gsub("['\"]+$", "")
    if inner == "" then return nil end
    return inner
end

local function ExpectedNotFound(address)
    if type(ERR_CHAT_PLAYER_NOT_FOUND_S) ~= "string" then return nil end
    local ok, result = pcall(string.format, ERR_CHAT_PLAYER_NOT_FOUND_S, address)
    return ok and result or nil
end

function Discovery.MatchRecentNotFound(message)
    message = UtilMod.Str(message, 500)
    if not message or not TransportMod or type(TransportMod.recentWhispers) ~= "table" then return nil end
    local now = Now()
    local extracted = ExtractNotFoundName(message)
    local extractedKey = extracted and Key(extracted) or nil
    for key, attempt in pairs(TransportMod.recentWhispers) do
        if now - (attempt.at or 0) <= ConstantsMod.Network.WhisperNotFoundWindow then
            local expected = ExpectedNotFound(attempt.address)
            if (expected and message == expected) or (extractedKey and extractedKey == key) then
                return key, attempt
            end
        end
    end
    return nil
end

-- Chat-frame filters can run before or after this addon's CHAT_MSG_SYSTEM handler.
-- Keep a short exact-message receipt so both event orders can hide the same line.
function Discovery.ShouldSuppressNotFoundMessage(message)
    message = UtilMod.Str(message, 500)
    if not message then return false end
    local now = Now()
    local expiresAt = Discovery.suppressedNotFound[message]
    if expiresAt and expiresAt >= now then return true end
    local key = Discovery.MatchRecentNotFound(message)
    return key ~= nil
end

-- MUB-1 diagnostics (beta.9): the beta.8 playtest read 0 on both secret
-- counters while the visible not-found lines kept arriving, so the parked
-- "secret value" premise is unconfirmed in the field and the reactive path is
-- dead for a reason not yet identified. Record what CHAT_MSG_SYSTEM actually
-- delivers: a count of every line plus a ring buffer with each line's
-- issecretvalue verdict and, when plain, a short excerpt. Never store a secret
-- value itself (secret-values rule): only the verdict is kept.
local SYSTEM_LINE_LOG_MAX = 12

local function RecordSystemLine(message, verdict)
    local log = NS.State and NS.State.systemLineLog
    if type(log) ~= "table" then
        log = {}
        if NS.State then NS.State.systemLineLog = log end
    end
    local line = { at = Now(), verdict = verdict }
    if verdict == "secret" then
        line.text = "<secret>"
    elseif verdict == "plain" then
        line.text = UtilMod.Str(message, 60) or "<non-string>"
    else
        line.text = "<secret-check-failed>"
    end
    log[#log + 1] = line
    while #log > SYSTEM_LINE_LOG_MAX do table.remove(log, 1) end
end

function Discovery.OnSystemMessage(message)
    -- The client can deliver chat lines as secret values (combat/taint rules);
    -- string matching and tostring would error on those. Count them instead so
    -- a playtest can tell whether a leaked not-found line arrived unreadable.
    local verdict = "unknown"
    if type(issecretvalue) == "function" then
        local ok, secret = pcall(issecretvalue, message)
        if ok then verdict = secret == true and "secret" or "plain" end
    else
        verdict = "plain"
    end
    if NS.State then
        NS.State.systemMessagesSeen = (NS.State.systemMessagesSeen or 0) + 1
        RecordSystemLine(message, verdict)
    end
    if verdict == "secret" then
        if NS.State then NS.State.secretSystemMessages = (NS.State.secretSystemMessages or 0) + 1 end
        -- MUB-1 diagnostics (beta.6): a secret system line right after a
        -- Muber whisper is a suspected (unreadable) not-found response.
        -- Blizzard's filter wrapper skips callbacks on secret arguments
        -- (canaccessvalue gate, ChatFrameFilters.lua ApplyFilter), so such
        -- a line can never be hidden addon-side and MarkOffline never runs
        -- for the peer, which then keeps being re-probed. Correlate
        -- against the whisper window so /muber debug can tell suspected
        -- not-found responses apart from unrelated secret lines.
        if NS.State and TransportMod and type(TransportMod.recentWhispers) == "table" then
            local now = Now()
            for _, attempt in pairs(TransportMod.recentWhispers) do
                if now - (attempt.at or 0) <= ConstantsMod.Network.WhisperNotFoundWindow then
                    NS.State.secretNotFoundSuspected = (NS.State.secretNotFoundSuspected or 0) + 1
                    break
                end
            end
        end
        return false
    end
    message = UtilMod.Str(message, 500)
    if not message then return false end
    local key, attempt = Discovery.MatchRecentNotFound(message)
    if not key or not attempt then
        -- MUB-1 diagnostics (beta.9): a not-found-shaped line that matched no
        -- recent whisper means the wording or the whisper window differs from
        -- what MatchRecentNotFound expects, or the line had no probe behind it.
        -- Beta.10 splits that failure so one playtest pins the cause: the
        -- extractor could not read a name (wording or quote characters we do
        -- not know), the whisper table held no entry for the name at all, or
        -- the entry went stale (older than the window). A fresh entry for the
        -- name cannot reach here: MatchRecentNotFound would have matched it.
        if NS.State and message:find("[Nn]o player named") then
            NS.State.notFoundPatternUnmatched = (NS.State.notFoundPatternUnmatched or 0) + 1
            local extracted = ExtractNotFoundName(message)
            if not extracted then
                NS.State.notFoundExtractFailed = (NS.State.notFoundExtractFailed or 0) + 1
            elseif TransportMod and type(TransportMod.recentWhispers) == "table" then
                local entry = TransportMod.recentWhispers[Key(extracted)]
                if not entry then
                    NS.State.notFoundWhisperMissing = (NS.State.notFoundWhisperMissing or 0) + 1
                elseif Now() - (entry.at or 0) > ConstantsMod.Network.WhisperNotFoundWindow then
                    NS.State.notFoundWhisperStale = (NS.State.notFoundWhisperStale or 0) + 1
                end
            end
            -- MUB-3 B3: runtime calibration of the correlation. A
            -- not-found-shaped line that matches no recent whisper while
            -- probes are flowing means the correlation is broken: this is
            -- the beta.5-beta.9 failure mode, where every defense died
            -- silently. Count the streak; tripping it pauses automatic
            -- rounds, warns the player and leaves the state observable.
            -- A line with no probe behind it (the player's own whisper)
            -- resets the streak: it is user-caused and says nothing about
            -- the mechanism.
            local now = Now()
            if now - lastProbeAt <= ConstantsMod.Network.ProbeFlowWindow then
                suspectStreak = suspectStreak + 1
                if NS.State then NS.State.notFoundSuspectStreak = suspectStreak end
                if suspectStreak >= ConstantsMod.Network.NotFoundSuspectStreak then
                    suspectStreak = 0
                    if NS.State then
                        NS.State.notFoundSuspectStreak = 0
                        NS.State.notFoundSuspectUntil = now + ConstantsMod.Network.NotFoundSuspectPause
                    end
                    UtilMod.Print("Not-found correlation looks suspect: " ..
                        ConstantsMod.Network.NotFoundSuspectStreak ..
                        " unmatched not-found lines in a row while probing. " ..
                        "Automatic portal scans pause for " ..
                        ConstantsMod.Network.NotFoundSuspectPause ..
                        " seconds; run /muber debug for details.")
                end
            elseif suspectStreak ~= 0 then
                suspectStreak = 0
                if NS.State then NS.State.notFoundSuspectStreak = 0 end
            end
        end
        return false
    end

    local now = Now()
    -- MUB-3 B3: a correlated line means the mechanism works; clear the streak.
    if suspectStreak ~= 0 then
        suspectStreak = 0
        if NS.State then NS.State.notFoundSuspectStreak = 0 end
    end
    Discovery.suppressedNotFound[message] = now + 10
    for line, expiry in pairs(Discovery.suppressedNotFound) do
        if expiry < now then Discovery.suppressedNotFound[line] = nil end
    end
    Discovery.MarkOffline(attempt.address, "NOT_FOUND")
    TransportMod.recentWhispers[key] = nil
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
    if not MuberDB then return end
    local peers, direct, candidates, offline, providers = SanitizeTables()
    PruneTable(peers, ConstantsMod.Network.MaxPeers, ConstantsMod.Network.PeerTTL, "seenAt")
    PruneTable(direct, ConstantsMod.Network.MaxDirect, ConstantsMod.Network.PeerTTL, "seenAt")
    PruneTable(candidates, ConstantsMod.Network.MaxCandidates, ConstantsMod.Network.CandidateTTL, "suggestedAt")
    PruneTable(providers, ConstantsMod.Network.MaxPeers, ConstantsMod.Network.PeerTTL, "seenAt")
    -- The TTL must outlive the longest block a record can carry: the
    -- escalated OfflineCooldownThird (MUB-3 B2) and the RejectedCooldown set
    -- when a candidate exhausted its tries.
    PruneTable(offline, ConstantsMod.Network.MaxCandidates, ConstantsMod.Network.OfflineCooldownThird + 60, "seenAt")
    -- Bounce counts older than the decay window no longer count toward a
    -- streak (MarkOffline also resets them independently), so prune them.
    PruneTable(BounceTable(), ConstantsMod.Network.MaxCandidates, ConstantsMod.Network.OfflineBounceDecay, "at")

    local now = Now()
    ExpireSilentCandidates(now)
    if now - lastMaintainAt >= 15 then
        lastMaintainAt = now
        local open = NS.Mod("Core.Net.Presence").IsEnabled()
        local interval = open and 60 or 300
        if now - lastRoundAt >= interval then Discovery.WhisperRound(open and "full" or "core", false) end
    end
end

function Discovery.QueryKnown()
    return Discovery.WhisperRound("full", true)
end

function Discovery.StatusText()
    local contacts = #Discovery.Contacts()
    local direct = #Discovery.DirectClients()
    local who = #Discovery.Candidates("WHO")
    local gossip = #Discovery.Candidates("GOSSIP")
    local helper = #Discovery.Candidates("HELPER") + #Discovery.Candidates("SEED")
    local offline = #Discovery.Offline()
    return string.format("%d whisper contacts, %d directly heard clients, %d providers, %d WHO, %d gossip, %d helper/seed and %d cooling down",
        contacts, direct, #Discovery.Providers(), who, gossip, helper, offline)
end
