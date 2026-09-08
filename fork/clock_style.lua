-- Preserve the private fork's v1.5 clock typography while allowing newer
-- clock modes to remain implemented by the upstream module.

local Font     = require("ui/font")
local ForkFont = require("fork/font")

local M = {}
local face_cache = {}

local function tryFace(name, size)
    local key = name .. ":" .. tostring(size)
    local cached = face_cache[key]
    if cached ~= nil then return cached or nil end
    local ok, face = pcall(Font.getFace, Font, name, size)
    face_cache[key] = ok and face or false
    return ok and face or nil
end

function M.baseMetrics(Screen)
    return {
        clock_w = Screen:scaleBySize(60),
        clock_fs = Screen:scaleBySize(52),
        date_h = Screen:scaleBySize(20),
        date_gap = Screen:scaleBySize(14),
        date_fs = Screen:scaleBySize(14),
        battery_fs = Screen:scaleBySize(10),
    }
end

function M.digitalFace(size)
    return tryFace("SundayMarket", size)
        or Font:getFace("smallinfofont", size)
end

function M.dateFace(text, size)
    if ForkFont.containsThai(text) then
        return ForkFont.faceForText(text, size, "smallinfofont")
    end
    return tryFace("SundayMarket-Script", size)
        or Font:getFace("smallinfofont", size)
end

function M.batteryFace(size)
    return Font:getFace("smallinfofont", size)
end

function M.reset()
    face_cache = {}
end

return M
