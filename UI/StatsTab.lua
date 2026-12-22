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

-- The Stats tab. Plain text rows in two columns (no charts: the
-- harness frames have no texture surface and text is the proven surface).
-- Left: the driver side (accepted portals, confirmed earnings, reviews,
-- muberEats). Right: the rider side (requests, acceptances, spend,
-- muberEats). Per-city rows follow the Constants portal order and only
-- appear once the city has a row; unused pool labels hide.
local STATS_LABELS_PER_COLUMN = 12
local STATS_COLUMN_X = { provider = 12, rider = 640 }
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
    -- Two columns of plain text rows (driver side left, rider side
    -- right); the pool is fixed and RefreshStats shows or hides each
    -- label as the row list changes. This tab sits
    -- ahead of Network; the
    -- tab id stays "stats", so selection and refresh dispatch are
    -- unchanged.
    local stats = addTab("stats", "Statistics", tabIcons.Stats)
    self.statsLines = { provider = {}, rider = {} }
    for _, key in ipairs({ "provider", "rider" }) do
        for index = 1, STATS_LABELS_PER_COLUMN do
            local label = CreateLabel(stats, "", STATS_COLUMN_X[key], -12 - (index - 1) * STATS_LINE_PITCH,
                600, "GameFontHighlightSmall")
            label:Hide()
            self.statsLines[key][index] = label
        end
    end
end

function UI:RefreshStats()
    local stats = (type(MuberDB) == "table" and MuberDB.stats) or {}
    local provider = stats.provider or {}
    local rider = stats.rider or {}

    -- Driver column rows.
    local providerLines = {
        "As a Driver",
        "Accepted portals: " .. StatsCount(provider.portals),
        "Gold earned: " .. UtilMod.FormatGold(provider.gold) .. "g",
    }
    local reviews = tonumber(provider.reviewsReceived) or 0
    if reviews > 0 then
        local average = (tonumber(provider.reviewPoints) or 0) / reviews
        providerLines[#providerLines + 1] = "Reviews received: " .. reviews ..
            " (avg " .. string.format("%.1f", average) .. "/5)"
    else
        providerLines[#providerLines + 1] = "Reviews received: 0"
    end
    providerLines[#providerLines + 1] = "Muber Eats provided: " .. StatsCount(provider.muberEats)
    local providerCities = 0
    for _, portal in ipairs(ConstantsMod.Portals) do
        local row = provider.perCity and provider.perCity[portal.code]
        if row then
            local portals = tonumber(row.portals) or 0
            providerLines[#providerLines + 1] = "  " .. portal.name .. ": " ..
                StatsCount(portals) .. " " .. Plural(portals, "portal") ..
                ", " .. UtilMod.FormatGold(row.gold) .. "g"
            providerCities = providerCities + 1
        end
    end
    if providerCities > 0 then
        table.insert(providerLines, 6, "Per city:") -- under the totals, above the rows
    end

    -- Rider column rows.
    local riderLines = {
        "As a Rider",
        "Requests sent: " .. StatsCount(rider.requests),
        "Accepted: " .. StatsCount(rider.accepted),
        "Gold spent: " .. UtilMod.FormatGold(rider.gold) .. "g",
        "Muber Eats requested: " .. StatsCount(rider.muberEatsRequested),
    }
    local riderCities = 0
    for _, portal in ipairs(ConstantsMod.Portals) do
        local row = rider.perCity and rider.perCity[portal.code]
        if row then
            riderLines[#riderLines + 1] = "  " .. portal.name .. ": " ..
                StatsCount(row.requests) .. " " .. Plural(tonumber(row.requests) or 0, "request") ..
                ", " .. StatsCount(row.accepted) .. " accepted, " ..
                UtilMod.FormatGold(row.gold) .. "g"
            riderCities = riderCities + 1
        end
    end
    if riderCities > 0 then
        table.insert(riderLines, 6, "Per city:")
    end

    -- Paint both columns from the pool.
    for _, column in ipairs({ { key = "provider", lines = providerLines }, { key = "rider", lines = riderLines } }) do
        local pool = self.statsLines and self.statsLines[column.key]
        if pool then
            for index = 1, #pool do
                local text = column.lines[index]
                if text then
                    pool[index]:SetText(text)
                    pool[index]:Show()
                else
                    pool[index]:Hide()
                end
            end
        end
    end
end
