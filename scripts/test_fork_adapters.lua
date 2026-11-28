local function unload(name)
    package.loaded[name] = nil
    package.preload[name] = nil
end

local warnings = {}
package.preload["logger"] = function()
    return {
        warn = function(...) warnings[#warnings + 1] = { ... } end,
        dbg = function() end,
        info = function() end,
    }
end

-- hooks: GrimmLink/custom Quick Actions must dispatch through live FileManager.
local last_event
package.preload["ui/event"] = function()
    return {
        new = function(_, name, ...)
            return { name = name, args = { ... } }
        end,
    }
end
package.loaded["apps/filemanager/filemanager"] = {
    instance = {
        handleEvent = function(_, event)
            last_event = event
        end,
    },
}
local Hooks = require("fork/hooks")
assert(Hooks.dispatchFileManagerEvent(nil, "GrimmLinkSyncNow") == true)
assert(last_event and last_event.name == "GrimmLinkSyncNow")
assert(Hooks.dispatchFileManagerEvent(nil, "") == false)

-- plugin actions: GrimmLink is a submenu-only plugin, so its callable actions
-- must be supplied by the fork adapter and remain resolvable from FM children.
package.preload["gettext"] = function()
    return function(value) return value end
end
local grimmlink_calls = {}
local grimmlink = {
    name = "grimmlink",
    onGrimmLinkSyncPending = function() grimmlink_calls.pending = true end,
    onGrimmLinkTestConnection = function() grimmlink_calls.connection = true end,
    onGrimmLinkSyncShelf = function() grimmlink_calls.shelf = true end,
}
local plugin_fm = { grimmlink }
local PluginActions = require("fork/plugin_actions")
package.loaded["pluginloader"] = {
    getPluginInstance = function(_, key)
        return key == "grimmlink" and grimmlink or nil
    end,
}
assert(PluginActions.findPlugin(plugin_fm, "grimmlink") == grimmlink,
    "numeric widget child should resolve after KOReader renames the instance")
local keyed_fm = { grimmlink = grimmlink }
assert(PluginActions.findPlugin(keyed_fm, "grimmlink") == grimmlink)
assert(PluginActions.findPlugin({ menu = { registered_widgets = { x = grimmlink } } }, "grimmlink") == grimmlink)
assert(PluginActions.findLivePlugin({}, "grimmlink") == grimmlink,
    "canonical PluginLoader registry should resolve from an injected widget")
local plugin_actions = PluginActions.appendAvailable({}, plugin_fm)
assert(#plugin_actions == 3)
local titles, methods = {}, {}
for _, action in ipairs(plugin_actions) do
    titles[action.title] = true
    methods[action.fm_method] = true
end
assert(titles["GrimmLink: Sync Pending"])
assert(titles["GrimmLink: Test Connection"])
assert(titles["GrimmLink: Sync Shelf"])
assert(methods.onGrimmLinkSyncPending and methods.onGrimmLinkTestConnection and methods.onGrimmLinkSyncShelf)
local resolved = PluginActions.findPlugin(plugin_fm, "grimmlink")
resolved["onGrimmLinkSyncShelf"](resolved)
assert(grimmlink_calls.shelf == true, "plugin action should be directly callable")
grimmlink_calls.shelf = false
assert(PluginActions.dispatchKnown(plugin_fm, "GrimmLinkSyncShelf") == true)
assert(grimmlink_calls.shelf == true, "dispatcher action should reach the live GrimmLink instance")

assert(PluginActions.isCallable(grimmlink.onGrimmLinkSyncShelf),
    "plain plugin handlers should be recognized as callable")

-- KOReader's PluginLoader wraps on* handlers in a HandlerSandbox callable
-- table. This is the runtime form seen on-device, not a plain function.
local sandbox_calls = 0
local sandboxed_grimmlink = {
    name = "grimmlink",
}
for _, method in ipairs({
    "onGrimmLinkSyncPending",
    "onGrimmLinkTestConnection",
    "onGrimmLinkSyncShelf",
}) do
    sandboxed_grimmlink[method] = setmetatable({}, {
        __call = function(_, instance)
            assert(instance == sandboxed_grimmlink)
            sandbox_calls = sandbox_calls + 1
        end,
    })
end
local saved_pluginloader = package.loaded["pluginloader"]
package.loaded["pluginloader"] = {
    getPluginInstance = function(_, key)
        return key == "grimmlink" and sandboxed_grimmlink or nil
    end,
}
assert(#PluginActions.appendAvailable({}, {}) == 3,
    "sandboxed plugin handlers should remain available to the picker")
assert(PluginActions.dispatchKnown({}, "GrimmLinkSyncShelf") == true)
assert(sandbox_calls == 1, "sandboxed GrimmLink handler should be callable")
assert(PluginActions.isCallable(sandboxed_grimmlink.onGrimmLinkSyncShelf),
    "HandlerSandbox plugin handlers should be recognized as callable")
package.loaded["pluginloader"] = nil
assert(PluginActions.dispatchKnown({}, "GrimmLinkSyncShelf") == false)
package.loaded["pluginloader"] = saved_pluginloader
assert(PluginActions.dispatchKnown(plugin_fm, "UnrelatedAction") == nil)

-- The hook must prefer the live FileManager instance and dispatch known plugin
-- actions directly instead of swallowing them as generic events.
package.loaded["apps/filemanager/filemanager"].instance = plugin_fm
grimmlink_calls.shelf = false
assert(Hooks.dispatchFileManagerEvent(nil, "GrimmLinkSyncShelf") == true)
assert(grimmlink_calls.shelf == true, "hook should invoke GrimmLink shelf sync")
local live_ok, live_err = Hooks.dispatchFileManagerEvent({}, "GrimmLinkSyncShelf")
assert(live_ok == true and not live_err,
    "live FileManager should take precedence over a stale caller instance")

-- upgrade: an existing custom preset must suppress first-run onboarding.
local upgrade_settings = {
    simpleui_hs_active_preset = "stillb",
}
package.preload["infra/sui_store"] = function()
    return {
        get = function(_, key) return upgrade_settings[key] end,
        set = function(_, key, value) upgrade_settings[key] = value end,
    }
end
local Upgrade = require("fork/upgrade")
assert(Upgrade.preserveExistingInstall() == true)
assert(upgrade_settings.simpleui_onboarding_done == true)
assert(upgrade_settings.simpleui_hs_active_preset == "stillb")
unload("fork/upgrade")
unload("infra/sui_store")

-- font: English stays on the preferred face; Thai and mixed text use a Thai face.
package.preload["ui/font"] = function()
    return {
        getFace = function(_, name, size)
            return { name = name, size = size }
        end,
    }
end
package.preload["fontlist"] = function()
    return {
        getFontList = function()
            return { "/fonts/NotoSansThai-Regular.ttf" }
        end,
    }
end
G_reader_settings = {
    readSetting = function() return "en" end,
}
local ForkFont = require("fork/font")
assert(ForkFont.containsThai("English") == false)
assert(ForkFont.containsThai("ไทย") == true)
assert(ForkFont.faceForText("English", 18, "cfont").name == "cfont")
assert(ForkFont.faceForText("Thai ไทย Latin", 18, "cfont").name == "NotoSansThai-Regular.ttf")

-- clock: digital/date metrics and faces preserve v1.5 while Thai dates fall back.
local ClockStyle = require("fork/clock_style")
local clock_metrics = ClockStyle.baseMetrics({
    scaleBySize = function(_, value) return value end,
})
assert(clock_metrics.clock_w == 60)
assert(clock_metrics.clock_fs == 52)
assert(clock_metrics.date_h == 20)
assert(clock_metrics.date_gap == 14)
assert(ClockStyle.digitalFace(52).name == "SundayMarket")
assert(ClockStyle.dateFace("Monday, 1 January", 14).name == "SundayMarket-Script")
assert(ClockStyle.dateFace("วันจันทร์ 1 มกราคม", 14).name == "NotoSansThai-Regular.ttf")
assert(ClockStyle.batteryFace(10).name == "smallinfofont")

-- router: All Books uses upstream BrowseMeta; folder mode falls back to native Home.
local settings = {}
package.preload["device"] = function() return { home_dir = "/books" } end
package.preload["libs/libkoreader-lfs"] = function()
    return {
        attributes = function(path, key)
            if path == "/books" and key == "mode" then return "directory" end
            return nil
        end,
    }
end
package.preload["infra/sui_store"] = function()
    return {
        readSetting = function(_, key) return settings[key] end,
        saveSetting = function(_, key, value) settings[key] = value end,
    }
end
package.preload["infra/sui_i18n"] = function()
    return { translate = function(value) return value end }
end
local routed
package.preload["engines/sui_library_scan"] = function()
    return { resolveHomeDir = function() return "/books" end }
end
package.preload["features/library/sui_virtual_path"] = function()
    return { getBaseDir = function(path) return path end }
end
package.preload["features/library/sui_library_browse"] = function()
    return {
        isEnabled = function() return true end,
        navigateTo = function(fm, mode, base)
            routed = { fm = fm, mode = mode, base = base }
            return true
        end,
        navigateToFlat = function(fm, base, options)
            routed = { fm = fm, mode = "flat", base = base, entry = options.entry }
        end,
        setSavedMode = function() end,
        getSavedMode = function() return "all_books" end,
    }
end
local fm = { file_chooser = { path = "/books" } }
package.loaded["apps/filemanager/filemanager"] = { instance = fm }
local Router = require("fork/library_router")
assert(Router.navigate({ fm = fm }, "all_books") == true)
assert(routed and routed.mode == "flat" and routed.base == "/books" and routed.entry)
assert(Router.navigate({ fm = fm }, "library_root") == true)
assert(routed.mode == "library_root" and routed.base == "/books")
local handled, real_folder = Router.navigate({ fm = fm }, "folder")
assert(handled == false and real_folder)
unload("engines/sui_library_scan")

-- library sync: shelf changes invalidate caches and refresh visible surfaces.
unload("fork/library_sync")
package.preload["datastorage"] = function()
    return { getSettingsDir = function() return "/settings" end }
end
local timers = {}
package.preload["ui/uimanager"] = function()
    return {
        scheduleIn = function(_, _, callback) timers[callback] = true end,
        unschedule = function(_, callback) timers[callback] = nil end,
    }
end
local reset_count, home_refresh_count, library_refresh_count = 0, 0, 0
package.loaded["features/library/sui_library_browse"] = {
    reset = function() reset_count = reset_count + 1 end,
    getPathLevel = function() return nil end,
}
package.loaded["screens/sui_homescreen"] = {
    _instance = { _cached_books_state = true },
    refresh = function() home_refresh_count = home_refresh_count + 1 end,
}
package.loaded["apps/filemanager/filemanager"] = {
    instance = {
        file_chooser = {
            path = "/books",
            refreshPath = function() library_refresh_count = library_refresh_count + 1 end,
        },
    },
}
G_reader_settings = {
    readSetting = function(_, key)
        if key == "home_dir" then return "/books" end
    end,
}
local Sync = require("fork/library_sync")
Sync.onGrimmLinkShelfSyncComplete({}, {
    synced = 2,
    deleted = 1,
    download_dir = "/downloads",
})
assert(reset_count == 1)
assert(home_refresh_count == 1)
-- Home is visible, so the FileChooser refresh is intentionally suppressed.
assert(library_refresh_count == 0)
local plugin = {}
package.loaded["infra/sui_store"].nilOrTrue = function() return true end
Sync.init(plugin)
assert(timers[plugin._fork_lib_start_timer])
Sync.onSuspend(plugin)
assert(next(timers) == nil)
Sync.onResume(plugin)
local start = plugin._fork_lib_start_timer
assert(timers[start])
timers[start] = nil
start()
assert(timers[plugin._fork_lib_watch_timer])
Sync.teardown(plugin)
assert(next(timers) == nil)

-- BrowseMeta has virtual modes without dedicated titlebar icons. They must
-- fall back before SUIStyle is called, otherwise getIcon(nil) is fatal.
unload("screens/sui_titlebar")
unload("infra/sui_config")
package.preload["infra/sui_config"] = function()
    return { ICON = { ko_menu = "appbar.menu" } }
end
package.preload["infra/sui_backdrop"] = function() return {} end
package.preload["features/sui_wallpaper"] = function() return {} end
local Titlebar = require("screens/sui_titlebar")
assert(Titlebar.getBrowseIconMode("author") == "author")
assert(Titlebar.getBrowseIconMode("all_books") == "normal")
assert(Titlebar.getBrowseIconMode("future_dimension") == "normal")

print("fork adapter tests passed")
