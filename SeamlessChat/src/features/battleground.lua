---@type string, SeamlessChat
local _, app = ...

local module = {}
local feature = app.features:New("battleground", module)

-- Blizzard_ChatFrame/Mainline/BattlegroundChatFilters.lua uses both individual
-- notices and grouped summaries. The summaries go straight to AddMessage.
local substitutions = { s = ".-", d = "%d+", ["%"] = "%%" }
local EVENTS =
    { "CHAT_MSG_SYSTEM", "CHAT_MSG_BG_SYSTEM_NEUTRAL", "CHAT_MSG_BG_SYSTEM_ALLIANCE", "CHAT_MSG_BG_SYSTEM_HORDE" }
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

local function isNotice(message)
    for _, pattern in ipairs(patterns) do
        if message:match(pattern) then
            return true
        end
    end
    return false
end

local function filterNotice(frame, _, message, ...)
    if
        not IsCombatLog(frame)
        and not (hasanysecretvalues and hasanysecretvalues(message, ...))
        and type(app.lines:Readable(message)) == "string"
    then
        return isNotice(message)
    end
end

function module:OnEnable()
    for _, event in ipairs(EVENTS) do
        ChatFrameUtil.AddMessageEventFilter(event, filterNotice)
    end
end

function module:OnDisable()
    for _, event in ipairs(EVENTS) do
        ChatFrameUtil.RemoveMessageEventFilter(event, filterNotice)
    end
end

-- Grouped summaries are inserted directly by Blizzard and never pass through the event filter.
app.lines:Register(0, function(_, message, chatType, infoID)
    if not feature:IsEnabled() or chatType then
        return
    end
    for _, event in ipairs(EVENTS) do
        if infoID == ChatTypeInfo[event:sub(10)].id and isNotice(message) then
            return false
        end
    end
end)
