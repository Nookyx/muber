-- Statistics tab: the driver and rider counters as plain text rows. Split
-- out of UI/MainFrame.lua so each tab owns its build and refresh in one
-- file; the methods live on the UI table (NS.UI) so the Refresh dispatch
-- and the tests see them like every other tab's methods.

local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

NS.Module("UI.StatsTab", { "Core.Constants", "Core.Theme", "Core.Appearance", "Core.Util", "UI.Widgets", "UI.MainFrame" })
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local ThemeMod = NS.Mod("Core.Theme")
local AppearanceMod = NS.Mod("Core.Appearance")
local WidgetsMod = NS.Mod("UI.Widgets")
local UI = NS.UI
local CreateLabel = WidgetsMod.CreateLabel
local AddHeader = WidgetsMod.AddHeader

-- The Stats tab. Table columns (no charts: the harness frames have no
-- texture surface and text is the proven surface), each with a gold header
-- over a hairline divider. Mages see two columns: the driver side (accepted
-- portals, confirmed earnings, reviews, muberEats) on the left and the
-- rider side (requests, acceptances, spend, muberEats) on the right.
-- Riders see only the rider column, widened to the full width, since a
-- driver column can never gain rows for a non-mage. Every stat row carries its own
-- icon in the column's left margin: the coin for gold amounts,
-- the bundled star for reviews, the portal art for portal counts, the note
-- for requests - and the per-city rows carry the city portal icons. The
-- city table lists every city of the player's own faction, always, so a
-- Horde client never sees an Alliance city row and vice versa; unused pool
-- labels and icons hide.
local STATS_LABELS_PER_COLUMN = 12
-- Label columns sit past the coin margin: the coins own x=12 / x=640, the
-- labels and headers align at +22. The dividers span the full column.
-- Modern shifts the text 4px right so the icon's left edge lands on the
-- divider x (divider inset 8 from each card edge), keeping icon, text
-- and divider on one vertical line.
local STATS_COLUMN_X = { provider = 34, rider = 662 }
local STATS_MODERN_COLUMN_X = { provider = 38, rider = 658 }
local STATS_MODERN_DIVIDER_X = { provider = 20, rider = 640 }
local STATS_COIN_X = { provider = 12, rider = 640 }
local STATS_LABEL_WIDTH = 566
local STATS_LINE_PITCH = 22

local function StatsCount(value)
    local number = tonumber(value)
    if not number then return "0" end
    return tostring(math.floor(number))
end

local function Plural(count, word)
    return count == 1 and word or (word .. "s")
end

-- Built once from UI:Show() through the addTab closure, which registers
-- the tab and returns its content frame.
function UI:BuildStatsTab(addTab)
    local tabIcons = ConstantsMod.TabIcons
    -- Table columns (driver side left, rider side right for mages); the
    -- pool is fixed and RefreshStats shows or hides each label and coin
    -- as the row list changes. The tab sits ahead of Network; the tab id
    -- stays "stats", so selection and refresh dispatch are unchanged.
    local stats = addTab("stats", "Statistics", tabIcons.Stats)
    local modern = AppearanceMod.IsModern()
    local headerY, dividerY, firstRowY, linePitch = modern and -24 or -14, modern and -40 or -30, modern and -48 or -37, STATS_LINE_PITCH

    -- The driver column is mage-only, decided at build time (class cannot
    -- change during a session, the My Portals precedent). A rider-only
    -- client builds just the rider column, widened into the driver slot.
    local showProvider = UtilMod.IsMage()
    self.statsShowProvider = showProvider
    local columnKeys = showProvider and { "provider", "rider" } or { "rider" }
    local function slotKey(key)
        if key == "rider" and not showProvider then return "provider" end
        return key
    end
    local function isFullWidth(key)
        return key == "rider" and not showProvider
    end

    -- gold column headers over hairline dividers, the same
    -- treatment the Find, My Portals and Favorites tables use. The side
    -- titles ("As a Driver" / "As a Rider") moved from the row pool into
    -- the headers.
    local columnX = modern and STATS_MODERN_COLUMN_X or STATS_COLUMN_X
    local dividerX = modern and STATS_MODERN_DIVIDER_X or STATS_COIN_X
    self.statsHeaders = {}
    for _, key in ipairs(columnKeys) do
        self.statsHeaders[key] = AddHeader(stats, key == "provider" and "As a Driver" or "As a Rider",
            columnX[slotKey(key)], headerY, 300)
    end
    self.statsHeaderDividers = {}
    for _, key in ipairs(columnKeys) do
        local divider = stats:CreateTexture(nil, "ARTWORK")
        -- Inset 8px from each Modern card edge (provider card 12..616,
        -- rider card 632..1236) so the divider never runs past its
        -- card. Classic keeps its full 600px divider at the coin x.
        -- A full-width rider column spans the whole tab instead.
        divider:SetSize(isFullWidth(key) and (modern and 1208 or 1228) or (modern and 588 or 600), 1)
        -- The divider sits 16px below the header top edge (4px of clearance
        -- under the taller GameFontNormal header box), and the first data
        -- row starts 6px below the divider: the standard table gap.
        divider:SetPoint("TOPLEFT", stats, "TOPLEFT", dividerX[slotKey(key)], dividerY)
        local hairline = ThemeMod.Hairline()
        divider:SetColorTexture(hairline[1], hairline[2], hairline[3], hairline[4])
        self.statsHeaderDividers[key] = divider
    end

    self.statsLines = {}
    self.statsIcons = {}
    self.statsLineY = {}
    for _, key in ipairs(columnKeys) do
        self.statsLines[key] = {}
        self.statsIcons[key] = {}
        self.statsLineY[key] = {}
        for index = 1, STATS_LABELS_PER_COLUMN do
            local y = firstRowY - (index - 1) * linePitch
            -- Full-width rows run to the tab's right margin (x=1240, a
            -- 12px inset on both sides), like the ride-history rows.
            local label = CreateLabel(stats, "", columnX[slotKey(key)], y,
                isFullWidth(key) and (modern and 1202 or 1206) or STATS_LABEL_WIDTH, "GameFontHighlight")
            label:Hide()
            self.statsLines[key][index] = label
            self.statsLineY[key][index] = y
            -- The row icon rides the label's left margin: one
            -- icon per stat row, texture path or atlas name, set by
            -- RefreshStats. Hidden when the row is not a stat (the per-city
            -- subheader) or the pool slot is spare. The icon anchors
            -- CENTER-to-LEFT of the label so it centers vertically on the
            -- text line at any font height (a TOPLEFT offset assumed a
            -- taller line than GameFontHighlight has).
            local icon = stats:CreateTexture(nil, "ARTWORK")
            icon:SetSize(16, 16)
            icon:SetPoint("CENTER", label, "LEFT", -10, 0)
            icon:Hide()
            self.statsIcons[key][index] = icon
        end
    end

    -- Ride history (outgoing requests) below the two stat columns.
    -- Modern: the stat cards end at -332 and the ride-history card
    -- starts 12px below at -344, so the header sits 12px below its
    -- top and the divider 16px below the header; Classic keeps its
    -- uncarded offsets.
    self.statsExtraHeader = AddHeader(stats, "Ride History (latest 10)", columnX.provider, modern and -356 or -300, 600)
    local extraDivider = stats:CreateTexture(nil, "ARTWORK")
    -- Inset 8px from the Modern card edges (12..1236); Classic keeps
    -- its full-width divider.
    extraDivider:SetSize(modern and 1208 or 1228, 1)
    extraDivider:SetPoint("TOPLEFT", stats, "TOPLEFT", modern and 20 or 12, modern and -372 or -316)
    local hairline = ThemeMod.Hairline()
    extraDivider:SetColorTexture(hairline[1], hairline[2], hairline[3], hairline[4])
    self.statsExtraLines = {}
    for index = 1, 10 do
        local label = CreateLabel(stats, "", STATS_COLUMN_X.provider, (modern and -380 or -323) - (index - 1) * linePitch, 1228, "GameFontHighlight")
        label:Hide()
        self.statsExtraLines[index] = label
    end
    if modern then
        if showProvider then
            WidgetsMod.CreateBoxedPanel(stats, 12, -12, 604, 320, nil)
            WidgetsMod.CreateBoxedPanel(stats, 632, -12, 604, 320, nil)
        else
            WidgetsMod.CreateBoxedPanel(stats, 12, -12, 1224, 320, nil)
        end
        -- Ten rows at the 22px pitch run from -380 to -578; the card
        -- bottom at -608 leaves 16px below the last row (the old 200px
        -- card ended at -544, inside the eighth row).
        self.statsExtraCard = WidgetsMod.CreateBoxedPanel(stats, 12, -344, 1224, 264, nil)
    end
end

function UI:RefreshStats()
    local stats = (type(MuberDB) == "table" and MuberDB.stats) or {}
    local provider = stats.provider or {}
    local rider = stats.rider or {}
    local faction = UtilMod.Faction()
    -- The bundled portal fronts the driver's "Accepted portals" row:
    -- the same art as the My Portals tab icon and the minimap button.
    -- Driver column rows. Every stat row carries its own icon:
    -- the bundled portal for portal counts, the coin for gold, the
    -- bundled star for reviews, the conjured-food icon for Muber Eats.
    local providerLines = {
        { text = "Accepted portals: " .. StatsCount(provider.portals), icon = ConstantsMod.HeaderIcon },
        { text = "Gold earned: " .. UtilMod.FormatGoldText(provider.gold),
            icon = ConstantsMod.CoinIcon },
    }
    -- Average price earned: confirmed gold over accepted portals. A
    -- driver with no accepted portals has no average to show.
    local portalsDone = tonumber(provider.portals) or 0
    if portalsDone > 0 then
        providerLines[#providerLines + 1] = {
            text = "Average price earned: " .. UtilMod.FormatGoldText((tonumber(provider.gold) or 0) / portalsDone),
            icon = ConstantsMod.CoinIcon,
        }
    end
    local reviews = tonumber(provider.reviewsReceived) or 0
    if reviews > 0 then
        local average = (tonumber(provider.reviewPoints) or 0) / reviews
        providerLines[#providerLines + 1] = { text = "Reviews received: " .. reviews ..
            " (avg " .. string.format("%.1f", average) .. "/5)", icon = ConstantsMod.StarIcon }
    else
        providerLines[#providerLines + 1] = { text = "Reviews received: 0", icon = ConstantsMod.StarIcon }
    end
    providerLines[#providerLines + 1] = { text = "Muber Eats provided: " .. StatsCount(provider.muberEats),
        icon = ConstantsMod.MuberEatsIcons.Food }
    -- The per-city table: every city of the player's own faction, always
    -- shown (a zero row is a stat too), each with the city portal icon.
    if faction then
        table.insert(providerLines, #providerLines + 1, { text = "Per city:" }) -- under the totals, above the rows
        for _, portal in ipairs(ConstantsMod.Portals) do
            if portal.faction == faction then
                local row = provider.perCity and provider.perCity[portal.code]
                local portals = tonumber(row and row.portals) or 0
                providerLines[#providerLines + 1] = {
                    text = portal.name .. ": " ..
                        StatsCount(portals) .. " " .. Plural(portals, "portal") ..
                        ", " .. UtilMod.FormatGoldText((row and row.gold) or 0),
                    icon = portal.icon,
                }
            end
        end
    end

    -- Rider column rows. Requests ride the note icon, acceptances the green
    -- status circle (the same art as the presence dots: approved), gold the
    -- coin, Muber Eats the conjured-food icon.
    -- Acceptance rate: accepted requests over requests sent. No requests
    -- yet means no rate to show.
    local sent = tonumber(rider.requests) or 0
    local accepted = tonumber(rider.accepted) or 0
    local riderLines = {
        { text = "Requests sent: " .. StatsCount(rider.requests), icon = ConstantsMod.NoteIcon },
        { text = "Accepted: " .. StatsCount(rider.accepted), atlas = ConstantsMod.PresenceDots.Online },
        { text = "Gold spent: " .. UtilMod.FormatGoldText(rider.gold),
            icon = ConstantsMod.CoinIcon },
        { text = "Muber Eats requested: " .. StatsCount(rider.muberEatsRequested),
            icon = ConstantsMod.MuberEatsIcons.Food },
    }
    if sent > 0 then
        table.insert(riderLines, 3, { text = "Acceptance rate: " ..
            string.format("%d%%", math.floor(accepted * 100 / sent + 0.5)),
            icon = ConstantsMod.NoteIcon })
    end
    if faction then
        table.insert(riderLines, #riderLines + 1, { text = "Per city:" })
        for _, portal in ipairs(ConstantsMod.Portals) do
            if portal.faction == faction then
                local row = rider.perCity and rider.perCity[portal.code]
                riderLines[#riderLines + 1] = {
                    text = portal.name .. ": " ..
                        StatsCount(row and row.requests) .. " " ..
                        Plural(tonumber(row and row.requests) or 0, "request") ..
                        ", " .. StatsCount(row and row.accepted) .. " accepted, " ..
                        UtilMod.FormatGoldText((row and row.gold) or 0),
                    icon = portal.icon,
                }
            end
        end
    end

    -- Paint the built columns from the pool: label text plus the row
    -- icon (a texture path or an atlas name; neither hides the margin).
    -- Stat rows sit on the text column past the icon margin; the
    -- icon-less per-city subheader left-aligns with the icon column
    -- itself. A rider-only build paints only the rider column, on the
    -- driver slot's geometry.
    local columns = {}
    if self.statsShowProvider then
        columns[#columns + 1] = { key = "provider", lines = providerLines }
    end
    columns[#columns + 1] = { key = "rider", lines = riderLines }
    for _, column in ipairs(columns) do
        local geometryKey = column.key == "rider" and not self.statsShowProvider and "provider" or column.key
        local pool = self.statsLines and self.statsLines[column.key]
        local icons = self.statsIcons and self.statsIcons[column.key]
        local ys = self.statsLineY and self.statsLineY[column.key]
        if pool then
            for index = 1, #pool do
                local line = column.lines[index]
                if line then
                    local x
                    if line.icon or line.atlas then
                        x = AppearanceMod.IsModern() and STATS_MODERN_COLUMN_X[geometryKey] or STATS_COLUMN_X[geometryKey]
                    elseif AppearanceMod.IsModern() then
                        -- Icon-less subheaders ("Per city:") start on
                        -- the divider line in Modern, not on the coin
                        -- margin left of it.
                        x = STATS_MODERN_DIVIDER_X[geometryKey]
                    else
                        x = STATS_COIN_X[geometryKey]
                    end
                    pool[index]:ClearAllPoints()
                    pool[index]:SetPoint("TOPLEFT", pool[index]:GetParent(), "TOPLEFT", x, ys[index])
                    pool[index]:SetText(line.text)
                    pool[index]:Show()
                    if icons then
                        local icon = icons[index]
                        if line.icon then
                            icon:SetTexture(line.icon)
                            icon:Show()
                        elseif line.atlas then
                            icon:SetAtlas(line.atlas)
                            icon:Show()
                        else
                            icon:Hide()
                        end
                    end
                else
                    pool[index]:Hide()
                    if icons then icons[index]:Hide() end
                end
            end
        end
    end

    -- Ride history, newest first.
    local extraLines = {}
    if type(MuberDB) == "table" and type(os) == "table" and type(os.date) == "function" then
        local ok, today = pcall(os.date, "%Y-%m-%d")
        local bucket = ok and MuberDB.statsByDay and MuberDB.statsByDay[today]
        if bucket then
            if self.statsShowProvider then
                extraLines[#extraLines + 1] = "Today: " .. tostring(bucket["provider.portals"] or 0) ..
                    " portals, " .. tostring(bucket["provider.gold"] or 0) .. "g, " ..
                    tostring(bucket["rider.requests"] or 0) .. " requests sent"
            else
                extraLines[#extraLines + 1] = "Today: " ..
                    tostring(bucket["rider.requests"] or 0) .. " requests sent"
            end
        end
    end
    for _, request in ipairs((type(MuberDB) == "table" and MuberDB.outgoing) or {}) do
        if #extraLines >= #(self.statsExtraLines or {}) then break end
        local portal = ConstantsMod.PortalByCode[request.portalCode]
        extraLines[#extraLines + 1] = "Ride: " .. tostring(request.mage or "?") .. " - " ..
            (portal and portal.name or request.portalCode) .. " - " .. tostring(request.status or "?") ..
            " (" .. UtilMod.FormatGold(request.price or 0) .. "g)"
    end
    for index, label in ipairs(self.statsExtraLines or {}) do
        if extraLines[index] then
            label:SetText(extraLines[index])
            label:Show()
        else
            label:Hide()
        end
    end
end
