-- Muber static checks.
--
-- 1. parse:        every Lua TOC file compiles (Lua 5.1 syntax); a non-Lua
--                  entry is a failure (the client cannot open it, MUB-61)
-- 2. toc/modules:  every Lua TOC file except Core/Module.lua and Muber.lua
--                  declares exactly one NS.Module whose name matches its
--                  path, and every dependency appears earlier in the TOC
-- 3. load-time API: all files run in a sandbox env; reading a live WoW API
--                  global during file load is a failure (AGENTS.md rule 3)
-- 4. global writes: only whitelisted globals may be written at load time
-- 5. sizes:         warn at 900 lines, fail at 1600 (TOC files and tests)
-- 6. coverage:      every addon .lua file is listed in the TOC and every
--                  TOC entry exists
-- 7. version:       the TOC "## Version:" matches NS.Version in
--                  Core/Constants.lua
-- 8. pkgmeta:       every top-level path is runtime content or listed under
--                  ignore: in .pkgmeta, so CurseForge automatic packaging
--                  can never ship dev-only files
-- 9. seeds:         the /run seed lines in the muber-playtest skill
-- 10. seed gate:    SeedBuild switch only on prerelease versions
-- 11. draw layers:  CreateTexture literal layers must be real draw
--                  layers (BACKGROUND/BORDER/ARTWORK/HIGHLIGHT/OVERLAY/
--                  TOOLTIP); "PUSHED" and friends error on the client
--
-- Usage: lua5.1 tools/check.lua   (run from anywhere; paths resolve from the script)

local scriptPath = (arg and arg[0]) or "tools/check.lua"
local scriptDir = scriptPath:match("^(.*)[/\\][^/\\]*$") or "."
local rootDir = scriptDir .. "/.."

local failures = {}
local warnings = {}

local function fail(fmt, ...) failures[#failures + 1] = string.format(fmt, ...) end
local function warn(fmt, ...) warnings[#warnings + 1] = string.format(fmt, ...) end

-- ---------------------------------------------------------------------------
-- TOC parsing
-- ---------------------------------------------------------------------------

local tocFiles = {}
local tocSet = {}
local tocVersion
do
    local path = rootDir .. "/Muber.toc"
    local fh = assert(io.open(path, "r"), "cannot open " .. path)
    for line in fh:lines() do
        line = (line:gsub("^%s+", "")):gsub("%s+$", "")
        local version = line:match("^##%s*Version:%s*(%S+)")
        if version then
            tocVersion = version
        end
        if line ~= "" and not line:match("^#") then
            tocFiles[#tocFiles + 1] = line
            tocSet[line] = #tocFiles
        end
    end
    fh:close()
end

if #tocFiles == 0 then
    fail("no files parsed from Muber.toc")
end

-- ---------------------------------------------------------------------------
-- 1. Parse check
-- ---------------------------------------------------------------------------

local chunks = {}
for _, path in ipairs(tocFiles) do
    local full = rootDir .. "/" .. path
    local fh = io.open(full, "r")
    if not fh then
        fail("TOC file missing: %s", path)
        chunks[#chunks + 1] = false
    elseif not path:match("%.lua$") then
        -- The Forever client's TOC loader cannot open a non-Lua entry: a
        -- media asset listed here raises "Couldn't open ..." at every login
        -- (MUB-61). Media ships through tools/package.lua instead, so the
        -- TOC stays Lua-only.
        fh:close()
        fail("non-Lua TOC entry, the client cannot open it (MUB-61): %s", path)
        chunks[#chunks + 1] = false
    else
        fh:close()
        local chunk, err = loadfile(full, "t", path)
        chunks[#chunks + 1] = chunk or false
        if not chunk then
            fail("parse error in %s: %s", path, tostring(err))
        end
    end
end

-- ---------------------------------------------------------------------------
-- 2. TOC vs NS.Module declarations
-- ---------------------------------------------------------------------------

local EXEMPT_MODULES = { ["Core/Module.lua"] = true, ["Muber.lua"] = true }

local function PathToModuleName(path)
    return (path:match("^(.*)%.lua$") or path):gsub("/", ".")
end

do
    local declaredNames = {}   -- module name -> toc index
    for index, path in ipairs(tocFiles) do
        declaredNames[PathToModuleName(path)] = index
    end

    for index, path in ipairs(tocFiles) do
        if not EXEMPT_MODULES[path] and path:match("%.lua$") then
            local full = rootDir .. "/" .. path
            local fh = io.open(full, "r")
            if fh then
                local source = fh:read("*a")
                fh:close()

                local count = 0
                for _ in source:gmatch("NS%.Module%s*%(") do count = count + 1 end
                if count ~= 1 then
                    fail("%s declares %d NS.Module calls (expected exactly 1)", path, count)
                else
                    local args = source:match("NS%.Module%s*%(([^)]*)%)")
                    if not args then
                        fail("%s: cannot read NS.Module arguments", path)
                    else
                        local name = args:match('^%s*"([^"]+)"')
                        local expected = PathToModuleName(path)
                        if name ~= expected then
                            fail("%s declares module %q (expected %q)", path, tostring(name), expected)
                        end

                        local depBlock = args:match("{([^}]*)}")
                        if not depBlock then
                            fail("%s: NS.Module has no dependency table", path)
                        else
                            for dep in depBlock:gmatch('"([^"]+)"') do
                                local depIndex = declaredNames[dep]
                                if not depIndex then
                                    fail("%s depends on unknown module %q", path, dep)
                                elseif depIndex >= index then
                                    fail("%s depends on %q which is not earlier in the TOC", path, dep)
                                end
                            end
                        end
                    end
                end
            end
        end
    end
end

-- ---------------------------------------------------------------------------
-- 3+4. Load-time API access and global writes, via sandbox execution
-- ---------------------------------------------------------------------------

-- Globals that read live state or touch the live UI. Production code may
-- only reach these from inside functions, never during file load.
local FORBIDDEN = {
    UnitName = true, UnitFullName = true, UnitClass = true, UnitFactionGroup = true,
    GetRealmName = true, GetNormalizedRealmName = true,
    GetZoneText = true, GetSubZoneText = true, GetRealZoneText = true,
    GetTime = true, time = true,
    GetChannelName = true, GetChannelList = true,
    InCombatLockdown = true,
    DEFAULT_CHAT_FRAME = true, ChatFrame_RemoveChannel = true,
    JoinChannelByName = true, JoinTemporaryChannel = true,
    C_ChatInfo = true, C_Timer = true, C_SpellBook = true,
    NUM_CHAT_WINDOWS = true, UIParent = true, GameTooltip = true,
    issecretvalue = true, IsSpellKnown = true, IsPlayerSpell = true, Enum = true,
}

-- Bare global writes allowed at load time: the two slash-command bindings
-- and the addon namespace itself (_G.Muber = NS). SlashCmdList.MUBER is a
-- write into a stubbed table, not a bare global write.
local ALLOWED_WRITES = { Muber = true, SLASH_MUBER1 = true, SLASH_MUBER2 = true }

local violations = {}
local loadErrors = {}
do
    local currentFile = nil
    local env = {}
    local realG = _G

    local function record(kind, name)
        violations[#violations + 1] = { File = currentFile or "?", Kind = kind, Name = name }
    end

    local mt = {}
    function mt.__index(t, key)
        if FORBIDDEN[key] then
            record("load-time API access", key)
            return nil
        end
        return realG[key]
    end
    function mt.__newindex(t, key, value)
        if not ALLOWED_WRITES[key] then
            record("global write", key)
        end
        rawset(t, key, value)
    end

    -- Stubs so load-time wiring (Muber.lua's frame, Commands.lua's
    -- SlashCmdList) runs without live APIs.
    rawset(env, "_G", env)
    rawset(env, "SlashCmdList", {})
    local function DummyObject()
        return setmetatable({}, { __index = function() return function() end end })
    end
    rawset(env, "CreateFrame", function() return DummyObject() end)

    setmetatable(env, mt)
    for i, path in ipairs(tocFiles) do
        currentFile = path
        local chunk = chunks[i]
        if chunk then
            setfenv(chunk, env)
            local ok, err = pcall(chunk, "Muber")
            if not ok then
                loadErrors[#loadErrors + 1] = { File = path, Err = tostring(err) }
            end
        end
    end
    currentFile = nil
    setmetatable(env, nil)
end

for _, violation in ipairs(violations) do
    fail("%s: %s (%s)", violation.File, violation.Kind, violation.Name)
end
for _, entry in ipairs(loadErrors) do
    fail("load error in %s: %s", entry.File, entry.Err)
end

-- ---------------------------------------------------------------------------
-- 5. Size checks
-- ---------------------------------------------------------------------------

local WARN_LINES = 900
-- MainFrame.lua is the single UI frame and grows with every tab; 1600
-- gives that growth headroom. If it climbs past 1600 the response is to
-- split a tab into its own file, not to raise the cap again.
local FAIL_LINES = 1600

local function CheckSize(displayPath, fullPath)
    local fh = io.open(fullPath, "r")
    if not fh then return end
    local lines = 0
    for _ in fh:lines() do lines = lines + 1 end
    fh:close()
    if lines >= FAIL_LINES then
        fail("%s is %d lines (limit %d)", displayPath, lines, FAIL_LINES)
    elseif lines >= WARN_LINES then
        warn("%s is %d lines (warning at %d)", displayPath, lines, WARN_LINES)
    end
end

for _, path in ipairs(tocFiles) do
    if path:match("%.lua$") then
        CheckSize(path, rootDir .. "/" .. path)
    end
end

-- Test files are not TOC-listed, so the loop above never saw them and a
-- test file grew past every production file before anything flagged it.
-- They get the same warn/fail: the response to a warning is to split the
-- file by area on the next touch, not to raise the cap.
do
    local pipe
    if package.config:sub(1, 1) == "\\" then
        pipe = io.popen('dir /b "' .. rootDir .. '\\tests\\*.lua" 2>nul')
    else
        pipe = io.popen('(cd "' .. rootDir .. '/tests" && ls *.lua 2>/dev/null)')
    end
    if pipe then
        for line in pipe:lines() do
            line = (line:gsub("^%s+", "")):gsub("%s+$", "")
            if line ~= "" and line:match("%.lua$") then
                CheckSize("tests/" .. line, rootDir .. "/tests/" .. line)
            end
        end
        pipe:close()
    end
end

-- ---------------------------------------------------------------------------
-- 6. Coverage: addon files vs TOC
-- ---------------------------------------------------------------------------

local function ListAddonFiles()
    local files = {}
    local pipe
    if package.config:sub(1, 1) == "\\" then
        pipe = io.popen('(dir /s /b "' .. rootDir .. '\\Core\\*.lua" "' .. rootDir ..
            '\\Services\\*.lua" "' .. rootDir .. '\\UI\\*.lua" 2>nul & dir /b "' ..
            rootDir .. '\\*.lua" 2>nul)')
    else
        pipe = io.popen('(cd "' .. rootDir .. '" && find Core Services UI -name "*.lua" 2>/dev/null; ' ..
            'ls *.lua 2>/dev/null)')
    end
    if pipe then
        for line in pipe:lines() do
            line = (line:gsub("^%s+", "")):gsub("%s+$", ""):gsub("\\", "/")
            -- Strip any leading ./ and the root prefix so entries match TOC paths.
            line = line:gsub("^%./", "")
            line = line:gsub("^" .. rootDir:gsub("([^%w])", "%%%1") .. "/+", "")
            if line ~= "" and line:match("%.lua$") then
                files[#files + 1] = line
            end
        end
        pipe:close()
    end
    table.sort(files)
    return files
end

do
    local seen = {}
    for _, path in ipairs(ListAddonFiles()) do
        if not seen[path] then
            seen[path] = true
            if not tocSet[path] then
                fail("addon file not listed in Muber.toc: %s", path)
            end
        end
    end
end

-- ---------------------------------------------------------------------------
-- 7. Version sync: TOC "## Version:" vs Core/Constants.lua NS.Version
-- ---------------------------------------------------------------------------

do
    local fh = io.open(rootDir .. "/Core/Constants.lua", "r")
    if fh then
        local source = fh:read("*a")
        fh:close()
        local constVersion = source:match('NS%.Version%s*=%s*"([^"]+)"')
        if not tocVersion then
            fail("Muber.toc has no ## Version: line")
        elseif not constVersion then
            fail("Core/Constants.lua has no NS.Version assignment")
        elseif tocVersion ~= constVersion then
            fail("version mismatch: Muber.toc says %s but Core/Constants.lua says %s", tocVersion, constVersion)
        end
    end
end

-- ---------------------------------------------------------------------------
-- 8. pkgmeta coverage: CurseForge's webhook packages the repository and
--    ships everything not listed under ignore: in .pkgmeta. Fail when a
--    top-level path is neither runtime content nor explicitly ignored, so
--    dev-only files can never leak into a distributed package.
-- ---------------------------------------------------------------------------

do
    local RUNTIME_TOP = {
        ["Core"] = true, ["Services"] = true, ["UI"] = true, ["Media"] = true,
        ["Muber.toc"] = true, ["Muber.lua"] = true,
        ["README.md"] = true, ["LICENSE"] = true, ["NOTICE"] = true,
        ["CHANGELOG.md"] = true, [".pkgmeta"] = true,
    }

    local fh = io.open(rootDir .. "/.pkgmeta", "r")
    if not fh then
        fail(".pkgmeta is missing; CurseForge automatic packaging needs it")
    else
        local source = fh:read("*a")
        fh:close()

        local ignored = {}
        local inIgnore = false
        for line in source:gmatch("([^\r\n]+)") do
            local stripped = (line:gsub("^%s+", "")):gsub("%s+$", "")
            if stripped:match("^ignore:%s*$") then
                inIgnore = true
            elseif inIgnore then
                local entry = stripped:match("^-%s+(.+)$")
                if entry then
                    ignored[(entry:gsub("^%s+", "")):gsub("%s+$", "")] = true
                elseif stripped:sub(1, 1) ~= "-" and stripped:match("^%S") then
                    inIgnore = false
                end
            end
        end

        if not ("\n" .. source):match("\npackage%-as:%s*%S+") then
            fail(".pkgmeta has no package-as: directive")
        end
        for _, dir in ipairs({ "Core", "Services", "UI", "Media" }) do
            if ignored[dir] then
                fail(".pkgmeta ignores runtime directory %s", dir)
            end
        end

        local pipe
        if package.config:sub(1, 1) == "\\" then
            pipe = io.popen('dir /b /a "' .. rootDir .. '" 2>nul')
        else
            pipe = io.popen('ls -A "' .. rootDir .. '" 2>/dev/null')
        end
        if pipe then
            local names = {}
            for line in pipe:lines() do
                line = (line:gsub("^%s+", "")):gsub("%s+$", ""):gsub("\\", "/")
                if line ~= "" and line ~= "." and line ~= ".." and line ~= ".git" then
                    names[#names + 1] = line
                end
            end
            pipe:close()
            table.sort(names)
            for _, name in ipairs(names) do
                if not RUNTIME_TOP[name] and not ignored[name] then
                    fail("top-level path is neither runtime content nor ignored in .pkgmeta: %s", name)
                end
            end
        end
    end
end

-- ---------------------------------------------------------------------------
-- 9. Playtest seed lines (tools/seedlines.lua is the single source of truth)
-- ---------------------------------------------------------------------------
-- The /run seed set is generated, never hand-typed: tools/seedlines.lua
-- owns the data and renders the lines, playtest writeups paste its
-- output, and this check proves (a) the SKILL.md copy is byte-identical
-- to the generator, (b) every line fits the 255-char chat cap and
-- parses, and (c) executing the lines in a sandbox builds exactly the
-- seeded state. A brace typo or a drifted copy fails the gate here,
-- not in chat.

do
    local generatorPath = rootDir .. "/tools/seedlines.lua"
    local buildLines = loadfile(generatorPath)
    if not buildLines then
        fail("seed generator not found or unparseable: %s", generatorPath)
    else
        local ok, produce = pcall(buildLines)
        if not ok or type(produce) ~= "function" then
            fail("seed generator did not produce a builder: %s", tostring(produce))
        else
            local lines = produce()
            for index, line in ipairs(lines) do
                if line:sub(1, 5) ~= "/run " then
                    fail("generated seed line %d does not start with /run", index)
                end
                if #line > 255 then
                    fail("generated seed line %d is %d chars, over the 255-char chat cap", index, #line)
                end
                if not loadstring(line:sub(6)) then
                    fail("generated seed line %d does not parse as Lua 5.1: %s", index, line)
                end
            end
            local skillPath = rootDir .. "/.agents/skills/muber-playtest/SKILL.md"
            local fh = io.open(skillPath, "r")
            if not fh then
                fail("playtest skill not found: %s", skillPath)
            else
                local documented = {}
                for line in fh:lines() do
                    if line:sub(1, 5) == "/run " then documented[#documented + 1] = line end
                end
                fh:close()
                if #documented ~= #lines then
                    fail("playtest skill carries %d /run seed lines, the generator produces %d", #documented, #lines)
                else
                    for index, line in ipairs(lines) do
                        if documented[index] ~= line then
                            fail("playtest skill seed line %d differs from the generator output (regenerate: lua5.1 tools/seedlines.lua)", index)
                        end
                    end
                end
            end
            -- Execute the generated lines in a sandbox and prove the
            -- seeded state: parseable is not enough, the data itself
            -- must land (keys, zones, request combinations).
            local sandbox = setmetatable({
                Muber = { State = { listings = {} }, UI = { Refresh = function() end } },
                MuberDB = {},
                time = function() return 12345 end,
            }, { __index = _G })
            local ran = true
            for _, line in ipairs(lines) do
                local chunk = loadstring(line:sub(6))
                if not chunk or not pcall(setfenv(chunk, sandbox)) then ran = false; break end
            end
            if not ran then
                fail("generated seed lines do not execute cleanly in a sandbox")
            else
                local listings = sandbox.Muber.State.listings
                local count = 0
                for _ in pairs(listings) do count = count + 1 end
                if count ~= 14 then fail("seeded listings: %d, expected 14", count) end
                if not (listings["aaaaaaaaaaaabbbbbbbbbbbb"] and listings["aaaaaaaaaaaabbbbbbbbbbbb"].zone == "Stranglethorn Vale") then
                    fail("seeded AAAA listing zone is not Stranglethorn Vale")
                end
                if not (listings["freyjafrost"] and listings["freyjafrost"].prices.TB == 0) then
                    fail("seeded Freyja listing lost its free TB price")
                end
                local presenceCount = 0
                for _ in pairs(sandbox.Muber.State.presence) do presenceCount = presenceCount + 1 end
                if presenceCount ~= 2 then fail("seeded presence entries: %d, expected 2", presenceCount) end
                if #sandbox.MuberDB.incoming ~= 7 then
                    fail("seeded incoming requests: %d, expected 7 (all price/eats combinations plus the worst-case row)", #sandbox.MuberDB.incoming)
                end
                if #sandbox.MuberDB.outgoing ~= 2 then
                    fail("seeded outgoing requests: %d, expected 2", #sandbox.MuberDB.outgoing)
                end
            end
        end
    end
end

-- ---------------------------------------------------------------------------
-- 10. Seed build switch: seed code only in prereleases
-- ---------------------------------------------------------------------------
-- The dev-only tools/seed-build switch file keeps Core/Seed.lua in
-- the package; tools/package.lua enforces the same rule at build
-- time. This gate catches a switch left on for a final version
-- before any tag: seed code must never ship in a non-prerelease
-- release. The switch file is never packaged itself.
do
    local seedOn = false
    local fh = io.open(rootDir .. "/tools/seed-build", "r")
    if fh then fh:close() seedOn = true end
    if seedOn and not (tocVersion and tocVersion:find("-", 1, true)) then
        fail("tools/seed-build is present for non-prerelease version %s: seed code must never ship in a final release", tostring(tocVersion))
    end
    if seedOn then
        local found = false
        for _, path in ipairs(tocFiles) do if path == "Core/Seed.lua" then found = true end end
        if not found then fail("tools/seed-build is present but Muber.toc does not list Core/Seed.lua") end
    end
end

-- ---------------------------------------------------------------------------
-- 11. Draw layers: CreateTexture second arguments are a closed set
-- ---------------------------------------------------------------------------
-- The client rejects an unknown draw layer at call time (the "PUSHED"
-- Modern crash). A text scan catches literal layers in every TOC file
-- before tests run; the harness rejects the same call at runtime, so a
-- non-literal layer still fails the test suite instead of shipping.
do
    local VALID_DRAW_LAYERS = {
        BACKGROUND = true, BORDER = true, ARTWORK = true,
        HIGHLIGHT = true, OVERLAY = true, TOOLTIP = true,
    }
    for _, path in ipairs(tocFiles) do
        if path:match("%.lua$") then
            local fh = io.open(rootDir .. "/" .. path, "r")
            if fh then
                local lineno = 0
                for line in fh:lines() do
                    lineno = lineno + 1
                    for layer in line:gmatch("CreateTexture%s*%(%s*[^,]+,%s*\"([^\"]+)\"") do
                        if not VALID_DRAW_LAYERS[layer] then
                            fail("%s:%d: CreateTexture draw layer %q is not a real layer (valid: BACKGROUND, BORDER, ARTWORK, HIGHLIGHT, OVERLAY, TOOLTIP)", path, lineno, layer)
                        end
                    end
                end
                fh:close()
            end
        end
    end
end

-- ---------------------------------------------------------------------------
-- Report
-- ---------------------------------------------------------------------------

print("Muber static checks")
print(string.format("  files: %d in TOC", #tocFiles))

if #warnings > 0 then
    for _, message in ipairs(warnings) do
        print("  WARN  " .. message)
    end
end

if #failures > 0 then
    for _, message in ipairs(failures) do
        print("  FAIL  " .. message)
    end
    print(string.format("%d check(s) failed", #failures))
    os.exit(1)
end

print("  parse: ok")
print("  toc/modules: ok")
print("  load-time API: ok")
print("  global writes: ok")
print("  sizes: ok")
print("  coverage: ok")
print("  version sync: ok")
print("  pkgmeta coverage: ok")
print("  seed lines: ok")
print("  seed build gate: ok")
print("All checks passed.")
os.exit(0)