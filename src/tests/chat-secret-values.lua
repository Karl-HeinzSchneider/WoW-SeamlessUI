local function equal(actual, expected)
    assert(actual == expected)
end

local function fail()
    error("restricted value used")
end

local stampedSecret = setmetatable({}, { __index = fail, __tostring = fail })
local secretConcatenations = 0
local secret = setmetatable({}, {
    __index = fail,
    __concat = function(prefix)
        equal(prefix, "[12:00] ")
        secretConcatenations = secretConcatenations + 1
        return stampedSecret
    end,
    __tostring = fail,
})
local secretTable = setmetatable({}, { __index = fail, __newindex = fail })
function issecretvalue(value)
    return value == secret or value == stampedSecret
end
function issecrettable(value)
    return value == secretTable
end
function hasanysecretvalues(...)
    for i = 1, select("#", ...) do
        if issecretvalue(select(i, ...)) then
            return true
        end
    end
    return false
end

local delivered
local combatLog = {}
local hooks, entries = {}, {}
local scans, dirty = 0, 0
local frame = {}
local function addMessage(...)
    delivered = { n = select("#", ...), ... }
    table.insert(entries, 1, { message = delivered[2], timestamp = 99 })
    hooks[frame](...)
    return "added"
end
frame.AddMessage = addMessage
function frame:ForEachMessage(callback)
    scans = scans + 1
    for _, entry in ipairs(entries) do
        if callback(entry) then
            break
        end
    end
end
function frame:GetNumMessages()
    return #entries
end
function frame:RemoveMessagesByPredicate(predicate)
    for i = #entries, 1, -1 do
        if predicate(entries[i].message) then
            table.remove(entries, i)
        end
    end
end
function frame:MarkDisplayDirty()
    dirty = dirty + 1
end
CHAT_FRAMES = { "ChatFrame1", "ChatFrame2" }
ChatFrame1, ChatFrame2 = frame, combatLog
function IsCombatLog(chatFrame)
    return chatFrame == combatLog
end
function hooksecurefunc(target, method, callback)
    if type(target) == "table" then
        equal(method, "AddMessage")
        hooks[target] = callback
    end
end

local modules = {}
local app = {
    features = {
        New = function(_, key, module)
            modules[key] = module
            return module
        end,
    },
    copy = {
        WrapTimestamp = function(_, stamp)
            return stamp
        end,
    },
}
local function loadChatFile(path)
    assert(loadfile("SeamlessChat/src/" .. path))("SeamlessChat", app)
end
loadChatFile("chat/lines.lua")
equal(frame.AddMessage, addMessage)
local calls = 0
app.lines:Register(10, function(chatFrame, message, chatType, infoID)
    if chatType ~= "PARTY_LEADER" then
        return
    end
    calls = calls + 1
    equal(chatFrame, frame)
    equal(infoID, 42)
    return message .. " transformed"
end)

equal(frame:AddMessage(secret, nil, 1, nil, 42, nil, nil, "CHAT_MSG_PARTY_LEADER", nil), "added")
equal(delivered.n, 10)
equal(delivered[2], secret)
equal(delivered[9], "CHAT_MSG_PARTY_LEADER")
equal(
    frame:AddMessage("public text with restricted metadata", nil, secret, nil, 42, nil, nil, "CHAT_MSG_PARTY_LEADER"),
    "added"
)
equal(delivered[2], "public text with restricted metadata")
equal(delivered[4], secret)
equal(frame:AddMessage(123), "added")
equal(delivered[2], 123)
equal(calls, 0)
equal(scans, 0)
equal(hooks[combatLog], nil)

equal(frame:AddMessage("public", nil, nil, nil, 42, nil, nil, "CHAT_MSG_PARTY_LEADER"), "added")
equal(delivered[2], "public")
equal(entries[1].message, "public transformed")
equal(calls, 1)

local filters = {}
ChatFrameUtil = {
    AddMessageEventFilter = function(event, callback)
        filters[event] = callback
    end,
    RemoveMessageEventFilter = function(event, callback)
        equal(filters[event], callback)
        filters[event] = nil
    end,
}
ChatTypeInfo = {
    SYSTEM = { id = 1 },
    BG_SYSTEM_NEUTRAL = { id = 2 },
    BG_SYSTEM_ALLIANCE = { id = 3 },
    BG_SYSTEM_HORDE = { id = 4 },
}
ERR_BG_PLAYER_JOINED_SS = "%s joined %s"
ERR_PLAYERS_JOINED_BATTLE_D = "%d players joined the battle"
loadChatFile("features/battleground.lua")
local battleground = modules.battleground
function battleground:IsEnabled()
    return true
end
battleground:OnEnable()
local systemFilter = filters.CHAT_MSG_SYSTEM
equal(systemFilter(frame, "CHAT_MSG_SYSTEM", "Other joined the battle"), true)
equal(systemFilter(frame, "CHAT_MSG_SYSTEM", "Other joined the battle", secret), nil)
equal(systemFilter(combatLog, "CHAT_MSG_SYSTEM", "Other joined the battle"), nil)
local summary = "4 players joined the battle"
frame:AddMessage(summary) -- Same text in a print() line, which must be kept.
local printed = entries[1]
frame:AddMessage(summary, nil, nil, nil, ChatTypeInfo.SYSTEM.id)
equal(entries[1], printed)
battleground:OnDisable()
equal(next(filters), nil)

function LibStub()
    return {
        GetLocale = function()
            return {}
        end,
    }
end
time, date = os.time, os.date
function GetTime()
    return 100
end
TimeUtil = {
    BetterDate = function()
        return "12:00"
    end,
}
loadChatFile("features/timestamps.lua")
local timestamps = modules.timestamps
function timestamps:GetSettings()
    return { format = "%H:%M", brackets = "square" }
end
local publicEntry = { timestamp = 99, message = "public" }
local secretEntry = { timestamp = 99, message = secret }
local restrictedMetadata = { timestamp = 99, message = "public text with restricted metadata", extraData = { secret } }
entries = { secretTable, secretEntry, restrictedMetadata, publicEntry }
dirty = 0
timestamps:StartStamping()
equal(publicEntry.message, "[12:00] public")
equal(secretEntry.message, secret)
equal(restrictedMetadata.message, "public text with restricted metadata")
equal(dirty, 1)

-- Restricted lines receive only a display stamp, even when only their metadata is secret.
-- No content transform or copy callback may see these lines.
local copyCalls = 0
app.copy.WrapTimestamp = function(_, display)
    copyCalls = copyCalls + 1
    return display
end
local transformCalls = calls
equal(frame:AddMessage(secret, nil, 1, nil, 42, nil, nil, "CHAT_MSG_PARTY_LEADER"), "added")
equal(delivered[2], secret)
equal(entries[1].message, stampedSecret)
equal(secretConcatenations, 1)
equal(dirty, 2)
equal(frame:AddMessage("public text with restricted metadata", nil, secret), "added")
equal(entries[1].message, "[12:00] public text with restricted metadata")
equal(copyCalls, 0)
equal(calls, transformCalls)
equal(dirty, 3)

-- Disabling timestamps leaves restricted messages and their metadata untouched.
timestamps:StopStamping()
equal(frame:AddMessage(secret, nil, secret), "added")
equal(entries[1].message, secret)
equal(delivered[4], secret)
equal(secretConcatenations, 1)
equal(dirty, 3)

-- Readable messages still use the full pipeline and clickable timestamps.
timestamps.stamping = true
equal(frame:AddMessage("public", nil, nil, nil, 42, nil, nil, "CHAT_MSG_PARTY_LEADER"), "added")
equal(entries[1].message, "[12:00] public transformed")
equal(copyCalls, 1)
equal(calls, transformCalls + 1)

local lockdown = true
local senderFilter
local mage = {
    WrapTextInColorCode = function(_, label)
        return "|cff00ffff" .. label .. "|r"
    end,
}
C_CVar = {
    GetCVar = function()
        return "0"
    end,
}
C_ChatInfo = {
    InChatMessagingLockdown = function()
        return lockdown
    end,
}
ChatFrameUtil = {
    AddSenderNameFilter = function(callback)
        senderFilter = callback
    end,
}
function IsInGuild()
    return false
end
function Ambiguate(name)
    return name
end
C_Club = {
    GetGuildClubId = function()
        assert(not lockdown)
        return 1
    end,
    GetClubMembers = function()
        return { 2 }
    end,
    GetMemberInfo = function()
        return { name = "Other", classID = 8 }
    end,
}
C_CreatureInfo = {
    GetClassInfo = function()
        return { classFile = "MAGE" }
    end,
}
RAID_CLASS_COLORS = { MAGE = mage }
loadChatFile("features/classcolors.lua")
modules.classColors:OnEnable()
equal(senderFilter("CHAT_MSG_WHISPER", "Other", "hello", "Other"), nil)
lockdown = false
equal(senderFilter("CHAT_MSG_WHISPER", secret, "hello", "Other"), nil)
equal(senderFilter("CHAT_MSG_WHISPER", "Other", secret, "Other"), nil)
equal(senderFilter("CHAT_MSG_WHISPER_INFORM", "Other", "hello", "Other"), "|cff00ffffOther|r")

print("SeamlessChat secret value tests passed")
