---@type string, SeamlessChat
local _, app = ...

-- The CVar enables Blizzard's class coloring wherever chat supplies a player GUID.
---@class SeamlessChat.ClassColors : SeamlessChat.Feature
local module = {}

---@class SeamlessChat.ClassColorSettings : SeamlessChat.FeatureSettings
local feature = app.features:New("classColors", module)

-- The CVar's value before this feature changed it (account-wide, like the CVar).
---@class SeamlessChat.DB.Global
---@field classColorOverrideBefore string?

local CVAR = "chatClassColorOverride"
local ALL_COLORED = "0"

local function colorForGUID(guid)
    if guid and guid ~= "" then
        local _, classFile = GetPlayerInfoByGUID(guid)
        classFile = app.lines:Readable(classFile)
        return classFile and RAID_CLASS_COLORS[classFile]
    end
end

local function colorForName(name)
    -- GetClubMembers and GetMemberInfo can return secrets during chat messaging lockdown.
    if C_ChatInfo.InChatMessagingLockdown() then
        return
    end
    local normalizedName = Ambiguate(name, "none"):lower()
    local clubID = C_Club.GetGuildClubId()
    if clubID then
        for _, memberID in ipairs(C_Club.GetClubMembers(clubID)) do
            local member = C_Club.GetMemberInfo(clubID, memberID)
            if member and member.name and Ambiguate(member.name, "none"):lower() == normalizedName then
                local classInfo = member.classID and C_CreatureInfo.GetClassInfo(member.classID)
                return classInfo and RAID_CLASS_COLORS[classInfo.classFile]
            end
        end
    end
    local friend = C_FriendList.GetFriendInfo(name)
    return friend and colorForGUID(app.lines:Readable(friend.guid))
end

local function colorWhisperName(event, decoratedName, message, name, ...)
    if event ~= "CHAT_MSG_WHISPER" and event ~= "CHAT_MSG_WHISPER_INFORM" then
        return
    end
    if
        type(app.lines:Readable(message)) ~= "string"
        or type(app.lines:Readable(name)) ~= "string"
        or type(app.lines:Readable(decoratedName)) ~= "string"
        or decoratedName:find("|c", 1, true)
    then
        return
    end
    local guid = app.lines:Readable((select(10, ...)))
    local color = colorForGUID(guid) or colorForName(name)
    return color and color:WrapTextInColorCode(decoratedName)
end

-- System messages bypass Blizzard's sender-name formatting. Match the localized login notice
-- and wrap only the link label, keeping the player link and the surrounding message intact.
app.lines:Register(5, function(_, message, chatType, infoID)
    if not feature:IsEnabled() or (chatType ~= "SYSTEM" and infoID ~= ChatTypeInfo.SYSTEM.id) then
        return
    end
    local name, labelStart, label, labelEnd = message:match("|Hplayer:([^:|]+)|h()%[([^|]+)%]()|h")
    if not name or message ~= format(ERR_FRIEND_ONLINE_SS, name, label) then
        return
    end
    local color = colorForName(name)
    if color then
        return message:sub(1, labelStart) .. color:WrapTextInColorCode(label) .. message:sub(labelEnd - 1)
    end
end)

function module:OnEnable()
    local current = C_CVar.GetCVar(CVAR)
    if current ~= ALL_COLORED then
        app.db.global.classColorOverrideBefore = current
        C_CVar.SetCVar(CVAR, ALL_COLORED)
    end
    ChatFrameUtil.AddSenderNameFilter(colorWhisperName)
    if IsInGuild() then
        C_GuildInfo.GuildRoster()
    end
end

function module:OnDisable()
    ChatFrameUtil.RemoveSenderNameFilter(colorWhisperName)
    local before = app.db.global.classColorOverrideBefore
    if before then
        C_CVar.SetCVar(CVAR, before)
        app.db.global.classColorOverrideBefore = nil
    end
end
