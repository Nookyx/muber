-- Release packaging tests.
--
-- The release zip is the artifact players install: WoW only lists a folder
-- as an addon when it finds <AddonName>.toc inside it, so the packaged zip
-- must contain MuberX/MuberX.toc at its root, next to every file the TOC
-- lists. These tests run the real packager (tools/package.lua) into a
-- scratch directory and inspect the zip it produces.

local T = ...

-- Runs the real packager with the given release label into a scratch
-- directory and returns the set of entry names in the produced zip.
-- The scratch directory is removed before returning.
local function packageAndListEntries(label)
    local rootDir = T.rootDir
    local scratch = os.tmpname()
    os.remove(scratch) -- some platforms reserve the name; we only want the path
    local outDir = scratch .. ".out"

    local cmd = string.format("lua5.1 %q %q %q 2>&1",
        rootDir .. "/tools/package.lua", outDir, label)
    local pipe = assert(io.popen(cmd))
    local output = pipe:read("*a")
    pipe:close()
    T.ok(output:find("packaged version", 1, true),
        "packager did not succeed: " .. output)

    local zipPath = outDir .. "/MuberX-" .. label .. ".zip"
    pipe = assert(io.popen(string.format("unzip -Z1 %q 2>&1", zipPath)))
    local names = {}
    for line in pipe:lines() do
        line = (line:gsub("^%s+", "")):gsub("%s+$", "")
        if line ~= "" then names[line] = true end
    end
    pipe:close()

    os.execute(string.format("rm -rf %q %q", scratch, outDir))
    return names
end

T.test("release zip contains the TOC at the addon root", function()
    local names = packageAndListEntries("0.0.0-test")
    T.ok(names["MuberX/MuberX.toc"],
        "MuberX/MuberX.toc is missing from the release zip; "
        .. "the client would not list the addon at all")
end)

T.test("release zip contains every TOC-listed file under MuberX/, minus the seed module", function()
    -- Clean builds strip Core/Seed.lua (and its TOC line): the seed
    -- module ships only in seed builds, never in a published release.
    local names = packageAndListEntries("0.0.0-test")
    for _, path in ipairs(T.tocFiles) do
        if path ~= "Core/Seed.lua" then
            T.ok(names["MuberX/" .. path], "missing from release zip: MuberX/" .. path)
        end
    end
    T.ok(not names["MuberX/Core/Seed.lua"], "a clean release zip never carries Core/Seed.lua")
end)

T.test("the packaged TOC of a clean build omits Core/Seed.lua", function()
    local rootDir = T.rootDir
    local scratch = os.tmpname()
    os.remove(scratch)
    local outDir = scratch .. ".out"
    local cmd = string.format("lua5.1 %q %q %q 2>&1",
        rootDir .. "/tools/package.lua", outDir, "0.0.0-test")
    local pipe = assert(io.popen(cmd))
    local output = pipe:read("*a")
    pipe:close()
    T.ok(output:find("packaged version", 1, true), "packager did not succeed: " .. output)
    pipe = assert(io.popen(string.format("unzip -p %q MuberX/MuberX.toc 2>&1", outDir .. "/MuberX-0.0.0-test.zip")))
    local toc = pipe:read("*a")
    pipe:close()
    os.execute(string.format("rm -rf %q %q", scratch, outDir))
    T.ok(not toc:find("Core/Seed.lua", 1, true), "the shipped TOC never lists Core/Seed.lua")
end)

T.test("release zip contains the bundled media assets", function()
    -- Media is shipped by the packager's explicit list, not the TOC (the
    -- client's TOC loader cannot open a non-Lua entry), so the zip
    -- must carry the portal art.
    local names = packageAndListEntries("0.0.0-test")
    T.ok(not names["MuberX/Media/Star.tga"], "the rating star is an atlas now; Star.tga must not ship")
    T.ok(not names["MuberX/Media/Remove.tga"], "the remove icon is an atlas now; Remove.tga must not ship")
    T.ok(names["MuberX/Media/MuberXPortal.tga"],
        "Media/MuberXPortal.tga is missing from the release zip; the header and addon-list icon would not render")
end)

T.test("release zip contains nothing outside the runtime set", function()
    local names = packageAndListEntries("0.0.0-test")
    local expected = {
        ["MuberX/MuberX.toc"] = true,
        ["MuberX/README.md"] = true,
        ["MuberX/LICENSE"] = true,
        ["MuberX/NOTICE"] = true,
    }
    for _, path in ipairs(T.tocFiles) do
        if path ~= "Core/Seed.lua" then expected["MuberX/" .. path] = true end
    end
    -- Media assets ship through the packager's explicit list, not the TOC.
    expected["MuberX/Media/MuberXPortal.tga"] = true
    for name in pairs(names) do
        T.ok(expected[name], "unexpected file in release zip: " .. name)
    end
end)

-- Seed builds: the dev-only tools/seed-build switch file keeps
-- Core/Seed.lua in the package, but only for prerelease versions.
-- The switch file is created for these tests and always removed
-- again, so the working tree returns to the clean default.
local function withSeedBuildSwitch(fn)
    local switch = T.rootDir .. "/tools/seed-build"
    local fh = assert(io.open(switch, "w"))
    fh:write("seed build\n")
    fh:close()
    local ok, err = pcall(fn)
    os.remove(switch)
    if not ok then error(err) end
end

T.test("a seed build keeps Core/Seed.lua for a prerelease version", function()
    withSeedBuildSwitch(function()
        local names = packageAndListEntries("0.0.0-test")
        T.ok(names["MuberX/Core/Seed.lua"], "a seed build carries Core/Seed.lua")
    end)
end)

T.test("a seed build for a final version is refused", function()
    withSeedBuildSwitch(function()
        local rootDir = T.rootDir
        local scratch = os.tmpname()
        os.remove(scratch)
        local outDir = scratch .. ".out"
        local cmd = string.format("lua5.1 %q %q %q 2>&1",
            rootDir .. "/tools/package.lua", outDir, "0.0.0")
        local pipe = assert(io.popen(cmd))
        local output = pipe:read("*a")
        pipe:close()
        os.execute(string.format("rm -rf %q %q", scratch, outDir))
        T.ok(not output:find("packaged version", 1, true),
            "a final version with the seed switch on must not package")
        T.ok(output:find("seed code must never ship in a final release", 1, true),
            "the refusal names the seed rule: " .. output)
    end)
end)