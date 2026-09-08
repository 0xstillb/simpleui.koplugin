local Version = dofile("fork/version.lua")

local function eq(actual, expected, label)
    if actual ~= expected then
        error(string.format("%s: expected %s, got %s", label, tostring(expected), tostring(actual)))
    end
end

eq(Version.compare("v2.1.1-fork.2", "v2.1.1-fork.1"), 1, "fork revision")
eq(Version.compare("v2.2.0-fork.1", "v2.1.9-fork.99"), 1, "upstream first")
eq(Version.compare("2.1", "v2.1.0-fork.0"), 0, "short upstream version")
eq(Version.compare("v2.1.0-fork.1", "v2.2.0"), -1, "older upstream loses")
eq(Version.compare("invalid", "2.1.0"), -1, "invalid version")
eq(Version.isGreater("v2.1.1-fork.2", "2.1.1-fork.1"), true, "isGreater")

print("fork version tests passed")
