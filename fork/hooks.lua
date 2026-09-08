-- Single integration seam between upstream SimpleUI and private fork modules.

local logger = require("logger")

local M = {}

local function _safe(label, fn, ...)
    local ok, result = pcall(fn, ...)
    if not ok then logger.warn("simpleui fork hook failed:", label, tostring(result)) end
    return ok, result
end

function M.init(plugin)
    local Sync = require("fork/library_sync")
    local Covers = require("fork/cover_style")
    _safe("library_sync.init", Sync.init, plugin)
    _safe("cover_style.install", Covers.installMosaicPatch)
end

function M.teardown(plugin)
    local Covers = package.loaded["fork/cover_style"]
    if Covers then _safe("cover_style.uninstall", Covers.uninstallMosaicPatch) end
    local Sync = package.loaded["fork/library_sync"]
    if Sync then _safe("library_sync.teardown", Sync.teardown, plugin) end
end

function M.onSuspend(plugin)
    local Sync = package.loaded["fork/library_sync"]
    if Sync then _safe("library_sync.suspend", Sync.onSuspend, plugin) end
end

function M.onResume(plugin)
    local Sync = package.loaded["fork/library_sync"] or require("fork/library_sync")
    _safe("library_sync.resume", Sync.onResume, plugin)
end

function M.onGrimmLinkShelfSyncComplete(plugin, data)
    local Sync = package.loaded["fork/library_sync"] or require("fork/library_sync")
    _safe("grimmlink.sync_complete", Sync.onGrimmLinkShelfSyncComplete, plugin, data)
end

-- Deliver fork-owned actions to their live plugin instance. Generic actions
-- still go through the FileManager widget tree before the caller falls back
-- to KOReader's Dispatcher singleton.
function M.dispatchFileManagerEvent(fm, action_name)
    if type(action_name) ~= "string" or action_name == "" then return false end
    local FM = package.loaded["apps/filemanager/filemanager"]
    local live_fm = (FM and FM.instance) or fm

    local ok_actions, Actions = pcall(require, "fork/plugin_actions")
    if ok_actions and Actions then
        local handled, err = Actions.dispatchKnown(live_fm, action_name)
        if handled ~= nil then
            if not handled then
                logger.warn("simpleui fork action failed:", action_name, tostring(err))
            end
            return handled, err
        end
    end

    if not live_fm or type(live_fm.handleEvent) ~= "function" then return false end

    local ok_event, Event = pcall(require, "ui/event")
    if not ok_event or not Event then return false end
    local ok, err = pcall(live_fm.handleEvent, live_fm, Event:new(action_name))
    return ok, ok and nil or tostring(err)
end

return M
