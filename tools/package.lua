-- Build the runtime release package from Muber.toc and verify it.
--
-- Usage: lua5.1 tools/package.lua [output-dir] [release-label] (default: dist)
--
-- The zip contains exactly what the addon needs to load in game: the TOC,
-- the files it lists, plus README.md, LICENSE and NOTICE. Nothing else -
-- no tests, no dev tools, no copied reference docs. The file list is
-- derived from the TOC (the single load-order source of truth), so the
-- whitelist has no room for anything outside the TOC.
--
-- The zip is named Muber-<release-label>.zip. The label defaults to the
-- TOC version; the release workflow passes the tag's version (e.g.
-- <version>) so a prerelease and the final release never share a
-- file name.
--
-- Also writes <output-dir>/release-notes.md: the CHANGELOG.md section for
-- the release label (falling back to the TOC version's section), used as
-- the GitHub release body. The file is only written when a section exists.
--
-- Seed builds: the dev-only tools/seed-build switch file (created
-- only when the maintainer explicitly states a beta build to
-- contain seeds, and removed again after the local install) keeps
-- Core/Seed.lua in the package. tools/ is never packaged, so the
-- switch itself never ships. Without the file, Core/Seed.lua and
-- its TOC line are stripped, and published releases never carry
-- seed code. The switch is hard-gated: a seed build for a
-- non-prerelease version (no "-" in the version, e.g. a final
-- <version>) aborts the build.

local scriptPath = (arg and arg[0]) or "tools/package.lua"
local scriptDir = scriptPath:match("^(.*)[/\\][^/\\]*$") or "."
local rootDir = scriptDir .. "/.."
local outDir = (arg and arg[1]) or "dist"

local function readFile(path)
    local fh = assert(io.open(path, "rb"), "cannot open " .. path)
    local data = fh:read("*a")
    fh:close()
    return data
end

local function trim(s)
    return (s:gsub("^%s+", "")):gsub("%s+$", "")
end

-- ---------------------------------------------------------------------------
-- TOC parsing: version plus the runtime file list, in TOC order
-- ---------------------------------------------------------------------------

local version
local tocFiles = {}
do
    local seen = {}
    for line in readFile(rootDir .. "/Muber.toc"):gmatch("([^\r\n]+)") do
        line = trim(line)
        local v = line:match("^##%s*Version:%s*(%S+)")
        if v then
            version = v
        elseif line:sub(1, 1) ~= "#" and not seen[line] then
            seen[line] = true
            tocFiles[#tocFiles + 1] = line
        end
    end
    assert(version, "Muber.toc has no ## Version: line")
    assert(#tocFiles > 0, "Muber.toc lists no files")
end
-- The seed-build switch: a dev-only file in tools/, which is never
-- packaged. Its presence is the only thing that keeps Core/Seed.lua
-- in a package.
local seedBuild = false
do
    local fh = io.open(rootDir .. "/tools/seed-build", "r")
    if fh then fh:close() seedBuild = true end
end
-- Hard gate: seed code may ship only in prerelease builds (a "-" in
-- the version, e.g. <version>). A final release with the switch
-- on is a packaging error, never a silent inclusion. The gate checks
-- both the TOC version and the release label (the tag), so a final
-- label can never slip a seed build through on a beta TOC.
if not seedBuild then
    local filtered = {}
    for _, path in ipairs(tocFiles) do
        if path ~= "Core/Seed.lua" then filtered[#filtered + 1] = path end
    end
    tocFiles = filtered
    assert(#tocFiles > 0, "Muber.toc lists no files after stripping Core/Seed.lua")
else
    local found = false
    for _, path in ipairs(tocFiles) do if path == "Core/Seed.lua" then found = true end end
    assert(found, "tools/seed-build is present but Muber.toc does not list Core/Seed.lua")
end

-- Release label used for the zip name; an empty or missing argument falls
-- back to the TOC version (the addon's real in-game version).
local releaseLabel = trim((arg and arg[2]) or "")
if releaseLabel == "" then
    releaseLabel = version
end
-- Hard gate (continued): seed code may ship only in prerelease
-- builds. A final TOC version or a final release label with the
-- switch on is a packaging error, never a silent inclusion.
assert(not seedBuild or (version:find("-", 1, true) and releaseLabel:find("-", 1, true)),
    "tools/seed-build is present for non-prerelease version " .. tostring(version) ..
    " / label " .. tostring(releaseLabel) ..
    ": seed code must never ship in a final release (remove tools/seed-build)")
-- The label goes into a file name; keep it to path-safe characters.
assert(not releaseLabel:find("[/\\]") and releaseLabel ~= "." and releaseLabel ~= "..",
    "invalid release label: " .. releaseLabel)

-- ---------------------------------------------------------------------------
-- CRC-32 (zlib polynomial) and a stored-method zip writer
-- ---------------------------------------------------------------------------

-- Lua 5.1 has no bitwise operators; xor 32-bit ints by hand.
local function bxor32(a, b)
    local result, bit = 0, 1
    while a > 0 or b > 0 do
        local ba, bb = a % 2, b % 2
        if ba ~= bb then result = result + bit end
        a = (a - ba) / 2
        b = (b - bb) / 2
        bit = bit * 2
    end
    return result
end

local crcTable = {}
do
    for i = 0, 255 do
        local c = i
        for _ = 1, 8 do
            if c % 2 == 1 then
                c = bxor32(0xEDB88320, math.floor(c / 2))
            else
                c = math.floor(c / 2)
            end
        end
        crcTable[i] = c
    end
end

local function crc32(data)
    local crc = 0xFFFFFFFF
    for i = 1, #data do
        crc = bxor32(crcTable[bxor32(crc % 256, data:byte(i))], math.floor(crc / 256))
    end
    return bxor32(crc, 0xFFFFFFFF)
end

local function u16(v)
    return string.char(v % 256, math.floor(v / 256) % 256)
end

local function u32(v)
    return string.char(v % 256,
        math.floor(v / 256) % 256,
        math.floor(v / 65536) % 256,
        math.floor(v / 16777216) % 256)
end

-- Fixed MS-DOS timestamp (the format's earliest value, midnight) so
-- packages are reproducible.
-- The game does not read zip timestamps.
local DOS_TIME, DOS_DATE = 0x0000, 0x0021

-- entries: array of { name = "Muber/<path>", data = string }
local function zipStore(entries)
    local parts, central = {}, {}
    local offset, count = 0, 0
    for _, entry in ipairs(entries) do
        local name, data = entry.name, entry.data
        local crc, size = crc32(data), #data
        local localHeader = u32(0x04034b50) .. u16(20) .. u16(0) .. u16(0)
            .. u16(DOS_TIME) .. u16(DOS_DATE)
            .. u32(crc) .. u32(size) .. u32(size)
            .. u16(#name) .. u16(0) .. name
        parts[#parts + 1] = localHeader .. data
        central[#central + 1] = u32(0x02014b50) .. u16(20) .. u16(20) .. u16(0) .. u16(0)
            .. u16(DOS_TIME) .. u16(DOS_DATE)
            .. u32(crc) .. u32(size) .. u32(size)
            .. u16(#name) .. u16(0) .. u16(0) .. u16(0) .. u16(0) .. u32(0) .. u32(offset)
            .. name
        offset = offset + #localHeader + size
        count = count + 1
    end
    local centralBlob = table.concat(central)
    local endRecord = u32(0x06054b50) .. u16(0) .. u16(0) .. u16(count) .. u16(count)
        .. u32(#centralBlob) .. u32(offset) .. u16(0)
    return table.concat(parts) .. centralBlob .. endRecord
end

-- ---------------------------------------------------------------------------
-- Verification: unzip -t integrity plus exact entry-list equality
-- ---------------------------------------------------------------------------

local function verify(zipPath, expectedNames)
    local expected = {}
    for _, name in ipairs(expectedNames) do expected[name] = true end

    local pipe = assert(io.popen('unzip -t ' .. string.format("%q", zipPath) .. ' 2>&1'))
    local integrity = pipe:read("*a")
    pipe:close()
    assert(integrity:match("No errors detected"), "zip integrity failed:\n" .. integrity)

    pipe = assert(io.popen('unzip -Z1 ' .. string.format("%q", zipPath) .. ' 2>&1'))
    local listed = {}
    for line in pipe:lines() do
        listed[trim(line)] = true
    end
    pipe:close()
    for _, name in ipairs(expectedNames) do
        assert(listed[name], "missing from zip: " .. name)
    end
    for name in pairs(listed) do
        if name ~= "" and not expected[name] then
            error("unexpected file in zip: " .. name)
        end
    end
end

-- ---------------------------------------------------------------------------
-- CHANGELOG section for the packaged version
-- ---------------------------------------------------------------------------

-- Iterate lines exactly, preserving blank lines and handling a missing
-- trailing newline. gmatch("([^\r\n]*)") would emit empty matches between
-- lines, which duplicates blank lines in the extracted notes.
local function eachLine(text, fn)
    local pos = 1
    while pos <= #text do
        local nl = text:find("\n", pos, true)
        local line
        if nl then
            line = text:sub(pos, nl - 1)
            pos = nl + 1
        else
            line = text:sub(pos)
            pos = #text + 1
        end
        fn(line)
    end
end

local function changelogSection(text, ver)
    local lines, inSection, finished = {}, false, false
    eachLine(text, function(line)
        if finished then return end
        line = line:gsub("%s+$", "")
        local heading = line:match("^##+%s*(.-)%s*$")
        if heading then
            if inSection then
                -- Reached the next version's heading: stop here.
                finished = true
            else
                inSection = (heading == ver)
            end
        elseif inSection then
            lines[#lines + 1] = line
        end
    end)
    while #lines > 0 and trim(lines[1]) == "" do table.remove(lines, 1) end
    while #lines > 0 and trim(lines[#lines]) == "" do table.remove(lines) end
    return table.concat(lines, "\n")
end

-- ---------------------------------------------------------------------------
-- Build
-- ---------------------------------------------------------------------------

local entries = {}
-- The TOC itself ships first: the client only recognises a folder as an
-- addon when it finds <AddonName>.toc inside it, and the TOC never lists
-- itself, so deriving the list from tocFiles alone would drop it. A
-- clean build ships a TOC with the Core/Seed.lua line removed, so the
-- client never looks for a file that is not in the zip.
local tocData = readFile(rootDir .. "/Muber.toc")
if not seedBuild then
    local lines = {}
    for line in tocData:gmatch("([^\r\n]+)") do
        if line ~= "Core/Seed.lua" then lines[#lines + 1] = line end
    end
    tocData = table.concat(lines, "\n") .. "\n"
end
entries[#entries + 1] = { name = "Muber/Muber.toc", data = tocData }
for _, path in ipairs(tocFiles) do
    entries[#entries + 1] = { name = "Muber/" .. path, data = readFile(rootDir .. "/" .. path) }
end
-- Media assets are deliberately not listed in the TOC: the Forever client's
-- TOC loader cannot open a non-Lua entry and raises "Couldn't open ..." at
-- every login. The packager ships them explicitly instead, so the
-- runtime SetTexture paths in Core/Constants.lua keep resolving.
for _, path in ipairs({ "Media/Star.tga", "Media/Remove.tga" }) do
    entries[#entries + 1] = { name = "Muber/" .. path, data = readFile(rootDir .. "/" .. path) }
end
for _, name in ipairs({ "README.md", "LICENSE", "NOTICE" }) do
    entries[#entries + 1] = { name = "Muber/" .. name, data = readFile(rootDir .. "/" .. name) }
end

local expected = {}
for _, entry in ipairs(entries) do expected[#expected + 1] = entry.name end
table.sort(expected)

local function ensureDir(dir)
    local probe = io.open(dir .. "/.write-probe", "w")
    if probe then
        probe:close()
        os.remove(dir .. "/.write-probe")
        return
    end
    os.execute('mkdir -p ' .. string.format("%q", dir))
    probe = assert(io.open(dir .. "/.write-probe", "w"), "cannot create output directory: " .. dir)
    probe:close()
    os.remove(dir .. "/.write-probe")
end

ensureDir(outDir)

local zipPath = outDir .. "/Muber-" .. releaseLabel .. ".zip"
local fh = assert(io.open(zipPath, "wb"))
assert(fh:write(zipStore(entries)))
fh:close()
verify(zipPath, expected)

local changelog = readFile(rootDir .. "/CHANGELOG.md")
local notes = changelogSection(changelog, releaseLabel)
if notes == "" and releaseLabel ~= version then
    -- No CHANGELOG section for the exact label (e.g. a -beta tag): fall
    -- back to the base version's section.
    notes = changelogSection(changelog, version)
end
if notes ~= "" then
    local nh = assert(io.open(outDir .. "/release-notes.md", "wb"))
    nh:write(notes, "\n")
    nh:close()
    print("release notes: " .. outDir .. "/release-notes.md")
end

print(string.format("packaged version %s (release %s): %d files -> %s%s",
    version, releaseLabel, #entries, zipPath, seedBuild and " [SEED BUILD]" or ""))