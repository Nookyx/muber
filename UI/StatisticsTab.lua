-- Statistics tab: the driver and rider counters as plain text rows. Split
-- out of UI/MainFrame.lua so each tab owns its build and refresh in one
-- file; the methods live on the UI table (NS.UI) so the Refresh dispatch
-- and the tests see them like every other tab's methods.

local ADDON_NAME, NS = ...
NS = NS or _G.MuberX or {}
_G.MuberX = NS

NS.Module("UI.StatisticsTab", { "Core.Constants", "Core.Theme", "Core.Appearance", "Core.Util", "UI.Widgets", "UI.MainFrame" })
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
-- over a hairline divider. Mages see two columns, row-matched for the
-- stats both sides share: rides, gold, average gold per ride, reviews
-- and Muber Eats sit on the same row with the same icon in both
-- columns, and the request funnel (requests, acceptance rate)
-- follows below the matched block on both sides. Riders see only
-- the rider column, widened to the full width, since a driver column
-- can never gain rows for a non-Mage. Every stat row carries its own
-- icon in the column's left margin: the bundled portal art for rides,
-- the coin for gold amounts,
-- the lit star for reviews, the conjured food for Muber Eats
-- for requests - and the per-city rows carry the city portal icons. The
-- city table lists every city of the player's own faction, always, so a
-- Horde client never sees an Alliance city row and vice versa; unused pool
-- labels and icons hide.
local STATS_LABELS_PER_COLUMN = 13
-- Label columns sit past the coin margin: the coins own x=12 / x=640, the
-- labels and headers align at +22. The dividers span the full column.
-- Modern shifts the text 4px right so the icon's left edge lands on the
-- divider x (divider inset 8 from each card edge), keeping icon, text
-- and divider on one vertical line.
local STATS_COLUMN_X = { left = 34, right = 662 }
local STATS_MODERN_COLUMN_X = { left = 38, right = 658 }
local STATS_MODERN_DIVIDER_X = { left = 20, right = 640 }
local STATS_COIN_X = { left = 12, right = 640 }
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

-- The reviews row, identical on both sides: the count, and the
-- average star rating in parentheses once any review exists.
local function ReviewsLine(received, points)
    received = tonumber(received) or 0
    if received > 0 then
        return { text = "Reviews received: " .. received ..
            " (avg " .. string.format("%.1f", (tonumber(points) or 0) / received) .. "/5)",
            atlas = ConstantsMod.StarAtlasLit }
    end
    return { text = "Reviews received: 0", atlas = ConstantsMod.StarAtlasLit }
end

-- The average gold per ride row: confirmed gold over completed
-- rides. Always shown, on the same row on both sides: with no
-- completed rides it reads "No rides yet" instead of inventing
-- an average or shifting the rows below it.
local function AverageLine(label, gold, rides)
    rides = tonumber(rides) or 0
    if rides > 0 then
        return { text = label .. " " .. UtilMod.FormatGoldText((tonumber(gold) or 0) / rides),
            icon = ConstantsMod.Coin01Icon }
    end
    return { text = label .. " No rides yet", icon = ConstantsMod.Coin01Icon }
end

-- The request acceptance rate row, always shown on the same row
-- on both sides: accepted over requests. With no requests it
-- reads "No requests yet" instead of dropping out.
local function AcceptanceLine(accepted, sent)
    sent = tonumber(sent) or 0
    if sent > 0 then
        return { text = "Request acceptance rate: " ..
            string.format("%d%%", math.floor((tonumber(accepted) or 0) * 100 / sent + 0.5)),
            icon = ConstantsMod.Note01Icon }
    end
    return { text = "Request acceptance rate: No requests yet", icon = ConstantsMod.Note01Icon }
end

-- Built once from UI:Show() through the addTab closure, which registers
-- the tab and returns its content frame.
function UI:BuildStatisticsTab(addTab)
    local tabIcons = ConstantsMod.TabIcons
    -- Table columns (driver side left, rider side right for drivers); the
    -- pool is fixed and RefreshStatistics shows or hides each label and coin
    -- as the row list changes. The tab sits ahead of Network; the tab id
    -- stays "statistics", so selection and refresh dispatch are unchanged.
    local stats = addTab("statistics", "Statistics", tabIcons.statistics)
    local modern = AppearanceMod.IsModern()
    local headerY, dividerY, firstRowY, linePitch = modern and -24 or -12, modern and -40 or -28, modern and -48 or -35, STATS_LINE_PITCH

    -- The driver column is Mage-only, decided at build time (class cannot
    -- change during a session, the Offer Rides precedent). A rider-only
    -- client builds just the rider column, widened into the driver slot.
    local showDriver = UtilMod.IsMage()
    self.statsShowDriver = showDriver
    local columnKeys = showDriver and { "driver", "rider" } or { "rider" }
    local function slotKey(key)
        if key == "driver" then return "left" end
        return key == "rider" and showDriver and "right" or "left"
    end
    local function isFullWidth(key)
        return key == "rider" and not showDriver
    end

    -- gold column headers over hairline dividers, the same
    -- treatment the Request a Ride, Offer Rides and Favorites tables use. The side
    -- titles ("As a Driver" / "As a Rider") moved from the row pool into
    -- the headers.
    local columnX = modern and STATS_MODERN_COLUMN_X or STATS_COLUMN_X
    local dividerX = modern and STATS_MODERN_DIVIDER_X or STATS_COIN_X
    self.statsHeaders = {}
    for _, key in ipairs(columnKeys) do
        self.statsHeaders[key] = AddHeader(stats, key == "driver" and "As a Driver" or "As a Rider",
            columnX[slotKey(key)], headerY, 300)
    end
    self.statsHeaderDividers = {}
    for _, key in ipairs(columnKeys) do
        local divider = stats:CreateTexture(nil, "ARTWORK")
        -- Inset 8px from each Modern card edge (driver card 12..616,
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
            -- RefreshStatistics. Hidden when the row is not a stat (the per-city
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
    self.statsExtraHeader = AddHeader(stats, "Ride History (latest 10)", columnX.left, modern and -356 or -300, 600)
    local extraDivider = stats:CreateTexture(nil, "ARTWORK")
    -- Inset 8px from the Modern card edges (12..1236); Classic keeps
    -- its full-width divider.
    extraDivider:SetSize(modern and 1208 or 1228, 1)
    extraDivider:SetPoint("TOPLEFT", stats, "TOPLEFT", modern and 20 or 12, modern and -372 or -316)
    local hairline = ThemeMod.Hairline()
    extraDivider:SetColorTexture(hairline[1], hairline[2], hairline[3], hairline[4])
    self.statsExtraLines = {}
    for index = 1, 10 do
        local label = CreateLabel(stats, "", STATS_COLUMN_X.left, (modern and -380 or -323) - (index - 1) * linePitch, 1228, "GameFontHighlight")
        label:Hide()
        self.statsExtraLines[index] = label
    end
    if modern then
        if showDriver then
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

function UI:RefreshStatistics()
    local stats = (type(MuberXDB) == "table" and MuberXDB.stats) or {}
    local driver = stats.driver or {}
    local rider = stats.rider or {}
    local faction = UtilMod.Faction()
    -- Driver column rows: the matched block, in the same order with
    -- the same icons as the rider column. The bundled portal art
    -- fronts both rides rows; the verbs distinguish the
    -- perspective.
    local driverLines = {
        { text = "Rides given: " .. StatsCount(driver.portals),
            icon = ConstantsMod.HeaderIcon },
        { text = "Gold earned: " .. UtilMod.FormatGoldText(driver.gold),
            icon = ConstantsMod.CoinIcon },
    }
    driverLines[#driverLines + 1] = AverageLine("Average gold earned per ride:", driver.gold, driver.portals)
    driverLines[#driverLines + 1] = ReviewsLine(driver.reviewsReceived, driver.reviewPoints)
    driverLines[#driverLines + 1] = { text = "Muber Eats served: " .. StatsCount(driver.muberxXEats),
        icon = ConstantsMod.MuberXEatsIcons.Food }
    driverLines[#driverLines + 1] = { text = "Requests received: " .. StatsCount(driver.requestsReceived),
        icon = ConstantsMod.RequestIcon }
    driverLines[#driverLines + 1] = AcceptanceLine(driver.portals, driver.requestsReceived)
    -- The per-city table: every city of the player's own faction, always
    -- shown (a zero row is a stat too), each with the city portal icon.
    if faction then
        table.insert(driverLines, #driverLines + 1, { text = "Per city:" }) -- under the totals, above the rows
        for _, portal in ipairs(ConstantsMod.Portals) do
            if portal.faction == faction then
                local row = driver.perCity and driver.perCity[portal.code]
                local portals = tonumber(row and row.portals) or 0
                driverLines[#driverLines + 1] = {
                    text = portal.name .. ": " ..
                        StatsCount(portals) .. " " .. Plural(portals, "portal") ..
                        ", " .. UtilMod.FormatGoldText((row and row.gold) or 0),
                    icon = portal.icon,
                }
            end
        end
    end

    -- Rider column rows, in the same order with the same icons as
    -- the driver column. The verbs distinguish the perspective:
    -- requests sent against requests received.
    local riderLines = {
        { text = "Rides taken: " .. StatsCount(rider.accepted),
            icon = ConstantsMod.HeaderIcon },
        { text = "Gold spent: " .. UtilMod.FormatGoldText(rider.gold),
            icon = ConstantsMod.CoinIcon },
    }
    riderLines[#riderLines + 1] = AverageLine("Average gold spent per ride:", rider.gold, rider.accepted)
    riderLines[#riderLines + 1] = ReviewsLine(rider.reviewsReceived, rider.reviewPoints)
    riderLines[#riderLines + 1] = { text = "Muber Eats requested: " .. StatsCount(rider.muberxXEatsRequested),
        icon = ConstantsMod.MuberXEatsIcons.Food }
    riderLines[#riderLines + 1] = { text = "Requests sent: " .. StatsCount(rider.requests),
        icon = ConstantsMod.RequestIcon }
    riderLines[#riderLines + 1] = AcceptanceLine(rider.accepted, rider.requests)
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
    if self.statsShowDriver then
        columns[#columns + 1] = { key = "driver", lines = driverLines }
    end
    columns[#columns + 1] = { key = "rider", lines = riderLines }
    for _, column in ipairs(columns) do
        local geometryKey = column.key == "driver" and "left" or (self.statsShowDriver and "right" or "left")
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
                        -- Per-line tint on the atlas art; texture rows
                        -- reset to white so a pooled icon never keeps
                        -- a previous tint.
                        if line.color then
                            icon:SetVertexColor(line.color[1], line.color[2], line.color[3], line.color[4] or 1)
                        else
                            icon:SetVertexColor(1, 1, 1, 1)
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
    if type(MuberXDB) == "table" and type(os) == "table" and type(os.date) == "function" then
        local ok, today = pcall(os.date, "%Y-%m-%d")
        local bucket = ok and MuberXDB.statsByDay and MuberXDB.statsByDay[today]
        if bucket then
            if self.statsShowDriver then
                extraLines[#extraLines + 1] = "Today: " .. tostring(bucket["driver.portals"] or 0) ..
                    " portals, " .. tostring(bucket["driver.gold"] or 0) .. "g, " ..
                    tostring(bucket["rider.requests"] or 0) .. " requests sent"
            else
                extraLines[#extraLines + 1] = "Today: " ..
                    tostring(bucket["rider.requests"] or 0) .. " requests sent"
            end
        end
    end
    for _, request in ipairs((type(MuberXDB) == "table" and MuberXDB.outgoing) or {}) do
        if #extraLines >= #(self.statsExtraLines or {}) then break end
        local portal = ConstantsMod.PortalByCode[request.portalCode]
        extraLines[#extraLines + 1] = "Ride: " .. tostring(request.driver or "?") .. " - " ..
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
