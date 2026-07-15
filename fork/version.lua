-- Fork release version parsing and comparison.
--
-- Supported forms:
--   2.1
--   2.1.0
--   v2.1.0-fork.3
-- Non-fork suffixes are ignored after the numeric upstream version.

local M = {}

function M.parse(value)
    if type(value) ~= "string" then return nil end
    local normalized = value:match("^%s*[vV]?(.-)%s*$")
    if not normalized or normalized == "" then return nil end

    local major, minor, patch, revision = normalized:match(
        "^(%d+)%.(%d+)%.(%d+)%-fork%.(%d+)$"
    )
    if not major then
        major, minor, patch = normalized:match("^(%d+)%.(%d+)%.(%d+)")
        revision = 0
    end
    if not major then
        major, minor = normalized:match("^(%d+)%.(%d+)")
        patch, revision = 0, 0
    end
    if not major then return nil end

    return {
        major         = tonumber(major),
        minor         = tonumber(minor),
        patch         = tonumber(patch) or 0,
        fork_revision = tonumber(revision) or 0,
        raw            = value,
    }
end

function M.compare(a, b)
    local pa, pb = M.parse(a), M.parse(b)
    if not pa and not pb then return 0 end
    if not pa then return -1 end
    if not pb then return 1 end

    for _, key in ipairs({ "major", "minor", "patch", "fork_revision" }) do
        if pa[key] < pb[key] then return -1 end
        if pa[key] > pb[key] then return 1 end
    end
    return 0
end

function M.isGreater(a, b)
    return M.compare(a, b) > 0
end

return M
