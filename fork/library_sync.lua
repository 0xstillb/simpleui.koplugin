-- Library refresh and GrimmLink event adapter.

local DataStorage = require("datastorage")
local logger      = require("logger")
local lfs         = require("libs/libkoreader-lfs")
local SUISettings = require("infra/sui_store")
local UIManager   = require("ui/uimanager")

local M = {}

local function _homeDir()
    return G_reader_settings and G_reader_settings:readSetting("home_dir") or nil
end

local function _dbPath()
    return DataStorage:getSettingsDir() .. "/bookinfo_cache.sqlite3"
end

local function _refreshHomescreen()
    local HS = package.loaded["screens/sui_homescreen"]
    if not HS then return end
    HS._cached_books_state = nil
    if HS._instance then
        HS._instance._cached_books_state = nil
        HS.refresh(false, true)
    else
        HS._stats_need_refresh = true
    end
end

local function _refreshVisibleLibrary(download_dir)
    local FM = package.loaded["apps/filemanager/filemanager"]
    local fm = FM and FM.instance
    local fc = fm and fm.file_chooser
    if not fc or not fc.path then return end

    local should_refresh = fc.path == _homeDir() or fc.path == download_dir
    local BM = package.loaded["features/library/sui_library_browse"]
    if BM and BM.getPathLevel and BM.getPathLevel(fc.path) then
        should_refresh = true
    end
    local HS = package.loaded["screens/sui_homescreen"]
    if should_refresh and not (HS and HS._instance and not HS._instance._parked) then
        pcall(function() fc:refreshPath() end)
    end
end

local function _invalidateBrowseMeta()
    local Scan = package.loaded["engines/sui_library_scan"]
    if Scan then
        Scan.invalidate()
        Scan.invalidateTextMeta()
    end
    local BM = package.loaded["features/library/sui_library_browse"]
    if BM and BM.reset then pcall(BM.reset) end
end

local function _updateBaselines(plugin)
    local home = _homeDir()
    plugin._fork_lib_watch_mtime = home and lfs.attributes(home, "modification") or nil
    plugin._fork_lib_db_mtime = lfs.attributes(_dbPath(), "modification")
end

local function _interval()
    local value = tonumber(SUISettings:readSetting("simpleui_lib_auto_refresh_interval")) or 5
    return math.max(2, math.min(300, value))
end

local function _schedulePoll(plugin)
    if plugin._fork_lib_watch_timer or plugin._simpleui_suspended then return end
    local function poll()
        plugin._fork_lib_watch_timer = nil
        if plugin._simpleui_suspended or not SUISettings:nilOrTrue("simpleui_lib_auto_refresh") then return end

        local RUI = package.loaded["apps/reader/readerui"]
        if not (RUI and RUI.instance) then M.checkNow(plugin) end
        _schedulePoll(plugin)
    end
    plugin._fork_lib_watch_timer = poll
    UIManager:scheduleIn(_interval(), poll)
end

local function _scheduleStart(plugin, delay, check)
    if plugin._fork_lib_start_timer or plugin._fork_lib_watch_timer then return end
    local function start()
        plugin._fork_lib_start_timer = nil
        if check then M.checkNow(plugin) end
        _schedulePoll(plugin)
    end
    plugin._fork_lib_start_timer = start
    UIManager:scheduleIn(delay, start)
end

function M.init(plugin)
    if not plugin or not SUISettings:nilOrTrue("simpleui_lib_auto_refresh") then return end
    _updateBaselines(plugin)
    _scheduleStart(plugin, 4, false)
end

function M.stop(plugin)
    if not plugin then return end
    if plugin._fork_lib_start_timer then
        UIManager:unschedule(plugin._fork_lib_start_timer)
        plugin._fork_lib_start_timer = nil
    end
    if plugin._fork_lib_watch_timer then
        UIManager:unschedule(plugin._fork_lib_watch_timer)
        plugin._fork_lib_watch_timer = nil
    end
end

function M.teardown(plugin)
    M.stop(plugin)
    if not plugin then return end
    plugin._fork_lib_watch_mtime = nil
    plugin._fork_lib_db_mtime = nil
end

function M.checkNow(plugin)
    if not plugin or not SUISettings:nilOrTrue("simpleui_lib_auto_refresh") then return end

    local home = _homeDir()
    local home_mtime = home and lfs.attributes(home, "modification") or nil
    if home_mtime and plugin._fork_lib_watch_mtime
            and home_mtime ~= plugin._fork_lib_watch_mtime then
        plugin._fork_lib_watch_mtime = home_mtime
        logger.dbg("simpleui fork: library directory changed")
        _invalidateBrowseMeta()
        _refreshVisibleLibrary(nil)
        _refreshHomescreen()
    elseif home_mtime then
        plugin._fork_lib_watch_mtime = home_mtime
    end

    local db_mtime = lfs.attributes(_dbPath(), "modification")
    if db_mtime and plugin._fork_lib_db_mtime
            and db_mtime ~= plugin._fork_lib_db_mtime then
        plugin._fork_lib_db_mtime = db_mtime
        logger.dbg("simpleui fork: bookinfo database changed")
        _invalidateBrowseMeta()
        _refreshVisibleLibrary(nil)
    elseif db_mtime then
        plugin._fork_lib_db_mtime = db_mtime
    end
end

function M.onSuspend(plugin)
    M.stop(plugin)
end

function M.onResume(plugin)
    if not plugin or not SUISettings:nilOrTrue("simpleui_lib_auto_refresh") then return end
    _scheduleStart(plugin, 1, true)
end

function M.onGrimmLinkShelfSyncComplete(plugin, data)
    if not plugin or plugin._simpleui_suspended or type(data) ~= "table" then return end
    local synced = tonumber(data.synced) or 0
    local deleted = tonumber(data.deleted) or 0
    if synced + deleted <= 0 then return end

    logger.dbg("simpleui fork: GrimmLink shelf sync", synced, "new", deleted, "deleted")
    _invalidateBrowseMeta()
    _refreshHomescreen()
    _refreshVisibleLibrary(data.download_dir)
    _updateBaselines(plugin)
end

return M
