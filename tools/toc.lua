-- Shared TOC and seed-build helpers for the tools (check.lua and
-- package.lua). One parser, one prerelease rule, one seed-switch
-- probe, so the gates cannot drift apart on what the TOC says.
--
-- Usage: local Toc = dofile("tools/toc.lua")
--
-- Lua 5.1 only.

local Toc = {}

local function trim(s)
    return (s:gsub("^%s+", "")):gsub("%s+$", "")
end

-- Parse a .toc file: returns the file list in TOC order (duplicates
-- dropped after their first occurrence and reported separately),
-- the first ## Version: value, and the list of duplicate entries.
-- First-version-wins and first-occurrence-wins match the packager's
-- semantics; check.lua reports duplicates instead of silently
-- accepting them.
function Toc.ParseToc(path)
    local files, duplicates = {}, {}
    local version = nil
    local seen = {}
    local fh = assert(io.open(path, "r"), "cannot open " .. path)
    for line in fh:lines() do
        line = trim(line)
        local v = line:match("^##%s*Version:%s*(%S+)")
        if v then
            if not version then version = v end
        elseif line ~= "" and not line:match("^#") then
            if seen[line] then
                duplicates[#duplicates + 1] = line
            else
                seen[line] = true
                files[#files + 1] = line
            end
        end
    end
    fh:close()
    return files, version, duplicates
end

-- A prerelease version carries a dash suffix (e.g. a beta number);
-- finals do not. The single rule both gates use for seed builds.
function Toc.IsPrerelease(version)
    return type(version) == "string" and version:find("-", 1, true) ~= nil
end

-- The dev-only tools/seed-build switch file keeps Core/Seed.lua in
-- a package. The switch itself is never packaged.
function Toc.SeedBuildOn(rootDir)
    local fh = io.open(rootDir .. "/tools/seed-build", "r")
    if fh then fh:close() return true end
    return false
end

return Toc
