-- Script-aware UI font selection for the private Thai fork.

local Font = require("ui/font")

local M = {}
local _thai_font = nil -- nil = unresolved, false = unavailable

local THAI_FONT_CANDIDATES = {
    "NotoSansThai-Regular.ttf",
    "Sarabun-Regular.ttf",
    "Maitree-Regular.ttf",
}

local function _containsThai(text)
    if type(text) ~= "string" then return false end
    -- Thai U+0E00..U+0E7F encodes as E0 B8/B9 80..BF in UTF-8.
    return text:find("\224[\184\185][\128-\191]") ~= nil
end

local function _isThaiLocale()
    local language = G_reader_settings and G_reader_settings:readSetting("language")
    return type(language) == "string" and language:lower():match("^th") ~= nil
end

local function _resolveThaiFont()
    if _thai_font ~= nil then return _thai_font or nil end
    _thai_font = false

    local ok, FontList = pcall(require, "fontlist")
    if not ok or not FontList then return nil end
    local fonts = FontList:getFontList() or {}
    for _, candidate in ipairs(THAI_FONT_CANDIDATES) do
        for _, path in ipairs(fonts) do
            if path:find(candidate, 1, true) then
                _thai_font = candidate
                return candidate
            end
        end
    end
    return nil
end

function M.containsThai(text)
    return _containsThai(text)
end

function M.thaiCapableFace(size, fallback)
    local thai_font = _resolveThaiFont()
    if thai_font then
        local ok, face = pcall(Font.getFace, Font, thai_font, size)
        if ok and face then return face end
    end
    return Font:getFace(fallback or "cfont", size)
end

function M.faceForText(text, size, fallback)
    if _containsThai(text) or _isThaiLocale() then
        return M.thaiCapableFace(size, fallback)
    end
    return Font:getFace(fallback or "cfont", size)
end

function M.reset()
    _thai_font = nil
end

return M
