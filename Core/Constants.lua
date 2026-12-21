-- Muber constants and static data.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local Constants = NS.Module("Core.Constants", {})
NS.Constants = Constants

NS.Name = ADDON_NAME or "Muber"
NS.Version = "0.14.0-beta.3"
NS.ProtocolVersion = "1"
NS.AddonMessagePrefix = "MUBER" -- Intentionally distinct from Wuber's WUBER prefix.
NS.InterfaceVersion = 16001
NS.NetworkChannel = "MuberNet" -- Muber's own hidden channel; independent from WuberNet.
NS.ListingTTL = 150
NS.WhisperListingTTL = 660
NS.HeartbeatSeconds = 60
NS.BeaconJitterSeconds = 10
NS.ScanReplyCooldown = 15
NS.RequestLimit = 25
NS.MaxVisibleRequests = 5
NS.MaxAddonMessageLength = 250
NS.NoteMaxChars = 64 -- MUB-36: the driver note's text cap (also the wire field cap).
NS.Network = {
    DriverTTL = 150,
    WhisperDriverTTL = 660,
    RiderKeep = 330,
    QueryQuiet = 15,
    QueryRoundMax = 8,
    QueryRoundStep = 1,
    QueryCap = 16,
    QueryCapWindow = 70,
    QueryGap = 45,
    ContactGap = 600,
    ChannelFresh = 90,
    OfflineCooldown = 300,
    RejectedCooldown = 1800,
    -- MUB-3 B2: escalating not-found back-off. The first bounce cools down
    -- for OfflineCooldown, a second consecutive bounce for
    -- OfflineCooldownSecond and a third or later for OfflineCooldownThird.
    -- Any inbound traffic from the name resets the bounce count. Mirrors
    -- Wuber's OFFLINE_FOR / OFFLINE_FOUNDER / OFFLINE_AGAIN.
    OfflineCooldownSecond = 1800,
    OfflineCooldownThird = 3600,
    -- A bounce record older than this no longer counts as part of a streak
    -- (it is pruned), so a name silent for a full day starts over at the
    -- flat cooldown.
    OfflineBounceDecay = 24 * 60 * 60,
    -- MUB-3 B1: freshness gate on probe targets. A candidate is only
    -- probe-eligible while its most recent suggestion (seenAt) is within
    -- this age. LEGACY entries are persisted saves that go stale fastest;
    -- HELPER/SEED are volunteer lists; GOSSIP is already freshness-gated
    -- when it is added, so it gets the generous bound.
    ProbeFreshLegacy = 30 * 60,
    ProbeFreshHelper = 2 * 60 * 60,
    ProbeFreshGossip = 2 * 60 * 60,
    -- MUB-3 B3: runtime calibration of the not-found correlation. When a
    -- not-found-shaped line keeps arriving that matches no recent whisper
    -- while Muber is actively probing, the correlation is flagged suspect:
    -- probe rounds pause for NotFoundSuspectPause and a warning prints.
    -- NotFoundSuspectStreak is the consecutive unmatched-line count that
    -- trips the flag; ProbeFlowWindow is how recent a probe must be for its
    -- not-found to count toward the streak (user-caused lines do not).
    NotFoundSuspectStreak = 3,
    NotFoundSuspectPause = 300,
    ProbeFlowWindow = 120,
    -- A trusted peer that never answers gets at most this many probes per
    -- silent episode before Discovery marks it offline (reason SILENT).
    -- On Forever the not-found line can arrive as an unreadable secret value,
    -- so the reactive not-found back-off never runs for such peers.
    SilentProbeLimit = 1,
    CandidateTries = 2,
    CandidateRetryGap = 300,
    CandidateTTL = 14 * 24 * 60 * 60,
    GossipFresh = 1800,
    -- MUB-5: a contact gets a goodbye whisper only when it whispered us within
    -- this many seconds. 1800 s matches GossipFresh, the existing "heard
    -- recently" bound; it covers three ContactGap (600 s) probe cycles.
    GoodbyeFresh = 1800,
    GossipGap = 600,
    GossipNames = 8,
    GossipCap = 6,
    GossipCapWindow = 60,
    MaxPeers = 30,
    PeerTTL = 14 * 24 * 60 * 60,
    MaxCandidates = 60,
    MaxDirect = 60,
    -- How long a sent whisper stays correlatable with its not-found response:
    -- 60s so a slow response or a busy chat pipeline cannot expire the entry
    -- before the line lands. MUB-1's root cause was a clock mismatch:
    -- Transport stamped whisper attempts with GetTime() (seconds since boot)
    -- while Discovery correlated with time() (Unix epoch), ~1.8e9 apart, so
    -- every comparison read stale no matter the window; the stamp is now on
    -- the epoch clock, so correlation works at any delay inside the window.
    -- The stale counter keeps counting anything later; if in-game data shows
    -- a real tail past 60s, widen it from measurement, not from a guess.
    WhisperNotFoundWindow = 60,
    -- Cap on the correlatable whisper table. Query pacing keeps normal traffic
    -- far under this, but the cap must never evict an entry whose response has
    -- not arrived yet.
    WhisperRecentCap = 60,
    WhisperRoundGap = 60,
    HelperSeedLimit = 40,
    -- MUB-22: outdated-addon version exchange. A version broadcast is
    -- throttled to one per VersionSendThrottle seconds; a heard newer peer
    -- is remembered for VersionRememberFor; jittered replies land between
    -- VersionReplyMin and VersionReplyMax seconds after the hearing; the
    -- login scan runs VersionLoginDelay seconds after PLAYER_LOGIN.
    VersionSendThrottle = 10,
    VersionRememberFor = 3 * 24 * 60 * 60,
    VersionReplyMin = 1,
    VersionReplyMax = 5,
    VersionLoginDelay = 8,
}

-- icon is UI-only art (a city portal icon per destination); the wire protocol
-- never reads it, so adding it is safe for the codec.
NS.Portals = {
    { code = "SW",  name = "Stormwind",      spellID = 10059, faction = "Alliance", icon = "Interface\\Icons\\spell_arcane_portalstormwind" },
    { code = "IF",  name = "Ironforge",      spellID = 11416, faction = "Alliance", icon = "Interface\\Icons\\spell_arcane_portalironforge" },
    { code = "DN",  name = "Darnassus",      spellID = 11419, faction = "Alliance", icon = "Interface\\Icons\\spell_arcane_portaldarnassus" },
    { code = "ORG", name = "Orgrimmar",      spellID = 11417, faction = "Horde", icon = "Interface\\Icons\\spell_arcane_portalorgrimmar" },
    { code = "UC",  name = "Undercity",      spellID = 11418, faction = "Horde", icon = "Interface\\Icons\\spell_arcane_portalundercity" },
    { code = "TB",  name = "Thunder Bluff", spellID = 11420, faction = "Horde", icon = "Interface\\Icons\\spell_arcane_portalthunderbluff" },
}

-- Minimap button art: 32x32 minimap atlas elements, one per faction.
NS.MinimapIcons = {
    Alliance = "mageportalalliance",
    Horde = "mageportalhorde",
}

-- Minimap button layout. Angle follows the LibDBIcon-1.0 convention: degrees,
-- 0 = east, 90 = up (y-up frame space). Radius is the extra distance beyond
-- the minimap frame edge the button center sits at.
NS.MinimapLayout = {
    Radius = 5,
    DefaultAngle = 225, -- bottom-left (MUB-19: beta.4 feedback, off the cluster)
    IconSize = 22,        -- MUB-13: enlarged from the FDJ 20px recipe so the
                          -- glyph reads bigger inside the ring (beta.8
                          -- playtest); the background disc stays 20px
    PressedIconSize = 20, -- MUB-13: LibDBIcon-style press shrink while held,
                          -- same 2px step as the FDJ recipe
}

-- Main window tab icons (MUB-7). Find and Network are texture paths; My
-- Portals uses the faction portal atlases, the only verified mage-portal
-- art, resolved per faction in UI/MainFrame. Both texture icons were
-- verified to render in-game on 2026-12-19.
NS.TabIcons = {
    Find = { Texture = "Interface\\Icons\\INV_Misc_Map_01" },
    Network = { Texture = "Interface\\Icons\\INV_Misc_Gear_01" },
    MyPortals = { Atlas = true }, -- per-faction atlas from MinimapIcons
    Stats = { Texture = "Interface\\Icons\\INV_Misc_Note_01" }, -- note, MUB-38
}

-- Refreshment icons (MUB-34): the highest-level conjured food and drink a
-- mage can offer. Food is the cinnamon roll (conjured treat, item 22895,
-- requires 55); drink is inv_drink_18 (FileDataID 132805, revised 2026-12-21
-- on the beta.3 playtest from the INV_Drink_15 teacup 132802). Both texture
-- paths were verified present in the Forever interface files; UI-only art, the
-- wire never reads them.
NS.RefreshmentIcons = {
    Food = "Interface\\Icons\\INV_Misc_Food_73CinnamonRoll",
    Drink = "Interface\\Icons\\inv_drink_18",
}

-- MUB-37: the coin icon in front of the My Portals Default price row
-- (user pick 2026-12-21, FileDataID 133785). Verified present in the Forever
-- interface files; UI-only art, the wire never reads it.
NS.CoinIcon = "Interface\\Icons\\Inv_misc_coin_02"

-- MUB-35: the star used by the Find-tab rate-driver row. The pick is
-- Spell_priest_divinestar_holy (FileDataID 608954), revised 2026-12-21 on the
-- beta.3 playtest from Spell_Nature_StarFall 136096; verified present in the
-- Forever interface files. The same glyph is drawn for all five rating
-- buttons. UI-only art, the wire never reads it.
NS.StarIcon = "Interface\\Icons\\Spell_priest_divinestar_holy"

NS.PortalByCode = {}
NS.PortalByName = {}
for _, portal in ipairs(NS.Portals) do
    NS.PortalByCode[portal.code] = portal
    NS.PortalByName[string.lower(portal.name)] = portal
end

NS.Defaults = {
    schemaVersion = 16,
    online = false,
    free = false,
    defaultPrice = 1,
    prices = {},
    -- MUB-36: the single global driver note (schema 16). One free-form line
    -- (max NS.NoteMaxChars) that rides the D beacon's field 11 and shows in
    -- the Find tab for the selected listing. Empty means "no note". Added
    -- with a schemaVersion bump because it is a new root key.
    note = "",
    -- MUB-34: the refreshment offer switches and prices (schema 15). The
    -- boolean is the offer switch; the string is the price when offered
    -- ("0" = free, "" = never priced; the check handler normalizes "" to
    -- "0" so the wire always carries a price when the offer stands).
    -- Unchecking keeps the price string; rechecking restores it. Added with
    -- a schemaVersion bump because they are new root keys.
    offerFood = false,
    offerDrink = false,
    foodPrice = "",
    drinkPrice = "",
    -- MUB-12: the last price the player set per portal, so a reset (or a
    -- new session) can offer it back with one click. Recorded by
    -- Services.SetPrice on the portal path only; preserved by ResetPrice.
    -- Added without a schemaVersion bump: the version is informational and
    -- Database.Initialize's EnsureTable is idempotent for old saves.
    lastPrices = {},
    destinations = {},
    incoming = {},
    outgoing = {},
    earnings = 0,
    -- MUB-33: lifetime stats counters (schema 14). The provider side tracks
    -- accepted bookings and confirmed earnings; the rider side tracks
    -- requests, acceptances and spend. Per-city rows are created on first
    -- use by Services.BumpStats and sanitized by Database.Initialize; the
    -- Stats tab reads them. reviews/refreshments counters are fed by
    -- MUB-34/MUB-35.
    stats = {
        provider = {
            portals = 0,          -- accepted incoming bookings
            gold = 0,             -- confirmed earnings (MUB-32 payment watch)
            reviewsReceived = 0,  -- count of star reviews received
            reviewPoints = 0,     -- sum of the star ratings behind the count
            refreshments = 0,     -- bookings that carried food/drink (MUB-34)
            perCity = {},         -- { [code] = { portals, gold } }
        },
        rider = {
            requests = 0,         -- outgoing portal requests sent
            accepted = 0,         -- requests that reached Accepted
            gold = 0,             -- confirmed spend (MUB-32 payment watch)
            refreshmentsRequested = 0,
            perCity = {},         -- { [code] = { requests, accepted, gold } }
        },
    },
    -- Minimap button position: a per-character angle in degrees around the
    -- minimap edge (LibDBIcon-1.0 convention).
    minimap = {
        minimapPos = NS.MinimapLayout.DefaultAngle,
    },
    -- MUB-22: per-peer memory for the outdated-addon warning: peers heard
    -- running a newer version, as { [peerKey] = { version, at } } with `at`
    -- on the epoch clock. Core.Net.VersionCheck prunes and refreshes it on
    -- every Initialize and login scan; Database.Initialize drops corrupt
    -- records. Added with a schemaVersion bump because it is a new root key.
    versionNotified = {},
    network = {
        enabled = true,     -- Network presence is independent of portal-service availability.
        peers = {},       -- Direct Muber whisper contacts, saved between sessions.
        direct = {},      -- Muber clients heard directly on MuberNet or by whisper.
        candidates = {},  -- Gossip, helper and static seed suggestions; never trusted.
        offline = {},     -- Temporary not-found back-off; not a trust state.
        bounces = {},     -- MUB-3 B2: consecutive not-found bounce counts per name key.
        seenMages = {},   -- Directly heard portal providers, not unverified candidates.
    },
}


-- Public module data for dependency-declared consumers.
Constants.Version = NS.Version
Constants.ProtocolVersion = NS.ProtocolVersion
Constants.AddonMessagePrefix = NS.AddonMessagePrefix
Constants.InterfaceVersion = NS.InterfaceVersion
Constants.NetworkChannel = NS.NetworkChannel
Constants.ListingTTL = NS.ListingTTL
Constants.WhisperListingTTL = NS.WhisperListingTTL
Constants.HeartbeatSeconds = NS.HeartbeatSeconds
Constants.BeaconJitterSeconds = NS.BeaconJitterSeconds
Constants.ScanReplyCooldown = NS.ScanReplyCooldown
Constants.RequestLimit = NS.RequestLimit
Constants.MaxVisibleRequests = NS.MaxVisibleRequests
Constants.MaxAddonMessageLength = NS.MaxAddonMessageLength
Constants.NoteMaxChars = NS.NoteMaxChars
Constants.Network = NS.Network
Constants.Portals = NS.Portals
Constants.PortalByCode = NS.PortalByCode
Constants.PortalByName = NS.PortalByName
Constants.MinimapIcons = NS.MinimapIcons
Constants.MinimapLayout = NS.MinimapLayout
Constants.TabIcons = NS.TabIcons
Constants.Defaults = NS.Defaults
Constants.RefreshmentIcons = NS.RefreshmentIcons
Constants.StarIcon = NS.StarIcon
Constants.CoinIcon = NS.CoinIcon
