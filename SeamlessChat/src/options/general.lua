---@type string, SeamlessChat
local _, app = ...
local L = LibStub("AceLocale-3.0"):GetLocale("Seamless")

local inputGroup = {
    type = "group",
    inline = true,
    order = 10,
    name = L["Chat input"],
    get = function(info)
        return app.db.profile[info[#info]]
    end,
    set = function(info, value)
        app.db.profile[info[#info]] = value
        app.input:Refresh()
    end,
    args = {
        inputHistoryLines = {
            type = "range",
            order = 10,
            width = "double",
            name = L["Remembered messages"],
            desc = L["How many sent messages and commands the Up and Down keys bring back."],
            min = 1,
            max = 500,
            step = 1,
        },
        persistInputHistory = {
            type = "toggle",
            order = 20,
            width = "full",
            name = L["Keep them between sessions"],
            desc = L["Saves each chat window's input history per character. Temporary windows keep it for this session only."],
        },
    },
}

---@type SeamlessCore.SettingsPage
app.optionPages.general = {
    tooltip = function(path)
        if path[2] == "input" then
            return app.dbDefaults.profile[path[3]]
        end
    end,
    defaults = {
        profile = {
            features = {},
            inputHistoryLines = 32, -- historyLines of ChatFrameEditBoxTemplate (ChatFrameEditBox.xml)
            persistInputHistory = true,
        },
    },
    config = {
        type = "group",
        name = L["General"],
        order = 0,
        args = { input = inputGroup },
    },
}
