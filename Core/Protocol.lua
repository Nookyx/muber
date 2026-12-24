-- Bounded MUBER protocol codec. Every addon message stays within 250 bytes.
local ADDON_NAME, NS = ...
NS = NS or _G.Muber or {}
_G.Muber = NS

local Protocol = NS.Module("Core.Protocol", { "Core.Constants", "Core.Util" })
NS.Protocol = Protocol
local UtilMod = NS.Mod("Core.Util")
local ConstantsMod = NS.Mod("Core.Constants")

local MAX_BYTES = 250

local function CleanField(value, limit)
    value = UtilMod.Plain(value)
    if value == nil then return "" end
    local text = tostring(value)
    text = text:gsub("[%c]", " "):gsub("[~|]", " ")
    text = text:gsub("%s+", " "):gsub("^%s+", ""):gsub("%s+$", "")
    if limit and #text > limit then text = text:sub(1, limit) end
    return text
end

function Protocol.Pack(fields)
    if type(fields) ~= "table" or type(fields[1]) ~= "string" then
        return nil, "packet must begin with a message kind"
    end
    local encoded = { CleanField(fields[1], 1), CleanField(fields[2] or ConstantsMod.ProtocolVersion, 4) }
    for index = 3, #fields do
        encoded[#encoded + 1] = CleanField(fields[index], 64)
    end
    local text = table.concat(encoded, "~")
    if #text > MAX_BYTES then return nil, "packet exceeds the 250-byte addon-message limit" end
    return text
end

-- Minimum field counts per kind, from the senders: a short packet
-- is malformed, not a partial message to guess at.
local MIN_FIELDS = { H = 7, G = 3, V = 4, D = 7, X = 3, Q = 3, K = 3, R = 5, A = 3, N = 4, S = 4 }

function Protocol.Unpack(text)
    -- Reject over-long packets outright: truncating to MAX_BYTES (the
    -- old Util.Str cap) could turn a crafted packet into a valid one.
    if type(text) ~= "string" or #text > MAX_BYTES then return nil end
    text = UtilMod.Str(text, MAX_BYTES)
    if not text then return nil end
    local fields = {}
    for field in (text .. "~"):gmatch("(.-)~") do fields[#fields + 1] = field end
    if #fields < 2 or not fields[1]:match("^[A-Z]$") or not fields[2]:match("^%d+$") then return nil end
    if tonumber(fields[2]) > tonumber(ConstantsMod.ProtocolVersion) then return nil end
    if MIN_FIELDS[fields[1]] and #fields < MIN_FIELDS[fields[1]] then return nil end
    return fields
end

function Protocol.Encode(kind, ...)
    local fields = { kind, ConstantsMod.ProtocolVersion }
    for index = 1, select("#", ...) do fields[#fields + 1] = select(index, ...) end
    return Protocol.Pack(fields)
end
