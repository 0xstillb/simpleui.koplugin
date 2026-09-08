-- Quick Action adapters for private plugins that expose menu subtrees instead
-- of a single launch callback. Keep plugin-specific knowledge out of the
-- upstream-owned Quick Actions scanner.

local _ = require("gettext")

local M = {}

local adapters = {
    grimmlink = {
        { method = "onGrimmLinkSyncPending",    title = _("GrimmLink: Sync Pending") },
        { method = "onGrimmLinkTestConnection", title = _("GrimmLink: Test Connection") },
        { method = "onGrimmLinkSyncShelf",      title = _("GrimmLink: Sync Shelf") },
    },
}

local dispatcher_methods = {
    GrimmLinkSyncPending = { key = "grimmlink", method = "onGrimmLinkSyncPending" },
    GrimmLinkTestConnection = { key = "grimmlink", method = "onGrimmLinkTestConnection" },
    GrimmLinkSyncShelf = { key = "grimmlink", method = "onGrimmLinkSyncShelf" },
}

-- KOReader replaces plugin event methods (on*) with HandlerSandbox objects.
-- They remain callable through __call, but type(value) is "table" rather
-- than "function". Treat both forms as handlers so Quick Actions work after
-- PluginLoader has sandboxed the live plugin instance.
local function _isCallable(value)
    if type(value) == "function" then return true end
    local value_type = type(value)
    if value_type ~= "table" and value_type ~= "userdata" then return false end
    local mt = getmetatable(value)
    return mt ~= nil and type(mt.__call) == "function"
end

-- Expose the same callable check to Quick Actions that execute a saved
-- plugin_key/plugin_method pair. KOReader's HandlerSandbox handlers are
-- callable tables, not Lua functions.
M.isCallable = _isCallable

local function _isPlugin(candidate, key)
    local candidate_type = type(candidate)
    if candidate_type ~= "table" and candidate_type ~= "userdata" then
        return false
    end
    local ok, name = pcall(function() return candidate.name end)
    return ok and (name == key or name == "filemanager" .. key or name == "reader" .. key)
end

-- KOReader normally exposes plugins as fm[name], but searching the widget
-- children as a fallback keeps saved Quick Actions working across loader
-- layout changes and during the FileManager/Reader transition.
function M.findPlugin(fm, key)
    local fm_type = type(fm)
    if (fm_type ~= "table" and fm_type ~= "userdata")
            or type(key) ~= "string" or key == "" then
        return nil
    end
    local ok_direct, direct = pcall(function() return fm[key] end)
    if ok_direct and direct then
        return direct
    end
    if fm_type == "table" then
        for _, candidate in pairs(fm) do
            if _isPlugin(candidate, key) then return candidate end
        end
    end
    local ok_menu, menu = pcall(function() return fm.menu end)
    if not ok_menu then menu = nil end
    local registered = type(menu) == "table" and menu.registered_widgets or nil
    if type(registered) == "table" then
        for _, candidate in pairs(registered) do
            if _isPlugin(candidate, key) then return candidate end
        end
    end
    return nil
end

-- The caller may be a Homescreen or injected window rather than the UI object
-- that owns plugins. Check all live KOReader roots without loading a new UI.
function M.findLivePlugin(fm, key)
    -- PluginLoader is KOReader's canonical registry. It remains available when
    -- a Homescreen/injected widget is the Quick Action caller and does not
    -- expose the owning FileManager through its own widget tree.
    local PluginLoader = package.loaded["pluginloader"]
    if PluginLoader and type(PluginLoader.getPluginInstance) == "function" then
        local ok, plugin = pcall(PluginLoader.getPluginInstance, PluginLoader, key)
        if ok and plugin then return plugin end
    end

    local roots = { fm }
    local FM = package.loaded["apps/filemanager/filemanager"]
    local RUI = package.loaded["apps/reader/readerui"]
    roots[#roots + 1] = FM and FM.instance
    roots[#roots + 1] = RUI and RUI.instance
    if type(fm) == "table" then
        roots[#roots + 1] = fm.ui
        roots[#roots + 1] = fm._simpleui_plugin and fm._simpleui_plugin.ui
    end
    local seen = {}
    for _, root in ipairs(roots) do
        if root and not seen[root] then
            seen[root] = true
            local plugin = M.findPlugin(root, key)
            if plugin then return plugin end
        end
    end
    return nil
end

function M.appendAvailable(results, fm)
    results = results or {}
    local seen = {}
    for _, action in ipairs(results) do
        seen[tostring(action.fm_key) .. "\0" .. tostring(action.fm_method)] = true
    end
    for key, definitions in pairs(adapters) do
        local plugin = M.findLivePlugin(fm, key)
        if plugin then
            for _, definition in ipairs(definitions) do
                local signature = key .. "\0" .. definition.method
                if not seen[signature] and _isCallable(plugin[definition.method]) then
                    results[#results + 1] = {
                        fm_key = key,
                        fm_method = definition.method,
                        title = definition.title,
                    }
                    seen[signature] = true
                end
            end
        end
    end
    return results
end

-- Return nil when the action is not owned by this adapter, true when the
-- plugin handler ran, and false plus an error when a known action could not
-- be delivered. This prevents a swallowed FileManager event from looking
-- like a successful GrimmLink sync.
function M.dispatchKnown(fm, action_name)
    local definition = dispatcher_methods[action_name]
    if not definition then return nil end

    local plugin = M.findLivePlugin(fm, definition.key)
    local handler = plugin and plugin[definition.method]
    if not _isCallable(handler) then
        return false, "plugin action is not available: " .. action_name
    end
    local ok, result = pcall(handler, plugin)
    if not ok then return false, tostring(result) end
    -- HandlerSandbox reports plugin exceptions as a false return value after
    -- logging the traceback, while pcall itself still succeeds.
    if result == false then
        return false, "plugin action failed: " .. action_name
    end
    return true
end

return M
