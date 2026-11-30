---@type string, SeamlessCastbar
local _, app = ...

local L = LibStub("AceLocale-3.0"):GetLocale("Seamless")

-- Cast time and spell rank text. The player bar has the game's own cast time text, switched on
-- by its Edit Mode "Show Cast Time" setting; we only change how it reads. Target and focus bars
-- have none, so they get one of ours, to the right of the bar like the player's.

---@param value any
local function known(value)
    return not (issecretvalue and issecretvalue(value)) and value ~= nil
end
app.Known = known

-- Cast time formats by profile value, and their order in menus.
app.castTimeFormats = {
    REMAINING = L["Remaining (1.3)"],
    REMAINING_TOTAL = L["Remaining / total (1.3 / 2.5)"],
    ELAPSED_TOTAL = L["Elapsed / total (1.2 / 2.5)"],
}
app.castTimeFormatOrder = { "REMAINING", "REMAINING_TOTAL", "ELAPSED_TOTAL" }

---@param elapsed number seconds since the cast started
---@param total number cast or channel length
---@param format "REMAINING"|"REMAINING_TOTAL"|"ELAPSED_TOTAL"
---@param decimals integer
---@return string
function app.FormatCastTime(elapsed, total, format, decimals)
    local pattern = "%." .. decimals .. "f"
    elapsed = math.min(math.max(elapsed, 0), total)
    local remaining = total - elapsed
    if format == "REMAINING" then
        return pattern:format(remaining)
    end
    local first = format == "ELAPSED_TOTAL" and elapsed or remaining
    return L["%s / %s (cast time)"]:format(pattern:format(first), pattern:format(total))
end

-- Our cast time text on bars without the game's own.
---@type table<StatusBar, FontString>
local timeTexts = {}

---@param bar StatusBar
---@return FontString
local function timeText(bar)
    local text = timeTexts[bar]
    if not text then
        text = bar:CreateFontString(nil, "OVERLAY", "SystemFont_Shadow_Small")
        text:SetPoint("LEFT", bar, "RIGHT", 4, 0)
        timeTexts[bar] = text
    end
    return text
end

-- TargetSpellBarTemplate is 150 x 10 in the client. Anchor its regions directly
-- to the bar without reading its dimensions or any cast-dependent text widths.
local unitLayouts = {}

function app.ApplyUnitBarLayout(bar, settings, time)
    local inside = settings and settings.textInsideBar
    local iconInside = inside and settings.iconInsideBar and bar.Icon ~= nil
    local timerInside = inside and settings.castTime.enabled
    local previous = unitLayouts[bar]
    if not inside and not previous then
        return
    end
    if previous and inside and previous.icon == iconInside and previous.timer == timerInside then
        return
    end
    unitLayouts[bar] = inside and { icon = iconInside, timer = timerInside } or nil

    local name, icon, border = bar.Text, bar.Icon, bar.TextBorder
    if border then
        border:SetShown(not inside)
    end
    if icon then
        icon:ClearAllPoints()
        if iconInside then
            icon:SetSize(8, 8)
            icon:SetPoint("LEFT", bar, "LEFT", 3, 0)
        else
            -- Restore the SmallCastingBarFrameTemplate icon geometry.
            icon:SetSize(20, 20)
            icon:SetPoint("RIGHT", bar, "LEFT", -2, -5)
        end
    end

    if name then
        name:ClearAllPoints()
        name:SetWordWrap(not inside)
        if inside then
            name:SetJustifyH("LEFT")
            name:SetPoint("LEFT", bar, "LEFT", iconInside and 14 or 3, 0)
            name:SetPoint("RIGHT", bar, "RIGHT", timerInside and -72 or -3, 0)
        else
            name:SetJustifyH("CENTER")
            name:SetPoint("TOPLEFT", bar, "TOPLEFT", 0, -8)
            name:SetPoint("TOPRIGHT", bar, "TOPRIGHT", 0, -8)
        end
    end

    time = time or timeTexts[bar] or (timerInside and timeText(bar))
    if time then
        time:ClearAllPoints()
        time:SetWidth(inside and 66 or 0)
        time:SetJustifyH(inside and "RIGHT" or "CENTER")
        if inside then
            time:SetPoint("RIGHT", bar, "RIGHT", -3, 0)
        else
            time:SetPoint("LEFT", bar, "RIGHT", 4, 0)
        end
    end
end

---@param bar StatusBar
function app.UpdateCastTime(bar)
    local own = not bar.CastTimeText
    local barSettings = app.Settings(bar)
    local settings = barSettings and barSettings.castTime
    if own then
        app.ApplyUnitBarLayout(bar, barSettings)
    end
    if not (settings and settings.enabled) then
        if own and timeTexts[bar] then
            timeTexts[bar]:Hide()
        end
        return
    end
    -- After a cast ends the bar keeps showing its last time while it fades.
    local casting = known(bar.casting) and bar.casting
    local channeling = known(bar.channeling) and bar.channeling
    if not (casting or channeling) then
        return
    end
    local value = bar:GetValue()
    local _, total = bar:GetMinMaxValues()
    if not known(value) or not known(total) or total <= 0 then
        if own and timeTexts[bar] then
            timeTexts[bar]:Hide()
        end
        return
    end
    -- A channel's bar runs down: its value is the time left.
    local elapsed = channeling and total - value or value
    local label = app.FormatCastTime(elapsed, total, settings.format, settings.decimals)
    if own then
        local text = timeText(bar)
        text:SetText(label)
        text:Show()
    else
        bar.CastTimeText:SetText(label)
    end
end

---@param bar StatusBar
function app.RestoreCastTime(bar)
    app.ApplyUnitBarLayout(bar)
    if timeTexts[bar] then
        timeTexts[bar]:Hide()
    end
end

-- The spell name as the game set it, and the label we replaced it with.
---@type table<StatusBar, { name: string, label: string }>
local names = {}

---@param bar StatusBar
function app.RestoreName(bar)
    local changed = names[bar]
    names[bar] = nil
    if changed and bar.Text then
        local text = bar.Text:GetText()
        if known(text) and text == changed.label then
            bar.Text:SetText(changed.name)
        end
    end
end

---@param bar StatusBar
function app.UpdateName(bar)
    if not (app.Settings(bar) and app.Settings(bar).rank.enabled) then
        app.RestoreName(bar)
        return
    end
    local fontString = bar.Text
    local casting = known(bar.casting) and bar.casting
    local channeling = known(bar.channeling) and bar.channeling
    if not fontString or not (casting or channeling) then
        return
    end
    local name, spellID = fontString:GetText(), bar.spellID
    if not known(name) or not name or name == "" or not known(spellID) then
        return
    end
    local changed = names[bar]
    if changed and name == changed.label then
        return
    end
    local rank = C_Spell.GetSpellSubtext(spellID)
    if not known(rank) or not rank or rank == "" then
        names[bar] = nil
        return
    end
    local label = L["%s (%s) (spell and rank)"]:format(name, rank)
    names[bar] = { name = name, label = label }
    fontString:SetText(label)
end

-- The player bar shows the spell icon only while it is locked to the player frame.
---@type table<StatusBar, true>
local icons = {}
local fallbackIcons = {}

---@param bar StatusBar
function app.RestoreIcon(bar)
    local fallback = fallbackIcons[bar]
    if fallback then
        local texture = bar.Icon:GetTexture()
        if known(texture) and texture == fallback then
            bar.Icon:SetTexture(nil)
        end
        fallbackIcons[bar] = nil
    end
    if icons[bar] then
        icons[bar] = nil
        if bar.look == "CLASSIC" then
            bar.Icon:Hide()
        end
    end
end

---@param bar StatusBar
function app.UpdateIcon(bar)
    if app.BarKey(bar) ~= "player" or not bar.Icon then
        return
    end
    if not (app.Settings(bar) and app.Settings(bar).icon.enabled) then
        app.RestoreIcon(bar)
        return
    end
    local texture = bar.Icon:GetTexture()
    if not (issecretvalue and issecretvalue(texture)) and not texture then
        -- The client does not assign a spell texture until the first cast after a reload.
        bar.Icon:SetTexture("Interface\\Icons\\INV_Misc_QuestionMark")
        fallbackIcons[bar] = bar.Icon:GetTexture()
    end
    if bar.look == "CLASSIC" then
        icons[bar] = true
        bar.Icon:Show()
    end
end
