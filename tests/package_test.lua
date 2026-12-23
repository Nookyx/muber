-- Release packaging tests.
--
-- The release zip is the artifact players install: WoW only lists a folder
-- as an addon when it finds <AddonName>.toc inside it, so the packaged zip
-- must contain Muber/Muber.toc at its root, next to every file the TOC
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

    local zipPath = outDir .. "/Muber-" .. label .. ".zip"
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
    T.ok(names["Muber/Muber.toc"],
        "Muber/Muber.toc is missing from the release zip; "
        .. "the client would not list the addon at all")
end)

T.test("release zip contains every TOC-listed file under Muber/", function()
    local names = packageAndListEntries("0.0.0-test")
    for _, path in ipairs(T.tocFiles) do
        T.ok(names["Muber/" .. path], "missing from release zip: Muber/" .. path)
    end
end)

T.test("release zip contains the bundled media assets", function()
    -- Media is shipped by the packager's explicit list, not the TOC (the
    -- client's TOC loader cannot open a non-Lua entry, MUB-61), so the zip
    -- must carry the icons or the star and remove icon would not render.
    local names = packageAndListEntries("0.0.0-test")
    T.ok(names["Muber/Media/Star.tga"],
        "Media/Star.tga is missing from the release zip; the rating star would not render")
    T.ok(names["Muber/Media/Remove.tga"],
        "Media/Remove.tga is missing from the release zip; the remove icon would not render")
end)

T.test("release zip contains nothing outside the runtime set", function()
    local names = packageAndListEntries("0.0.0-test")
    local expected = {
        ["Muber/Muber.toc"] = true,
        ["Muber/README.md"] = true,
        ["Muber/LICENSE"] = true,
        ["Muber/NOTICE"] = true,
    }
    for _, path in ipairs(T.tocFiles) do
        expected["Muber/" .. path] = true
    end
    -- Media assets ship through the packager's explicit list, not the TOC.
    expected["Muber/Media/Star.tga"] = true
    expected["Muber/Media/Remove.tga"] = true
    for name in pairs(names) do
        T.ok(expected[name], "unexpected file in release zip: " .. name)
    end
end)