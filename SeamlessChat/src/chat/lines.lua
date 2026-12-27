---@type string, SeamlessChat
local _, app = ...

-- Decorate entries after Blizzard inserts them. A secure post-hook leaves the native
-- AddMessage path intact, including for restricted messages and the text-to-speech observer.

---@class SeamlessChat.Lines
---@field transforms SeamlessChat.LineTransform[] by order
---@field hooked table<Frame, true> chat frames with an AddMessage post-hook
---@field restrictedTimestamp (fun(message: any): any)? Concatenates a display prefix only; never inspects or stores the text.
local lines = { transforms = {}, hooked = {} }
app.lines = lines

---@alias SeamlessChat.LineTransformFunc fun(chatFrame: Frame, message: string, chatType: string?, infoID: number?): string|false|nil

---@class SeamlessChat.LineTransform
---@field order number lower runs first
---@field func SeamlessChat.LineTransformFunc

-- A transform returns a new line, nil to keep it, or false to suppress it. `chatType` is the
-- chat type the line came from ("GUILD", "PARTY_LEADER", "CHANNEL", ...), nil for print() and
-- other lines that aren't chat messages.
---@param order number
---@param func SeamlessChat.LineTransformFunc
function lines:Register(order, func)
    self.transforms[#self.transforms + 1] = { order = order, func = func }
    table.sort(self.transforms, function(a, b)
        return a.order < b.order
    end)
end

local function isSecret(value)
    return issecretvalue and issecretvalue(value) or false
end

local hasSecretArguments = hasanysecretvalues or isSecret

-- Filter game values before comparing, converting or saving them.
function lines:Readable(value)
    if isSecret(value) then
        return nil
    end
    return value
end

local function isReadableTable(value)
    return type(lines:Readable(value)) == "table" and not (issecrettable and issecrettable(value))
end

function lines:IsReadableEntry(entry)
    if not isReadableTable(entry) or hasSecretArguments(entry.message, entry.r, entry.g, entry.b, entry.extraData) then
        return false
    end
    local extra = entry.extraData
    if extra then
        if not isReadableTable(extra) then
            return false
        end
        for _, value in pairs(extra) do
            if isSecret(value) then
                return false
            end
        end
    end
    return true
end

-- Chat type of a line from AddMessage's extra arguments: chat messages pass (r, g, b, infoID,
-- accessID, typeID, event, ...); the event names the type exactly (PARTY_LEADER, not just PARTY).
local function chatTypeOf(...)
    local event = lines:Readable((select(7, ...)))
    if type(event) == "string" and event:sub(1, 9) == "CHAT_MSG_" then
        return event:sub(10)
    end
end

-- `message` after every transform that applies. A failing transform is skipped: it must never
-- cost the chat line.
local function transformLine(chatFrame, message, ...)
    local chatType = chatTypeOf(...)
    local infoID = lines:Readable((select(4, ...)))
    for _, transform in ipairs(lines.transforms) do
        local ok, changed = pcall(transform.func, chatFrame, message, chatType, infoID)
        if ok and not isSecret(changed) then
            if changed == false then
                return false
            end
            if type(changed) == "string" then
                message = changed
            end
        end
    end
    return message
end

local function onMessageAdded(chatFrame, message, ...)
    local restricted = hasSecretArguments(message, ...)
    if restricted and not lines.restrictedTimestamp then
        return
    end
    if not restricted and type(message) ~= "string" then
        return
    end
    local entry
    -- ForEachMessage starts at the newest entry, which AddMessage has just inserted.
    chatFrame:ForEachMessage(function(newest)
        entry = newest
        return true
    end)
    if not isReadableTable(entry) then
        return
    end
    if restricted then
        -- Only the newest stored text matters for a display prefix. Restricted colors or
        -- metadata must not prevent timestamps, and secret text must never reach transforms
        -- that inspect it or keep it for copying, history or logging.
        local text = entry.message
        if isSecret(text) or type(text) == "string" then
            local ok, stamped = pcall(lines.restrictedTimestamp, text)
            if ok and (isSecret(stamped) or type(stamped) == "string") then
                entry.message = stamped
                chatFrame:MarkDisplayDirty()
            end
        end
        return
    end
    if lines:Readable(entry.message) ~= message then
        return
    end
    local ok, changed = pcall(transformLine, chatFrame, message, ...)
    if not ok or changed == message then
        return
    end
    if changed == false then
        -- Blizzard enumerates oldest to newest for removal. Drop only the line just added,
        -- even when the same notice already appears in the window.
        local remaining = lines:Readable(chatFrame:GetNumMessages())
        if remaining then
            chatFrame:RemoveMessagesByPredicate(function()
                remaining = remaining - 1
                return remaining == 0
            end)
        end
    else
        entry.message = changed
        chatFrame:MarkDisplayDirty()
    end
end

function lines:HookFrame(frame)
    if not frame or self.hooked[frame] or IsCombatLog(frame) or not frame.ForEachMessage then
        return
    end
    self.hooked[frame] = true
    hooksecurefunc(frame, "AddMessage", onMessageAdded)
end

-- ChatFrame1-10 plus the temporary (whisper) windows opened so far.
function lines:HookFrames()
    for _, name in ipairs(CHAT_FRAMES) do
        self:HookFrame(_G[name])
    end
end

-- Right away, before other addons print while loading.
lines:HookFrames()
hooksecurefunc("FCF_OpenTemporaryWindow", function()
    lines:HookFrames()
end)
