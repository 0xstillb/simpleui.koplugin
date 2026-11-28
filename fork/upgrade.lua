-- Upgrade compatibility guards for private-fork releases.

local logger      = require("logger")
local SUISettings = require("infra/sui_store")

local M = {}

-- Upstream 2.1 introduced onboarding after the old fork was already in use.
-- Existing installations have no onboarding flag, so treating nil as a fresh
-- install would replace the active custom preset. Mark only recognisable
-- pre-existing SimpleUI stores as already onboarded.
function M.preserveExistingInstall()
    if SUISettings:get("simpleui_onboarding_done") then return false end

    local markers = {
        "simpleui_hs_active_preset",
        "simpleui_hs_presets",
        "simpleui_settings_migrated_v2",
        "simpleui_settings_migrated_v3",
        "simpleui_settings_migrated_v4",
        "simpleui_defaults_v1",
    }
    for _, key in ipairs(markers) do
        if SUISettings:get(key) ~= nil
                or (G_reader_settings and G_reader_settings:readSetting(key) ~= nil) then
            SUISettings:set("simpleui_onboarding_done", true)
            logger.info("simpleui fork: existing install detected; onboarding skipped")
            return true
        end
    end
    return false
end

return M
