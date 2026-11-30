---@type string, SeamlessUnitframes
local _, app = ...

local L = LibStub("AceLocale-3.0"):GetLocale("Seamless")

local log = app.logger
local addon = app.addon
local unitFrames = app.unitFrames

-- Colors the health bars of the game's unit frames by class or by reaction, chosen per unit frame
-- (profile.unitFrames[key].healthBarColor). The bar's green fill atlas is swapped for its white
-- "-Status" variant (the one the game tints for heal prediction), and the bar color tints that.
---@class SeamlessUnitframes.HealthColor : AceModule, AceEvent-3.0
local module = {}
app.healthColor = addon:NewModule("HealthColor", module, "AceEvent-3.0") --[[@as SeamlessUnitframes.HealthColor]]

-- The choices of profile.unitFrames[key].healthBarColor; the labels are in options.lua.
---@alias SeamlessUnitframes.HealthBarColor "default"|"class"|"reaction"|"classReaction"

-- The fields UnitFrame_Initialize puts on a unit frame's health bar.
---@class SeamlessUnitframes.HealthColor.HealthBar : StatusBar
---@field unit string?
---@field unitFrame Frame?
---@field lockColor boolean?  # the game never recolors the bar; its atlas carries the color

local TAP_DENIED_COLOR = CreateColor(0.5, 0.5, 0.5)
local reactionColor = CreateColor(0, 0, 0)
-- Standard class colors for preview characters whose classes the client may not ship.
-- Keep these local to previews; never extend the game's RAID_CLASS_COLORS table.
local previewClassColors = {
    DEATHKNIGHT = CreateColor(0.77, 0.12, 0.23),
    MONK = CreateColor(0, 1, 0.59),
    DEMONHUNTER = CreateColor(0.64, 0.19, 0.79),
    EVOKER = CreateColor(0.2, 0.58, 0.5),
}
local known, colored = {}, {}
local settingAtlas = false
local lastRefreshedFill

---@param texture Texture
---@param atlas string
---@param fill string?
local function SetAtlas(texture, atlas, fill)
    settingAtlas = true
    local applied = app.legacyLayout:SetHealthAtlas(texture, atlas, fill)
    settingAtlas = false
    return applied
end

-- False for nil and for a secret value (the client hides a unit's identity in some situations).
local function Readable(value)
    return (not canaccessvalue or canaccessvalue(value)) and value ~= nil
end

---@param unit string
---@return ColorMixin?
local function ClassColor(unit)
    local isPlayer = UnitIsPlayer(unit)
    if not Readable(isPlayer) or not isPlayer then
        return nil
    end
    local _, class = UnitClass(unit)
    return Readable(class) and RAID_CLASS_COLORS[class] or nil
end

-- The reaction color the game uses for units (the target frame's name background, nameplates):
-- red hostile, yellow neutral, green friendly. Not FACTION_BAR_COLORS: those are the muted
-- reputation bar colors.
---@param unit string
---@return ColorMixin?
local function ReactionColor(unit)
    local controlled, denied = UnitPlayerControlled(unit), UnitIsTapDenied(unit)
    if Readable(controlled) and not controlled and Readable(denied) and denied then
        return TAP_DENIED_COLOR
    end
    local r, g, b = UnitSelectionColor(unit)
    if not Readable(r) or not Readable(g) or not Readable(b) then
        return nil
    end
    reactionColor:SetRGB(r, g, b)
    return reactionColor
end

-- The color the game gives a health bar (see UnitFrameHealthBar_Update).
---@param bar SeamlessUnitframes.HealthColor.HealthBar
local function DefaultColor(bar, fill)
    if not fill and Readable(bar.lockColor) and bar.lockColor then
        return 1, 1, 1
    end
    if Readable(bar.unit) then
        local connected = UnitIsConnected(bar.unit)
        if Readable(connected) and not connected then
            return 0.5, 0.5, 0.5
        end
    end
    return 0, 1, 0
end

-- Our color for the bar, or nil to leave it to the game.
---@param bar SeamlessUnitframes.HealthColor.HealthBar
---@param key string
---@return ColorMixin?
local function BarColor(bar, key, character)
    local mode = app.db.profile.unitFrames[key].healthBarColor
    if character then
        if mode == "class" or mode == "classReaction" then
            return RAID_CLASS_COLORS[character.class] or previewClassColors[character.class]
        elseif mode == "reaction" then
            -- Match unit selection colors rather than the muted reputation bar palette.
            reactionColor:SetRGB(character.reaction <= 4 and 1 or 0, character.reaction >= 4 and 1 or 0, 0)
            return reactionColor
        end
        return nil
    end
    local unit = bar.unit
    if mode == "default" or not Readable(unit) then
        return nil
    end
    local exists, connected = UnitExists(unit), UnitIsConnected(unit)
    if not Readable(exists) or not exists or not Readable(connected) or not connected then
        return nil
    end
    -- A pet has no class; it takes its owner's. In a vehicle the pet frame shows the player.
    local classUnit = key == "pet" and "player" or unit
    if mode == "class" then
        return ClassColor(classUnit)
    elseif mode == "reaction" then
        return ReactionColor(unit)
    end
    return ClassColor(classUnit) or ReactionColor(unit)
end

---@param bar SeamlessUnitframes.HealthColor.HealthBar
---@param key string
local function Apply(bar, key, character)
    if settingAtlas or app.legacyLayout:IsWriting() then
        return
    end
    local atlas, texture = app.legacyLayout:HealthAtlas(bar, key)
    if not atlas then
        return
    end
    character = character or (app.previewCharacters and app.previewCharacters:Get(bar.unitFrame, key))
    local color = BarColor(bar, key, character)
    local fill = app.GetHealthBarTexture and app.GetHealthBarTexture()
    local useStatusAtlas = not fill and color and app.legacyLayout:HasHealthStatus(atlas)
    if fill or useStatusAtlas then
        -- Reassert on native updates even if our own logical name is unchanged:
        -- the client may have just reset the underlying fill to green.
        if not SetAtlas(texture, useStatusAtlas and atlas .. "-Status" or atlas, fill) then
            return
        end
        if color then
            bar:SetStatusBarColor(color:GetRGB())
        else
            bar:SetStatusBarColor(DefaultColor(bar, fill))
        end
        colored[bar] = true
    elseif colored[bar] then
        if not SetAtlas(texture, atlas) then
            return
        end
        colored[bar] = nil
        bar:SetStatusBarColor(DefaultColor(bar))
    end
    if key == "player" then
        app.legacyLayout:PlayerLoss(color, fill)
    end
end

-- Colors one health bar if it belongs to a unit frame in app.unitFrames.
---@param bar StatusBar?
local function Update(bar)
    ---@cast bar SeamlessUnitframes.HealthColor.HealthBar?
    if not app.legacyLayout:CheckRegion(bar, "health update", { "GetStatusBarTexture", "SetStatusBarColor" }) then
        return
    end
    if not Readable(bar.unitFrame) then
        return
    end
    local key = unitFrames:KeyOf(bar.unitFrame)
    if not key then
        return
    end
    ---@cast bar SeamlessUnitframes.HealthColor.HealthBar
    if not known[bar] then
        -- The game swaps the fill atlas on its own (target classification, vehicles, party art);
        -- put the white one back each time.
        local texture = bar:GetStatusBarTexture()
        if not app.legacyLayout:CheckRegion(texture, "health color hook", { "SetAtlas" }) then
            return
        end
        -- Install the layout invalidation hook before our repaint hooks.
        if not app.legacyLayout:HealthAtlas(bar, key) then
            return
        end
        known[bar] = key
        hooksecurefunc(texture, "SetAtlas", function()
            if not settingAtlas then
                Apply(bar, key)
            end
        end)
        hooksecurefunc(bar, "SetStatusBarTexture", function()
            if not settingAtlas then
                Apply(bar, key)
            end
        end)
    end
    Apply(bar, key)
end

local function ApplyAll()
    for bar, key in pairs(known) do
        Apply(bar, key)
    end
end

function module:ApplyPreview(frame, key)
    local character = app.previewCharacters and app.previewCharacters:Get(frame, key)
    Apply(frame.healthbar, key, character)
end

function module:OnInitialize()
    -- Every unit frame runs this on a unit change and on max health changes.
    hooksecurefunc("UnitFrameHealthBar_Update", Update)
end

function module:OnEnable()
    -- A reaction changes without a health update: PvP flags, a mob turning hostile, tapping.
    self:RegisterEvent("UNIT_FACTION", ApplyAll)
    self:RegisterEvent("ADDON_LOADED", "OnAddonLoaded")
    self:Refresh()
end

-- A load-on-demand media pack may supply the saved texture after login.
function module:OnAddonLoaded()
    if app.GetHealthBarTexture() ~= lastRefreshedFill then
        self:Refresh()
    end
end

-- A native layout repair only invalidates its owner's health bar.
function module:RefreshFrame(frame)
    if Readable(frame.healthbar) and frame.healthbar then
        Update(frame.healthbar)
    end
end

-- Recolors every health bar, after a setting changed.
function module:Refresh()
    lastRefreshedFill = app.GetHealthBarTexture and app.GetHealthBarTexture()
    for _, frame in ipairs(unitFrames:All()) do
        self:RefreshFrame(frame)
    end
    -- Party frames are pooled and may have been swapped; recolor every bar ever seen as well.
    ApplyAll()
    log:debug(L["Health bar colors refreshed"])
end

function module:OnProfileRefresh()
    self:Refresh()
end
