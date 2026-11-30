---@type string, SeamlessChat
local _, app = ...

local feature = app.features:New("battleground", {})

-- Blizzard_ChatFrame/Mainline/BattlegroundChatFilters.lua uses both individual
-- notices and grouped summaries. The summaries go straight to AddMessage.
local substitutions = { s = ".-", d = "%d+", ["%"] = "%%" }
local patterns = {}
for _, key in ipairs({
    "ERR_BG_PLAYER_JOINED_SS",
    "ERR_BG_PLAYER_LEFT_S",
    "ERR_PLAYER_JOINED_BATTLE_D",
    "ERR_PLAYER_LEFT_BATTLE_D",
    "ERR_PLAYERLIST_JOINED_BATTLE",
    "ERR_PLAYERLIST_LEFT_BATTLE",
    "ERR_PLAYERS_JOINED_BATTLE_D",
    "ERR_PLAYERS_LEFT_BATTLE_D",
}) do
    local format = _G[key]
    if format then
        -- Client translations can reorder arguments with positional specifiers.
        local pattern = format:gsub("([%^%(%)%.%[%]%*%+%-%?])", "%%%1")
        pattern = pattern:gsub("%%([%d$]*[sd%%])", function(specifier)
            return substitutions[specifier:sub(-1)]
        end)
        patterns[#patterns + 1] = "^" .. pattern:gsub("%$", "%%$") .. "$"
    end
end

app.lines:Register(0, function(_, message, chatType, infoID)
    if not feature:IsEnabled() then
        return
    end
    if chatType == nil then
        if
            infoID == nil
            or (
                infoID ~= ChatTypeInfo.SYSTEM.id
                and infoID ~= ChatTypeInfo.BG_SYSTEM_NEUTRAL.id
                and infoID ~= ChatTypeInfo.BG_SYSTEM_ALLIANCE.id
                and infoID ~= ChatTypeInfo.BG_SYSTEM_HORDE.id
            )
        then
            return
        end
    elseif chatType ~= "SYSTEM" and not chatType:match("^BG_SYSTEM_") then
        return
    end

    for _, pattern in ipairs(patterns) do
        if message:match(pattern) then
            return false
        end
    end
end)
