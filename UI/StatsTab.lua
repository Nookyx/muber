-- Statistics tab: the driver and rider counters as plain text rows. Split
-- out of UI/MainFrame.lua so each tab owns its build and refresh in one
-- file; the methods live on the UI table (NS.UI) so the Refresh dispatch
-- and the tests see them like every other tab's methods.

local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

NS.Module("UI.StatsTab", { "Core.Constants", "Core.Util", "UI.Widgets", "UI.MainFrame" })
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")
local WidgetsMod = NS.Mod("UI.Widgets")
local UI = NS.UI
local CreateLabel = WidgetsMod.CreateLabel
local AddHeader = WidgetsMod.AddHeader

-- The Stats tab. Two table columns (no charts: the harness frames have no
-- texture surface and text is the proven surface), each with a gold header
-- over a hairline divider (MUB-56). Left: the driver side (accepted
-- portals, confirmed earnings, reviews, muberEats). Right: the rider side
-- (requests, acceptances, spend, muberEats). Rows stating a gold amount
-- carry the coin icon in the column's left margin; per-city rows follow
-- the Constants portal order and only appear once the city has a row;
-- unused pool labels and coins hide.
local STATS_LABELS_PER_COLUMN = 12
-- Label columns sit past the coin margin: the coins own x=12 / x=640, the
-- labels and headers align at +22. The dividers span the full column.
local STATS_COLUMN_X = { provider = 34, rider = 662 }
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
    -- Two table columns (driver side left, rider side right); the pool is
    -- fixed and RefreshStats shows or hides each label and coin as the row
    -- list changes. The tab sits ahead of Network; the tab id stays
    -- "stats", so selection and refresh dispatch are unchanged.
    local stats = addTab("stats", "Statistics", tabIcons.Stats)

    -- MUB-56: gold column headers over hairline dividers, the same
    -- treatment the Find, My Portals and Favorites tables use. The side
    -- titles ("As a Driver" / "As a Rider") moved from the row pool into
    -- the headers.
    self.statsHeaders = {
        provider = AddHeader(stats, "As a Driver", STATS_COLUMN_X.provider, -14, 300),
        rider = AddHeader(stats, "As a Rider", STATS_COLUMN_X.rider, -14, 300),
    }
    self.statsHeaderDividers = {}
    for _, key in ipairs({ "provider", "rider" }) do
        local divider = stats:CreateTexture(nil, "ARTWORK")
        divider:SetSize(600, 1)
        divider:SetPoint("TOPLEFT", stats, "TOPLEFT", STATS_COIN_X[key], -26)
        divider:SetColorTexture(1, 1, 1, 0.25)
        self.statsHeaderDividers[key] = divider
    end

    self.statsLines = { provider = {}, rider = {} }
    self.statsCoins = { provider = {}, rider = {} }
    for _, key in ipairs({ "provider", "rider" }) do
        for index = 1, STATS_LABELS_PER_COLUMN do
            local label = CreateLabel(stats, "", STATS_COLUMN_X[key], -32 - (index - 1) * STATS_LINE_PITCH,
                STATS_LABEL_WIDTH, "GameFontHighlightSmall")
            label:Hide()
            self.statsLines[key][index] = label
            -- The coin rides the label's left margin (MUB-56): the same
            -- native coin art as the My Portals price row. Hidden unless
            -- the row states a gold amount.
            local coin = stats:CreateTexture(nil, "ARTWORK")
            coin:SetSize(16, 16)
            coin:SetPoint("TOPLEFT", label, "TOPLEFT", -22, -2)
            coin:SetTexture(ConstantsMod.CoinIcon)
            coin:Hide()
            self.statsCoins[key][index] = coin
        end
    end
end

function UI:RefreshStats()
    local stats = (type(MuberDB) == "table" and MuberDB.stats) or {}
    local provider = stats.provider or {}
    local rider = stats.rider or {}

    -- Driver column rows. A row flagged gold = true carries the coin icon
    -- (MUB-56): the earnings total and every per-city row states a gold
    -- amount. The side title lives in the column header now.
    local providerLines = {
        { text = "Accepted portals: " .. StatsCount(provider.portals) },
        { text = "Gold earned: " .. UtilMod.FormatGold(provider.gold) .. "g", gold = true },
    }
    local reviews = tonumber(provider.reviewsReceived) or 0
    if reviews > 0 then
        local average = (tonumber(provider.reviewPoints) or 0) / reviews
        providerLines[#providerLines + 1] = { text = "Reviews received: " .. reviews ..
            " (avg " .. string.format("%.1f", average) .. "/5)" }
    else
        providerLines[#providerLines + 1] = { text = "Reviews received: 0" }
    end
    providerLines[#providerLines + 1] = { text = "Muber Eats provided: " .. StatsCount(provider.muberEats) }
    local providerCities = 0
    for _, portal in ipairs(ConstantsMod.Portals) do
        local row = provider.perCity and provider.perCity[portal.code]
        if row then
            local portals = tonumber(row.portals) or 0
            providerLines[#providerLines + 1] = {
                text = "  " .. portal.name .. ": " ..
                    StatsCount(portals) .. " " .. Plural(portals, "portal") ..
                    ", " .. UtilMod.FormatGold(row.gold) .. "g",
                gold = true,
            }
            providerCities = providerCities + 1
        end
    end
    if providerCities > 0 then
        table.insert(providerLines, 5, { text = "Per city:" }) -- under the totals, above the rows
    end

    -- Rider column rows.
    local riderLines = {
        { text = "Requests sent: " .. StatsCount(rider.requests) },
        { text = "Accepted: " .. StatsCount(rider.accepted) },
        { text = "Gold spent: " .. UtilMod.FormatGold(rider.gold) .. "g", gold = true },
        { text = "Muber Eats requested: " .. StatsCount(rider.muberEatsRequested) },
    }
    local riderCities = 0
    for _, portal in ipairs(ConstantsMod.Portals) do
        local row = rider.perCity and rider.perCity[portal.code]
        if row then
            riderLines[#riderLines + 1] = {
                text = "  " .. portal.name .. ": " ..
                    StatsCount(row.requests) .. " " .. Plural(tonumber(row.requests) or 0, "request") ..
                    ", " .. StatsCount(row.accepted) .. " accepted, " ..
                    UtilMod.FormatGold(row.gold) .. "g",
                gold = true,
            }
            riderCities = riderCities + 1
        end
    end
    if riderCities > 0 then
        table.insert(riderLines, 5, { text = "Per city:" })
    end

    -- Paint both columns from the pool: label text plus the coin flag.
    for _, column in ipairs({ { key = "provider", lines = providerLines }, { key = "rider", lines = riderLines } }) do
        local pool = self.statsLines and self.statsLines[column.key]
        local coins = self.statsCoins and self.statsCoins[column.key]
        if pool then
            for index = 1, #pool do
                local line = column.lines[index]
                if line then
                    pool[index]:SetText(line.text)
                    pool[index]:Show()
                    if coins then
                        if line.gold then coins[index]:Show() else coins[index]:Hide() end
                    end
                else
                    pool[index]:Hide()
                    if coins then coins[index]:Hide() end
                end
            end
        end
    end
end
