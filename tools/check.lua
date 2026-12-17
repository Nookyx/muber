-- Muber static checks.
--
-- 1. parse:        every TOC file compiles (Lua 5.1 syntax)
-- 2. toc/modules:  every TOC file except Core/Module.lua and Muber.lua
--                  declares exactly one NS.Module whose name matches its
--                  path, and every dependency appears earlier in the TOC
-- 3. load-time API: all files run in a sandbox env; reading a live WoW API
--                  global during file load is a failure (AGENTS.md rule 3)
-- 4. global writes: only whitelisted globals may be written at load time
-- 5. sizes:         warn at 900 lines, fail at 1400
-- 6. coverage:      every addon .lua file is listed in the TOC and every
--                  TOC entry exists
-- 7. version:       the TOC "## Version:" matches NS.Version in
--                  Core/Constants.lua
-- 8. pkgmeta:       every top-level path is runtime content or listed under
--                  ignore: in .pkgmeta, so CurseForge automatic packaging
--                  can never ship dev-only files
-- 9. em dashes:     no U+2014 in any maintained text file (addon Lua, TOC,
--                  Markdown, YAML, .pkgmeta); the verbatim reference copies
--                  under .agents/skills/**/references/ are excluded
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
    else
        fh:close()
    end
    -- Keep chunks aligned with tocFiles even when a file is missing.
    local chunk, err = loadfile(full, "t", path)
    chunks[#chunks + 1] = chunk
    if not chunk and fh then
        fail("parse error in %s: %s", path, tostring(err))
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
        if not EXEMPT_MODULES[path] then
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
    C_ChatInfo = true, C_Timer = true, C_SpellBook = true, C_FriendList = true,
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
local FAIL_LINES = 1400

for _, path in ipairs(tocFiles) do
    local full = rootDir .. "/" .. path
    local fh = io.open(full, "r")
    if fh then
        local lines = 0
        for _ in fh:lines() do lines = lines + 1 end
        fh:close()
        if lines >= FAIL_LINES then
            fail("%s is %d lines (limit %d)", path, lines, FAIL_LINES)
        elseif lines >= WARN_LINES then
            warn("%s is %d lines (warning at %d)", path, lines, WARN_LINES)
        end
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
        ["Core"] = true, ["Services"] = true, ["UI"] = true,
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
        for _, dir in ipairs({ "Core", "Services", "UI" }) do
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
-- 9. Em-dash scan: U+2014 must not appear in any maintained text file. The
--    verbatim external reference copies under .agents/skills/**/references/
--    are excluded (changing them breaks the verbatim promise); dist/ and
--    .git/ are generated or version-control data.
-- ---------------------------------------------------------------------------

do
    -- U+2014 in UTF-8: E2 80 94.
    local EM_DASH = "\226\128\148"
    local pipe
    if package.config:sub(1, 1) == "\\" then
        pipe = io.popen('dir /s /b "' .. rootDir .. '\\*.lua" "' .. rootDir ..
            '\\*.toc" "' .. rootDir .. '\\*.md" "' .. rootDir .. '\\*.yml" 2>nul')
    else
        pipe = io.popen('(cd "' .. rootDir .. '" && find . -path ./.git -prune -o ' ..
            "-path ./dist -prune -o -path '*/references' -prune -o -type f " ..
            "\\( -name '*.lua' -o -name '*.toc' -o -name '*.md' -o -name '*.yml' " ..
            "-o -name '*.yaml' -o -name '.pkgmeta' \\) -print 2>/dev/null)")
    end
    if pipe then
        for line in pipe:lines() do
            local rel = (line:gsub("^%./", "")):gsub("\\", "/")
            -- Belt-and-braces exclusion for the Windows branch, which cannot
            -- prune: verbatim references and generated dist artifacts.
            if rel ~= "" and not rel:match("/references/") and
                not rel:match("/dist/") and not rel:match("^dist/") then
                local fh = io.open(rootDir .. "/" .. rel, "rb")
                if fh then
                    local content = fh:read("*a")
                    fh:close()
                    local lineNumber = 1
                    for pos = 1, #content do
                        local byte = content:byte(pos)
                        if byte == 10 then lineNumber = lineNumber + 1 end
                        if content:sub(pos, pos + 2) == EM_DASH then
                            fail("%s:%d contains an em dash (U+2014); use a hyphen or rephrase", rel, lineNumber)
                        end
                    end
                end
            end
        end
        pipe:close()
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
print("  em dashes: ok")
print("All checks passed.")
os.exit(0)