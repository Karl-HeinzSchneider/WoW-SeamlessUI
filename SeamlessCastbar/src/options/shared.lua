---@type string, SeamlessCastbar
local _, app = ...
-- The player page shares one UIParent-only binding with its own Edit Mode preview.
-- PlayerCastbarPosition is declared in playerposition.lua.

function app.UnitBarLayoutToggle(key, field, name, order)
    return {
        type = "toggle",
        name = name,
        order = order,
        default = function()
            return app.dbDefaults.profile[key][field]
        end,
        disabled = function()
            return field == "iconInsideBar" and not app.db.profile[key].textInsideBar
        end,
        get = function()
            return app.db.profile[key][field]
        end,
        set = function(_, value)
            app.db.profile[key][field] = value
            app.addon:Refresh()
        end,
    }
end
