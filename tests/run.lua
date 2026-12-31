-- MuberX test runner.
--
-- Derives the production file list from MuberX.toc (the single load-order
-- source of truth), loads every tests/<name>_test.lua against the offline
-- harness, and runs the registered cases. No WoW client, network, or live
-- Blizzard API is involved.
--
-- Usage:
-- lua5.1 tests/run.lua # all tests
-- lua5.1 tests/run.lua "<filter>" # test files whose name contains filter

local scriptPath = (arg and arg[0]) or "tests/run.lua"
local scriptDir = scriptPath:match("^(.*)[/\\][^/\\]*$") or "."
local rootDir = scriptDir .. "/.."

-- Parse MuberX.toc: skip directives and blanks, keep file paths in order.
local function ParseToc(path)
    local files = {}
    local fh = assert(io.open(path, "r"), "cannot open " .. path)
    for line in fh:lines() do
        line = (line:gsub("^%s+", "")):gsub("%s+$", "")
        if line ~= "" and not line:match("^#") then
            files[#files + 1] = line
        end
    end
    fh:close()
    return files
end

-- Discover test files. Plain Lua 5.1 has no glob, so list the directory
-- through the shell (platform-aware) and keep *_test.lua, sorted.
local function ListTestFiles(dir)
    local files = {}
    local pipe
    if package.config:sub(1, 1) == "\\" then
        pipe = io.popen('dir /b "' .. dir .. '\\*_test.lua" 2>nul')
    else
        pipe = io.popen('ls "' .. dir .. '"/*_test.lua 2>/dev/null')
    end
    if pipe then
        for line in pipe:lines() do
            line = (line:gsub("^%s+", "")):gsub("%s+$", "")
            if line ~= "" then files[#files + 1] = line end
        end
        pipe:close()
    end
    table.sort(files)
    return files
end

local tocPath = rootDir .. "/MuberX.toc"
local tocFiles = ParseToc(tocPath)
if #tocFiles == 0 then
    io.stderr:write("no files parsed from " .. tocPath .. "\n")
    os.exit(1)
end

-- Every TOC entry must exist.
for _, path in ipairs(tocFiles) do
    local fh = io.open(rootDir .. "/" .. path, "r")
    if not fh then
        io.stderr:write("TOC file missing: " .. path .. "\n")
        os.exit(1)
    end
    fh:close()
end

local harness = dofile(scriptDir .. "/harness.lua")
harness.tocFiles = tocFiles
harness.rootDir = rootDir

-- Shared test helpers, passed as the second vararg to every test
-- file (local T, H = ...). Files that do not use them keep their
-- single-vararg header unchanged.
local helpersChunk, helpersErr = loadfile(scriptDir .. "/helpers.lua")
if not helpersChunk then
    io.stderr:write("cannot load helpers.lua: " .. tostring(helpersErr) .. "\n")
    os.exit(1)
end
local ok, helpers = pcall(helpersChunk, harness)
if not ok or type(helpers) ~= "table" then
    io.stderr:write("helpers.lua failed to load: " .. tostring(helpers) .. "\n")
    os.exit(1)
end

local filter = arg and arg[1]
local testFiles = ListTestFiles(scriptDir)
local selected = {}
for _, path in ipairs(testFiles) do
    local name = path:match("[^/\\]+$")
    if not filter or name:find(filter, 1, true) then
        selected[#selected + 1] = { Path = path, Name = name }
    end
end

if #selected == 0 then
    io.stderr:write("no test files matched" .. (filter and (" filter: " .. filter) or "") .. "\n")
    os.exit(1)
end

-- Load each test file with the harness passed via varargs.
for _, entry in ipairs(selected) do
    local chunk, err = loadfile(entry.Path)
    if not chunk then
        io.stderr:write("cannot load " .. entry.Name .. ": " .. tostring(err) .. "\n")
        os.exit(1)
    end
    local ok, loadErr = pcall(chunk, harness, helpers)
    if not ok then
        io.stderr:write("error loading " .. entry.Name .. ": " .. tostring(loadErr) .. "\n")
        os.exit(1)
    end
end

-- Test names are unique: a duplicate registration is a copied block,
-- not coverage. Refuse to run, so a copy cannot hide behind a green suite.
local seen = {}
for _, test in ipairs(harness.tests) do
    if seen[test.Name] then
        io.stderr:write("duplicate test name: " .. test.Name .. "\n")
        os.exit(1)
    end
    seen[test.Name] = true
end

-- Run.
local passed, failed = 0, 0
local failures = {}
for _, test in ipairs(harness.tests) do
    local ok, err = pcall(test.Fn)
    if ok then
        passed = passed + 1
        print(string.format(" ok %s", test.Name))
    else
        failed = failed + 1
        failures[#failures + 1] = { Name = test.Name, Err = tostring(err) }
        print(string.format(" FAIL %s", test.Name))
    end
end

if #failures > 0 then
    print("")
    for _, failure in ipairs(failures) do
        print("FAIL: " .. failure.Name)
        print(" " .. (failure.Err:gsub("\n", "\n ")))
    end
end

print(string.format("%d passed, %d failed", passed, failed))
os.exit(failed > 0 and 1 or 0)