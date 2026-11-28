-- Default Library-route adapter built on top of upstream BrowseMeta APIs.

local Device      = require("device")
local logger      = require("logger")
local lfs         = require("libs/libkoreader-lfs")
local SUISettings = require("infra/sui_store")
local _           = require("infra/sui_i18n").translate

local M = {}

local VALID_MODES = {
    library_root = true,
    all_books    = true,
    author       = true,
    series       = true,
    tags         = true,
    folder       = true,
    home_screen  = true,
    last_used    = true,
}

local LABELS = {
    library_root = _("Library"),
    all_books    = _("All Books"),
    author       = _("Authors"),
    series       = _("Series"),
    tags         = _("Tags"),
    folder       = _("Home Folder"),
    home_screen  = _("Home Screen"),
    last_used    = _("Last Used"),
}

local function _normalize(mode)
    if mode == "home" or mode == "home_folder" or mode == "normal" then return "folder" end
    if mode == "browse" or mode == "choose" then return "library_root" end
    return VALID_MODES[mode] and mode or nil
end

local function _baseDir(fm)
    local fc = fm and fm.file_chooser
    local VirtualPath = require("features/library/sui_virtual_path")
    local current = fc and fc.path and VirtualPath.getBaseDir(fc.path)
    if current and lfs.attributes(current, "mode") == "directory" then
        SUISettings:saveSetting("simpleui_last_library_real_path", current)
        return current
    end

    local last = SUISettings:readSetting("simpleui_last_library_real_path")
    if last and lfs.attributes(last, "mode") == "directory" then return last end

    local home = G_reader_settings and G_reader_settings:readSetting("home_dir")
    if home and lfs.attributes(home, "mode") == "directory" then return home end
    return Device.home_dir
end

local function _resolveMode(requested)
    local mode = _normalize(requested)
        or _normalize(SUISettings:readSetting("simpleui_library_default_mode"))
        or "library_root"
    if mode ~= "last_used" then return mode end

    local last = _normalize(SUISettings:readSetting("simpleui_last_library_mode"))
    if last and last ~= "last_used" then return last end
    local ok, BM = pcall(require, "features/library/sui_library_browse")
    local saved = ok and BM and BM.getSavedMode and BM.getSavedMode() or nil
    return VALID_MODES[saved] and saved ~= "last_used" and saved or "library_root"
end

function M.navigate(ctx, requested)
    ctx = ctx or {}
    local mode = _resolveMode(requested)
    if mode == "folder" then
        SUISettings:saveSetting("simpleui_last_library_mode", "folder")
        return false, true
    end
    if mode == "home_screen" then
        local ok, QA = pcall(require, "features/sui_quickactions")
        if ok and QA then
            QA.execute("homescreen", ctx)
            SUISettings:saveSetting("simpleui_last_library_mode", "home_screen")
            return true
        end
        return false
    end

    local ok, BM = pcall(require, "features/library/sui_library_browse")
    if not (ok and BM and BM.isEnabled and BM.isEnabled() and BM.navigateTo) then
        return false
    end

    local FM = package.loaded["apps/filemanager/filemanager"]
    local fm = (FM and FM.instance) or ctx.fm
    if not (fm and fm.file_chooser) then return false end
    local base = _baseDir(fm)
    local was_pending = fm._sui_show_folder_pending
    fm._sui_show_folder_pending = true
    local nav_ok, result
    if mode == "all_books" then
        local LibraryScan = require("engines/sui_library_scan")
        nav_ok, result = pcall(BM.navigateToFlat, fm, LibraryScan.resolveHomeDir(), { entry = true })
    else
        nav_ok, result = pcall(BM.navigateTo, fm, mode, base)
    end
    fm._sui_show_folder_pending = was_pending
    if nav_ok and result ~= false then
        if mode == "all_books" then BM.setSavedMode("normal") end
        SUISettings:saveSetting("simpleui_last_library_mode", mode)
        return true
    end
    logger.warn("simpleui fork: Library route failed", mode, tostring(result))
    return false
end

function M.makeMenuItem()
    local order = {
        "library_root", "all_books", "folder", "author", "series", "tags",
        "last_used", "home_screen",
    }
    return {
        text_func = function()
            local mode = _normalize(SUISettings:readSetting("simpleui_library_default_mode"))
                or "library_root"
            return _("Default Library View") .. ": " .. (LABELS[mode] or LABELS.library_root)
        end,
        sub_item_table_func = function()
            local items = {}
            for _, mode in ipairs(order) do
                local selected = mode
                items[#items + 1] = {
                    text = LABELS[selected],
                    checked_func = function()
                        return (_normalize(SUISettings:readSetting("simpleui_library_default_mode"))
                            or "library_root") == selected
                    end,
                    callback = function()
                        SUISettings:saveSetting("simpleui_library_default_mode", selected)
                    end,
                }
            end
            return items
        end,
    }
end

return M
