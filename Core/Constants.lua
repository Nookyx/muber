-- MuberX constants and static data.
local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

local Constants = NS.Module("Core.Constants", {})
NS.Constants = Constants

NS.Version = "0.24.0-beta.1"
NS.ProtocolVersion = "4" -- wire field-layout gate; Inbox drops version mismatches.
NS.AddonMessagePrefix = "MUBERX" -- Intentionally distinct from Wuber's WUBER prefix.
NS.NetworkChannel = "MuberXMesh" -- MuberX's own hidden channel; independent from WuberNet.
NS.ListingTTL = 150
NS.WhisperListingTTL = 660
NS.HeartbeatSeconds = 60
NS.BeaconJitterSeconds = 10
NS.RequestLimit = 50 -- history cap for terminal incoming records and outgoing history
NS.LiveIncomingLimit = 100 -- safety valve for the live incoming open queue (New, Accepted, unrated Completed)
NS.RequestTTL = 300 -- unanswered New/Pending requests age out this long after creation; Accepted rides never expire on it
NS.RuneHoldSeconds = 90 -- a request arriving while the rune guard is paused at zero is held this long before it auto-declines; restocking inside the window keeps it acceptable
NS.MaxAddonMessageLength = 250
NS.NoteMaxChars = 48 -- the driver note's text cap (input box and SanitizeNote).
-- Decline reasons for the N packet, in menu order: the driver picks a
-- code, the rider sees the display text. Other is the fallback for a
-- missing or invalid code.
NS.DeclineReasons = {
    { code = "Busy", display = "Busy" },
    { code = "Wrong zone", display = "Wrong zone" },
    { code = "No runes", display = "No runes" },
    { code = "Changed mind", display = "Changed mind" },
    { code = "Other", display = "Driver declined" },
}
NS.ZoneMaxChars = 48 -- zone name cap; a longer zone truncates to this and never errors.
NS.PriceMaxGold = 9.99 -- highest gold price; portals run single-digit gold or sub-gold cents.
NS.Network = {
    RiderKeep = 330,
    QueryQuiet = 15,
    QueryRoundMax = 8,
    QueryCap = 16,
    QueryCapWindow = 70,
    QueryGap = 45,
    ContactGap = 600,
    ChannelFresh = 90,
    -- The Beacons ChannelFlag freshness window: other-channel traffic
    -- seen within twice ChannelFresh still counts as active, because
    -- a beacon may ride a query answered on an older heartbeat.
    ChannelFlagFresh = 180,
    -- Discovery.Maintain's whisper-round cadence while presence is
    -- open versus closed (instance pause or disconnected).
    MaintainOpenInterval = 60,
    MaintainClosedInterval = 300,
    -- PruneTable drops a record stamped in the future beyond this
    -- tolerance (clock skew between the boot and epoch clocks).
    FutureTolerance = 300,
    -- Beacons purges per-rider query cooldowns older than this.
    QueryCooldownPurge = 3600,
    OfflineCooldown = 300,
    RejectedCooldown = 1800,
    -- Escalating not-found back-off. The first bounce cools down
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
    -- Freshness gate on probe targets. A candidate is only
    -- probe-eligible while its most recent suggestion (seenAt) is within
    -- this age. LEGACY entries are persisted saves that go stale fastest;
    -- HELPER/SEED are volunteer lists; GOSSIP is already freshness-gated
    -- when it is added, so it gets the generous bound.
    ProbeFreshLegacy = 30 * 60,
    -- ProbeFreshHelper and ProbeFreshGossip are deliberately equal
    -- today; they are tuned independently (volunteer list versus
    -- gossip freshness) and may drift apart.
    ProbeFreshHelper = 2 * 60 * 60,
    ProbeFreshGossip = 2 * 60 * 60,
    -- Runtime calibration of the not-found correlation. When a
    -- not-found-shaped line keeps arriving that matches no recent whisper
    -- while MuberX is actively probing, the correlation is flagged suspect:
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
    -- CandidateTTL and PeerTTL are deliberately equal today; a
    -- candidate and a verified peer age out on different events
    -- and may be tuned apart.
    CandidateTTL = 14 * 24 * 60 * 60,
    GossipFresh = 1800,
    -- A contact gets a goodbye whisper only when it whispered us within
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
    -- before the line lands. The original root cause was a clock mismatch:
    -- Transport stamped whisper attempts with GetTime() (seconds since boot)
    -- while Discovery correlated with time() (Unix epoch), ~1.8e9 apart, so
    -- every comparison read stale no matter the window; the stamp is now on
    -- the epoch clock, so correlation works at any delay inside the window.
    -- The stale counter keeps counting anything later; if in-game data shows
    -- a real tail past 60s, widen it from measurement, not from a guess.
    WhisperNotFoundWindow = 60,
    -- How long after an invite attempt a "Cannot find player" system
    -- line stays correlatable with that attempt. The invite API
    -- returns no failure signal on this client, so the line is the
    -- only offline-rider signal; it lands within a second in field
    -- data, and a wide window risks matching an unrelated line.
    InviteFailureWindow = 10,
    -- Cap on the correlatable whisper table. Query pacing keeps normal traffic
    -- far under this, but the cap must never evict an entry whose response has
    -- not arrived yet.
    WhisperRecentCap = 60,
    WhisperRoundGap = 60,
    HelperSeedLimit = 40,
    -- Outdated-addon version exchange. A version broadcast is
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

-- Minimap button layout. Angle follows the LibDBIcon-1.0 convention: degrees,
-- 0 = east, 90 = up (y-up frame space). Radius is the extra distance beyond
-- the minimap frame edge the button center sits at.
NS.MinimapLayout = {
    Radius = 5,
    DefaultAngle = 225, -- bottom-left, off the minimap cluster
    IconSize = 20,        -- the FDJ recipe size; the background disc
                          -- stays 20px, so the icon fills it exactly
    PressedIconSize = 18, -- LibDBIcon-style press shrink while held, same 2px
                          -- step as the FDJ recipe
    -- Response badge centered on the button: a clock while a
    -- request waits, a checkmark while a ride is accepted. Both
    -- atlases have transparent backgrounds and draw at their badge
    -- size, never at their natural size; the pending clock uses
    -- neutral grey art so the amber tint reads amber.
    BadgeSize = 14,
    AcceptedBadgeSize = 20,
    -- Optical offset for the checkmark: the atlas reads right of
    -- center at its mathematical center, so the accepted badge
    -- anchors 2px left. The pending clock stays centered.
    AcceptedBadgeXOffset = -2,
    PendingAtlas = "perks-clock",
    AcceptedAtlas = "checkmark-minimal",
}

-- The favorite-driver icon: the chocolate box (FileDataID 135450), used for
-- the Favorites tab and the per-row favorite toggle on the Request a Ride tab.
-- Verified present in the Forever interface files; UI-only art, the wire
-- never reads it and favorites never leave the local save.
NS.FavoriteIcon = "Interface\\Icons\\INV_ValentinesBoxOfChocolates02"

-- The remove icon on the Favorites tab rows: the shared UI-tools
-- close X, a white 20x20 cell on a transparent ground, drawn at its
-- natural size. UI-only art; the wire never reads it and removing a
-- favorite is a local-save write.
NS.RemoveAtlas = "uitools-icon-close"

-- The bundled portal art, shared by the addon list (the TOC's
-- IconTexture), the header icon, the Offer Rides tab icon and the
-- minimap button.
NS.HeaderIcon = "Interface\\AddOns\\MuberX\\Media\\MuberXPortal.tga"

-- Main window tab icons, all texture paths. Offer Rides uses the bundled
-- portal art, the same file as the header icon.
NS.TabIcons = {
    requestRide = { Texture = "Interface\\Icons\\INV_Misc_Map_01" },
    settings = { Texture = "Interface\\Icons\\INV_Misc_Gear_01" },
    offerRides = { Texture = NS.HeaderIcon },
    statistics = { Texture = "Interface\\Icons\\INV_Misc_Note_01" }, -- note
    favorites = { Texture = NS.FavoriteIcon }, -- chocolate box
}

-- Muber Eats icons: the highest-level conjured food and water a mage can
-- offer. Food is the cinnamon roll (conjured treat, item 22895, requires 55);
-- water is inv_drink_18 (FileDataID 132805). Both texture paths were verified
-- present in the Forever interface files; UI-only art, the wire never reads
-- them.
NS.MuberXEatsIcons = {
    Food = "Interface\\Icons\\INV_Misc_Food_73CinnamonRoll",
    Water = "Interface\\Icons\\inv_drink_18",
}

-- The coin icon in front of the Offer Rides Default price row (FileDataID
-- 133785). Verified present in the Forever interface files; UI-only art, the
-- wire never reads it.
NS.CoinIcon = "Interface\\Icons\\Inv_misc_coin_02"

-- The coin_01 sibling (FileDataID 133784), fronting the Statistics
-- average-gold-per-ride rows so it reads as a different coin from
-- the gold earned and gold spent rows. Verified present in the
-- Forever interface files; UI-only art, the wire never reads it.
NS.Coin01Icon = "Interface\\Icons\\inv_misc_coin_01"

-- The driver note row's icon, fronting the note label (FileDataID 134330).
-- Verified present in the Forever interface files; UI-only art, the wire
-- never reads it.
NS.NoteIcon = "Interface\\Icons\\inv_misc_note_04"

-- The sealed-letter icon fronting the rider request rows in Statistics
-- (FileDataID 133457). A sent envelope reads as a request, unlike the
-- note sheet used for the driver note row. Verified present in the
-- Forever interface files; UI-only art, the wire never reads it.
NS.RequestIcon = "Interface\\Icons\\inv_letter_01"

-- The note icon fronting the rider acceptance-rate row in Statistics
-- (FileDataID 134327). Verified present in the Forever interface
-- files; UI-only art, the wire never reads it.
NS.Note01Icon = "Interface\\Icons\\inv_misc_note_01"

-- The Rune of Portals item id, counted in the Offer Rides header for drivers
-- that carry the consumable. The header reads the count and the item's own
-- icon at runtime (C_Item.GetItemCount / C_Item.GetItemInfoInstant), so no
-- icon path is hardcoded here; the id is the only stable piece. UI-only, the
-- wire never reads it.
NS.RuneOfPortalsId = 17032

-- The rating star: the Auction House favorite pair on sheet 3046538
-- (interface/auctionframe/auctionhouse.blp), the same cells the AH
-- draws at 20x18 and 13x12. The lit cell is a filled gold star and
-- the off cell a grey outline, so ratings read lit/unlit without a
-- vertex dim. UI-only art, the wire never reads it.
NS.StarAtlasLit = "auctionhouse-icon-favorite"
NS.StarAtlasUnlit = "auctionhouse-icon-favorite-off"

-- The presence freshness window in seconds for UI state queries: a presence
-- entry older than this reads as offline. Matches the sweep window in
-- Core.Mesh.Presence, which prunes on the same figure.
NS.PresenceTTL = 15 * 60

-- The presence state circles: the Blizzard friends-status atlases the Find
-- tab's status line uses; the Favorites rows draw the same pair so both
-- lists read online/offline the same way. The offline circle is the red DND
-- state, not the grey away state: an offline driver reads as an alert, the
-- same way the offline text reads red. UI-only art, the wire never reads it.
NS.PresenceDots = {
    Online = "friends-status-online",
    Offline = "friends-status-busy",
    -- The instance pause shows the yellow away dot, never the red busy
    -- one: the pause is a waiting state that resumes on leaving the
    -- instance, not a failure.
    Paused = "friends-status-away",
}


-- The selection gold (#ffd100): the table headers, the selection borders and
-- the tab underline all carry it, and every gold amount in the UI renders in
-- it. GoldColor is the RGB triple for SetTextColor; GoldCode is the same
-- color as an inline text prefix. UI-only; the wire never reads it.
NS.GoldColor = { 1, 0.82, 0 }
NS.GoldCode = "|cffffd100"

NS.PortalByCode = {}
NS.PortalByName = {}
for _, portal in ipairs(NS.Portals) do
    NS.PortalByCode[portal.code] = portal
    NS.PortalByName[string.lower(portal.name)] = portal
end

-- Request chime options: the player-selectable sounds for the
-- new-request chime, as { label, kit } pairs in Settings-popup order. The
-- pool is the vanilla-to-Cata notification family: every kit originates in
-- the classic era (no MoP/Legion-and-later additions), fits the
-- something-happened/pay-attention theme, and no pure menu or click
-- sounds. Every name is grounded in the Forever client's shipped SOUNDKIT
-- table (Blizzard_SharedXML/Mainline/SoundKitConstants.lua); a wrong name
-- fails silently in game, so never add one without checking that table.
-- Database sanitizes the saved choice against this list; the Services
-- chime plays the resolved kit.
-- Alphabetical by label, so every picker shows the same order.
NS.RequestSounds = {
    { label = "Alarm 1", kit = "ALARM_CLOCK_WARNING_1" },
    { label = "Alarm 2", kit = "ALARM_CLOCK_WARNING_2" },
    { label = "Alarm 3", kit = "ALARM_CLOCK_WARNING_3" },
    { label = "Boss Warning", kit = "RAID_BOSS_EMOTE_WARNING" },
    { label = "Boss Whisper", kit = "UI_RAID_BOSS_WHISPER_WARNING" },
    { label = "Craft Done", kit = "JEWEL_CRAFTING_FINALIZE" },
    { label = "Fishing", kit = "FISHING_REEL_IN" },
    { label = "Map Ping", kit = "MAP_PING" },
    { label = "New Message", kit = "IG_CHAT_SCROLL_DOWN" },
    { label = "Party Invite", kit = "IG_PLAYER_INVITE" },
    { label = "PvP Queue", kit = "PVP_ENTER_QUEUE" },
    { label = "PvP Update", kit = "IG_PVP_UPDATE" },
    -- The quest-abandon sting, the sound the client plays when a
    -- quest is abandoned: the decline default.
    { label = "Quest Abandoned", kit = "IG_QUEST_LOG_ABANDON_QUEST" },
    { label = "Quest Complete", kit = "IG_QUEST_LIST_COMPLETE" },
    { label = "Queue Pop", kit = "PVP_THROUGH_QUEUE" },
    { label = "Raid Warning", kit = "RAID_WARNING" },
    { label = "Ready Check", kit = "READY_CHECK" },
    { label = "Repair", kit = "ITEM_REPAIR" },
    { label = "Role Check", kit = "LFG_ROLE_CHECK" },
    { label = "Whisper", kit = "TELL_MESSAGE" },
}
NS.DefaultRequestSoundKit = "IG_PLAYER_INVITE"
NS.DefaultAcceptSoundKit = "IG_QUEST_LIST_COMPLETE"
NS.DefaultDeclineSoundKit = "IG_QUEST_LOG_ABANDON_QUEST"

NS.Defaults = {
    schemaVersion = 2,
    online = false,
    free = false,
    defaultPrice = 1,
    -- The default prices stashed while a free switch is on, so
    -- unchecking restores the previous default instead of losing it.
    -- nil while the switch is off.
    freeStashDefaultPrice = nil,
    eatsFreeStashDefaultPrice = nil,
    prices = {},
    -- The single global driver note. One free-form line (max
    -- NS.NoteMaxChars) that rides the D beacon's field 10 and shows in the
    -- Request a Ride tab for the selected listing. Empty means "no note".
    note = "",
    -- Favorite drivers. Local-only: keyed by Util.NameKey, each
    -- record is { name = display name, note = private note (max
    -- NS.NoteMaxChars) }. Favorites never ride the wire; they only order and
    -- annotate the local driver lists.
    favorites = {},
    -- The Muber Eats offer switches and prices. The boolean is
    -- the offer switch; the string is the price when offered ("0" = free,
    -- "" = never priced; the check handler normalizes "" to "0" so the wire
    -- always carries a price when the offer stands). Unchecking keeps the
    -- price string; rechecking restores it.
    offerFood = false,
    offerWater = false,
    foodPrice = "",
    waterPrice = "",
    -- The Muber Eats default price: an empty own-price box
    -- falls back to it, mirroring the portal defaultPrice. eatsFree is
    -- the Muber Eats free switch; checking it sets the default to 0
    -- and restores the stashed previous default on uncheck.
    eatsDefaultPrice = 1,
    eatsFree = false,
    destinations = {},
    incoming = {},
    outgoing = {},
    -- Lifetime stats counters. The driver side tracks accepted
    -- bookings and confirmed earnings; the rider side tracks requests,
    -- acceptances and spend. Per-city rows are created on first use by
    -- Services.BumpStats and sanitized by Database.Initialize; the Stats tab
    -- reads them. The reviews and muberxXEats counters are fed by the
    -- Muber Eats and review flows.
    stats = {
        driver = {
            portals = 0,          -- accepted incoming bookings
            gold = 0,             -- confirmed earnings
            requestsReceived = 0, -- requests that became incoming records
            reviewsReceived = 0,  -- count of star reviews received
            reviewPoints = 0,     -- sum of the star ratings behind the count
            muberxXEats = 0,        -- bookings that carried food/water
            perCity = {},         -- { [code] = { portals, gold } }
        },
        rider = {
            requests = 0,         -- outgoing portal requests sent
            accepted = 0,         -- requests that reached Accepted
            gold = 0,             -- confirmed spend
            muberxXEatsRequested = 0,
            reviewsReceived = 0,  -- count of star reviews received
            reviewPoints = 0,     -- sum of the star ratings behind the count
            perCity = {},         -- { [code] = { requests, accepted, gold } }
        },
    },
    -- Minimap button position: a per-character angle in degrees around the
    -- minimap edge (LibDBIcon-1.0 convention).
    minimap = {
        minimapPos = NS.MinimapLayout.DefaultAngle,
    },
    -- Per-peer memory for the outdated-addon warning: peers heard
    -- running a newer version, as { [peerKey] = { version, at } } with `at`
    -- on the epoch clock. Core.Mesh.VersionCheck prunes and refreshes it on
    -- every Initialize and login scan; Database.Initialize drops corrupt
    -- records.
    versionNotified = {},
    -- Settings switches, persisted per character and shown on
    -- the Settings tab. requestSound chimes when a new portal request
    -- lands (a driver-only affordance); requestSoundKit names
    -- the SOUNDKIT it plays, one of NS.RequestSounds; responseSound
    -- chimes for a rider when their request is accepted or declined,
    -- using acceptSoundKit and declineSoundKit; autoJoin gates the
    -- automatic MuberXMesh join attempts (the manual Connect/Disconnect
    -- always work); showMinimap hides the minimap button while off;
    -- autoInvite gates the invite sent with an accept (a driver-only
    -- affordance; the manual Invite button on Accepted rows works
    -- either way); runeGuard pauses advertising at zero runes.
    settings = {
        requestSound = true,
        requestSoundKit = NS.DefaultRequestSoundKit,
        responseSound = true,
        acceptSoundKit = NS.DefaultAcceptSoundKit,
        declineSoundKit = NS.DefaultDeclineSoundKit,
        autoJoin = true,
        showMinimap = true,
        autoInvite = true,
        runeGuard = true, -- pause advertising at zero Runes of Portals
        theme = "Default",
        appearance = "Classic",
        findPriceFilter = "Any",
        findSort = "Cheapest",
    },
    network = {
        enabled = true,     -- Network presence is independent of portal-service availability.
        peers = {},       -- Direct MuberX whisper contacts, saved between sessions.
        direct = {},      -- MuberX clients heard directly on MuberXMesh or by whisper.
        candidates = {},  -- Gossip, helper and static seed suggestions; never trusted.
        offline = {},     -- Temporary not-found back-off; not a trust state.
        bounces = {},     -- consecutive not-found bounce counts per name key.
        seenDrivers = {},   -- Directly heard portal drivers, not unverified candidates.
    },
}


-- Public module data for dependency-declared consumers.
Constants.Version = NS.Version
Constants.ProtocolVersion = NS.ProtocolVersion
Constants.AddonMessagePrefix = NS.AddonMessagePrefix
Constants.NetworkChannel = NS.NetworkChannel
Constants.ListingTTL = NS.ListingTTL
Constants.WhisperListingTTL = NS.WhisperListingTTL

-- One TTL rule for every listing: whisper-acquired listings live
-- longer than channel ones, because no channel heartbeat refreshes
-- them. Every expiry check goes through this helper.
function Constants.ListingTTLFor(listing)
    return listing and listing.via == "WHISPER" and NS.WhisperListingTTL or NS.ListingTTL
end
Constants.HeartbeatSeconds = NS.HeartbeatSeconds
Constants.BeaconJitterSeconds = NS.BeaconJitterSeconds
Constants.RequestLimit = NS.RequestLimit
Constants.LiveIncomingLimit = NS.LiveIncomingLimit
Constants.RequestTTL = NS.RequestTTL
Constants.RuneHoldSeconds = NS.RuneHoldSeconds
Constants.MaxAddonMessageLength = NS.MaxAddonMessageLength
Constants.NoteMaxChars = NS.NoteMaxChars
Constants.DeclineReasons = NS.DeclineReasons
Constants.ZoneMaxChars = NS.ZoneMaxChars
Constants.PriceMaxGold = NS.PriceMaxGold
Constants.Network = NS.Network
Constants.Portals = NS.Portals
Constants.PortalByCode = NS.PortalByCode
Constants.PortalByName = NS.PortalByName
Constants.MinimapLayout = NS.MinimapLayout
Constants.TabIcons = NS.TabIcons
Constants.Defaults = NS.Defaults
Constants.RequestSounds = NS.RequestSounds
Constants.DefaultRequestSoundKit = NS.DefaultRequestSoundKit
Constants.DefaultAcceptSoundKit = NS.DefaultAcceptSoundKit
Constants.DefaultDeclineSoundKit = NS.DefaultDeclineSoundKit
Constants.MuberXEatsIcons = NS.MuberXEatsIcons
Constants.StarAtlasLit = NS.StarAtlasLit
Constants.StarAtlasUnlit = NS.StarAtlasUnlit
Constants.CoinIcon = NS.CoinIcon
Constants.Coin01Icon = NS.Coin01Icon
Constants.HeaderIcon = NS.HeaderIcon
Constants.NoteIcon = NS.NoteIcon
Constants.RequestIcon = NS.RequestIcon
Constants.Note01Icon = NS.Note01Icon
Constants.RuneOfPortalsId = NS.RuneOfPortalsId
Constants.FavoriteIcon = NS.FavoriteIcon
Constants.RemoveAtlas = NS.RemoveAtlas
Constants.PresenceTTL = NS.PresenceTTL
Constants.PresenceDots = NS.PresenceDots
Constants.GoldColor = NS.GoldColor
Constants.GoldCode = NS.GoldCode
