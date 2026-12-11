---@type string, SeamlessDamageMeter
local _, app = ...

local L = LibStub("AceLocale-3.0"):GetLocale("Seamless")

app.windows = {}
app.windowFrames = {}
local HEADER_HEIGHT = 32
local SESSION_MENU_MAX_HEIGHT = 240
local CreateRow
local SELECTOR_FONT = "GameFontNormalMed1"
local statisticMeasure
local BAR_TEXTURES = "Interface\\AddOns\\SeamlessDamageMeter\\Textures\\"

local CASTING_BAR_ART = "Interface\\CastingBar\\UICastingBar2x"

local function LayoutBar(row, config, showIcon)
    local castBar = app:GetWindowSetting(config, "barStyle") ~= "simple"
    local rowHeight = app:GetWindowRowHeight(config)
    local iconWidth = showIcon and rowHeight or 0
    if row.castBarStyle ~= castBar then
        row.castBarStyle = castBar
        row.fill:SetTexture(BAR_TEXTURES .. (castBar and "casting_bar_fill.tga" or "ShadedBar.tga"))
        row.background:ClearAllPoints()
        if castBar then
            -- Use the same casting bar regions and outsets as the Details skin for Blizzard's meter.
            row.background:SetTexture(CASTING_BAR_ART)
            row.background:SetTexCoord(0.0009765625, 0.4130859375, 0.3671875, 0.41796875)
            row.background:SetPoint("TOPLEFT", row, "TOPLEFT", -1, 1)
            row.background:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 1, -1)
        else
            row.background:SetColorTexture(0, 0, 0, 0.35)
            row.background:SetAllPoints(row)
        end
        row.border:SetShown(castBar)
    end
    row:ClearAllPoints()
    if castBar then
        local fontSize = app:GetWindowSetting(config, "fontSize")
        local barHeight = math.max(6, rowHeight - fontSize - 4)
        row:SetHeight(barHeight)
        row:SetPoint("BOTTOMLEFT", row.entry, "BOTTOMLEFT", iconWidth + 2, 2)
        row:SetPoint("BOTTOMRIGHT", row.entry, "BOTTOMRIGHT", -6, 2)
        return barHeight / 2 + fontSize * 0.45 + 1
    end
    row:SetHeight(rowHeight)
    row:SetPoint("TOPLEFT", row.entry, "TOPLEFT", iconWidth, 0)
    row:SetPoint("TOPRIGHT", row.entry, "TOPRIGHT", -4, 0)
    return 0
end

local function UpdateInteraction(frame)
    local enabled = not frame.config.noninteractive or (app.IsEditingWindows and app:IsEditingWindows()) or false
    for _, region in ipairs({ frame, frame.body, frame.title, frame.session, frame.resize, frame.scrollbar }) do
        region:EnableMouse(enabled)
        region:EnableMouseWheel(enabled)
    end
    frame.statistic:EnableMouse(enabled and not app:GetWindowSetting(frame.config, "hideTypeSelector"))
    frame.resize:EnableMouse(enabled and not app:GetWindowSetting(frame.config, "lockSize"))
end

-- Toggles a dropdown above its selector, aligned to the selector's right edge or, with `side`
-- "LEFT", its left edge; the menu manager flips/clamps at screen edges.
local function OpenMenuAbove(owner, generator, side)
    local manager = Menu.GetManager()
    local open = manager:GetOpenMenu()
    if open and open:GetOwnerRegion() == owner then
        manager:CloseMenu(open)
        return nil
    end
    local root = MenuUtil.CreateRootMenuDescription(MenuVariants.GetDefaultContextMenuMixin())
    Menu.PopulateDescription(generator, owner, root)
    side = side or "RIGHT"
    local anchor = AnchorUtil.CreateAnchor("BOTTOM" .. side, owner, "TOP" .. side, 0, 2)
    local menu = manager:OpenMenu(owner, root, anchor)
    if menu then
        PlaySound(SOUNDKIT.IG_MAINMENU_OPTION_CHECKBOX_ON)
    end
    return menu
end

-- GLOBAL_MOUSE_DOWN closes open menus unless the frame under the cursor claims the press.
local function HandlesMenuToggle(_, buttonName, event)
    return event == "GLOBAL_MOUSE_DOWN" and buttonName == "LeftButton"
end

local function ScrollOffsetKey(frame)
    return frame.favorites and frame.favorites:IsShown() and "favoriteOffset" or "offset"
end

local function Label(parent, font)
    return parent:CreateFontString(nil, "OVERLAY", font or "GameFontHighlightSmall")
end

local function AtlasButton(button, normal, pressed, highlight)
    button:SetText("")
    button:SetNormalAtlas(normal)
    button:SetPushedAtlas(pressed)
    button:SetHighlightAtlas(highlight)
end

local function Button(parent, text, width, callback)
    local button = CreateFrame("Button", nil, parent)
    button:SetSize(width, 22)
    button:SetNormalFontObject("GameFontHighlightSmall")
    button:SetHighlightFontObject("GameFontNormalSmall")
    button:SetText(text)
    button:SetScript("OnClick", callback)
    return button
end

local function Selector(parent, callback, compact)
    local button = Button(parent, "", 100, callback)
    button.text = Label(button, SELECTOR_FONT)
    button.text:SetPoint("LEFT", compact and 0 or 25, compact and 0 or 3)
    button.text:SetPoint("RIGHT", 0, compact and 0 or 3)
    button.text:SetJustifyH(compact and "CENTER" or "LEFT")
    button.text:SetWordWrap(false)
    if compact then
        local background = button:CreateTexture(nil, "BACKGROUND")
        background:SetAtlas("common-dropdown-c-button")
        background:SetPoint("TOPLEFT", -7, 7)
        background:SetPoint("BOTTOMRIGHT", 7, -7)
        local arrow = button:CreateTexture(nil, "OVERLAY")
        arrow:SetAtlas("common-dropdown-c-button-hover-arrow", true)
        arrow:SetPoint("BOTTOM", 0, -5)
        arrow:Hide()
        button:SetScript("OnEnter", function()
            background:SetAtlas("common-dropdown-c-button-hover-2")
            arrow:Show()
        end)
        button:SetScript("OnLeave", function()
            background:SetAtlas("common-dropdown-c-button")
            arrow:Hide()
        end)
        button:SetScript("OnMouseDown", function()
            background:SetAtlas("common-dropdown-c-button-pressed-2")
        end)
        button:SetScript("OnMouseUp", function()
            background:SetAtlas("common-dropdown-c-button-hover-2")
        end)
    else
        local arrow = button:CreateTexture(nil, "ARTWORK")
        arrow:SetAtlas("common-dropdown-a-button-shadowless", true)
        arrow:SetPoint("CENTER", button, "LEFT", 12.5, 0)
        button.arrow = arrow
        button:SetScript("OnEnter", function()
            arrow:SetAtlas("common-dropdown-a-button-hover-shadowless", true)
        end)
        button:SetScript("OnLeave", function()
            arrow:SetAtlas("common-dropdown-a-button-shadowless", true)
        end)
        button:SetScript("OnMouseDown", function()
            arrow:SetAtlas("common-dropdown-a-button-pressed-shadowless", true)
        end)
        button:SetScript("OnMouseUp", function()
            arrow:SetAtlas("common-dropdown-a-button-hover-shadowless", true)
        end)
    end
    return button
end

local function AnchorCoordinates(frame, point)
    local x = point:find("LEFT") and frame:GetLeft() or point:find("RIGHT") and frame:GetRight() or frame:GetCenter()
    local _, centerY = frame:GetCenter()
    local y = point:find("TOP") and frame:GetTop() or point:find("BOTTOM") and frame:GetBottom() or centerY
    return x * frame:GetEffectiveScale(), y * frame:GetEffectiveScale()
end

function app:IsWindowCollapsed(config)
    return config.collapsed and not (self.IsEditingWindows and self:IsEditingWindows())
end

local function CollapseOffset(config)
    if not app:IsWindowCollapsed(config) then
        return 0
    end
    local point = app:GetWindowSetting(config, "point")
    local fraction = point:find("TOP") and 0 or point:find("BOTTOM") and 1 or 0.5
    return (app:GetWindowSetting(config, "height") - HEADER_HEIGHT) * fraction
end

function app:PositionWindow(frame)
    local config = frame.config
    frame.positioning = true
    frame:ClearAllPoints()
    frame:SetPoint(
        self:GetWindowSetting(config, "point"),
        frame.anchorTarget or UIParent,
        self:GetWindowSetting(config, "relativePoint"),
        self:GetWindowSetting(config, "x"),
        self:GetWindowSetting(config, "y") + CollapseOffset(config)
    )
    frame.positioning = nil
end

function app:SaveWindowPosition(frame)
    local config = frame.config
    local x, y = AnchorCoordinates(frame, app:GetWindowSetting(config, "point"))
    local targetX, targetY =
        AnchorCoordinates(frame.anchorTarget or UIParent, app:GetWindowSetting(config, "relativePoint"))
    x, y = (x - targetX) / frame:GetEffectiveScale(), (y - targetY) / frame:GetEffectiveScale() - CollapseOffset(config)
    config.position.x, config.position.y = x, y
end

local function SaveGeometry(frame, resizing)
    frame:StopMovingOrSizing()
    if not frame.editing then
        return
    end
    frame.editing = nil
    local config = frame.config
    if not resizing and config.anchorTo then
        -- A moved window leaves its anchor window and stays where it was dropped.
        config.anchorTo = nil
        config.position.relativePoint = app:GetWindowSetting(config, "point")
        frame.anchorTarget = UIParent
    end
    app:SaveWindowPosition(frame)
    if resizing and not app:IsWindowCollapsed(config) then
        config.overrides.width = frame:GetWidth()
        if not app:GetWindowSetting(config, "fixedHeight") then
            config.overrides.height = frame:GetHeight()
        end
    end
    frame:SetUserPlaced(false)
    app:RebuildWindows()
end

function app:HideWindows()
    for _, frame in ipairs(self.windows) do
        frame:Hide()
    end
end

function app:AddWindow()
    local profile = self.db.profile
    self:PrepareWindowSettings()
    local id = self:GetUnusedWindowSlot()
    if not id then
        self.core.logger:chat(L["All %d meter windows are already active."]:format(self.MAX_WINDOWS))
        return
    end
    self:SetWindowEnabled(profile.windows[id], true)
end

function app:SetWindowEnabled(config, enabled)
    config.enabled = enabled
    if enabled then
        config.hidden = false
    end
    self:RebuildWindows()
end

-- The type selector opens its menu like the other window dropdowns; favorite rows open it at the cursor.
function app:ShowStatisticMenu(frame, favoriteSlot, owner)
    local config = frame.config
    local function GenerateMenu(_, root)
        local categories = {
            {
                L["Damage"],
                { "DamageDone", "Dps", "DamageTaken", "AvoidableDamageTaken", "EnemyDamageTaken" },
            },
            { L["Healing"], { "HealingDone", "Hps", "Absorbs" } },
            { L["Actions"], { "Interrupts", "Dispels", "Deaths" } },
            { L["Threat"], { "Threat" } },
        }
        for _, category in ipairs(categories) do
            local menu = root:CreateButton(category[1])
            for _, key in ipairs(category[2]) do
                local statistic = self:GetStatistic(key)
                if
                    (key == "Threat" and UnitDetailedThreatSituation)
                    or (self:IsAvailable() and Enum.DamageMeterType[key] ~= nil)
                then
                    menu:CreateRadio(statistic.label, function()
                        if favoriteSlot then
                            return self.db.profile.favorites[favoriteSlot] == key
                        end
                        return config.statistic == key
                    end, function()
                        if frame.config ~= config then
                            return
                        end
                        if favoriteSlot then
                            self.db.profile.favorites[favoriteSlot] = key
                            self:UpdateFavorites(frame)
                            return
                        end
                        config.statistic = key
                        frame.offset = 0
                        frame.favorites:Hide()
                        self:RefreshWindows()
                    end)
                end
            end
        end
        if favoriteSlot and self.db.profile.favorites[favoriteSlot] then
            root:CreateDivider()
            root:CreateButton(L["Clear favorite"], function()
                if frame.config == config then
                    self.db.profile.favorites[favoriteSlot] = nil
                    self:UpdateFavorites(frame)
                end
            end)
        end
    end
    if owner then
        MenuUtil.CreateContextMenu(owner, GenerateMenu)
    else
        OpenMenuAbove(frame.statistic, GenerateMenu, "LEFT")
    end
end

function app:UpdateFavorites(frame)
    local rowHeight = self:GetWindowRowHeight(frame.config)
    local spacing = self:GetWindowSetting(frame.config, "rowSpacing")
    local count = self.db.profile.maxVisibleFavorites + 1
    for _, button in ipairs(frame.favorites.buttons) do
        button.row.entry:Hide()
    end
    for slot = 1, count do
        local isSelector = slot == count
        local button = frame.favorites.buttons[slot]
        if not button then
            local row = CreateRow(frame, -1)
            row.entry:SetParent(frame.favorites)
            row.entry:EnableMouse(false)
            row:EnableMouse(false)
            row.value:Hide()
            row:SetMinMaxValues(0, 1)
            row:SetValue(1)
            button = Button(row.entry, "", 1, function(owner, mouseButton)
                if slot == self.db.profile.maxVisibleFavorites + 1 then
                    self:ShowStatisticMenu(frame, nil, owner)
                    return
                end
                local key = self.db.profile.favorites[slot]
                if mouseButton == "RightButton" or not key then
                    self:ShowStatisticMenu(frame, slot, owner)
                elseif
                    (key == "Threat" and UnitDetailedThreatSituation)
                    or (self:IsAvailable() and Enum.DamageMeterType[key] ~= nil)
                then
                    frame.config.statistic = key
                    frame.offset = 0
                    frame.favorites:Hide()
                    self:RefreshWindows()
                end
            end)
            button:RegisterForClicks("LeftButtonUp", "RightButtonUp")
            button:EnableMouse(true)
            button:SetFrameLevel(row:GetFrameLevel() + 1)
            button:SetAllPoints(row.entry)
            local highlight = button:CreateTexture(nil, "HIGHLIGHT")
            highlight:SetAtlas("UI-HUD-CoolDownManager-Bar")
            highlight:SetAllPoints(row)
            highlight:SetAlpha(0.2)
            highlight:SetBlendMode("ADD")
            button.row = row
            frame.favorites.buttons[slot] = button
        end
        local key = not isSelector and self.db.profile.favorites[slot]
        local row = button.row
        row.icon:SetTexture(key and self:GetStatistic(key).icon or "Interface\\Icons\\INV_Misc_QuestionMark")
        row.icon:SetTexCoord(0.1, 0.9, 0.1, 0.9)
        row.icon:SetSize(rowHeight, rowHeight)
        row.icon:Show()
        row.entry:SetHeight(rowHeight)
        row.entry:ClearAllPoints()
        row.entry:SetPoint("TOPLEFT", 0, -(slot - 1 - (frame.favoriteOffset or 0)) * (rowHeight + spacing))
        row.entry:SetPoint("RIGHT", 0, 0)
        row.entry:SetShown(slot > (frame.favoriteOffset or 0))
        local labelY = LayoutBar(row, frame.config, true)
        row.name:ClearAllPoints()
        row.name:SetPoint("LEFT", 3, labelY)
        row.name:SetPoint("RIGHT", -3, labelY)
        self:StyleWindowLabel(row.name, frame.config, true)
        row.name:SetText(isSelector and L["Select type"] or key and self:GetStatistic(key).label or L["+ Set favorite"])
        local color = self:GetWindowSetting(frame.config, "barColor")
        row:SetStatusBarColor(color[1], color[2], color[3], key and color[4] or 0.25)
    end
end

function app:ToggleFavorites(frame)
    if frame.detail then
        frame.detail = nil
        frame.offset = frame.sourceOffset or 0
        self:RefreshWindows()
        return
    end
    if frame.favorites:IsShown() then
        frame.favorites:Hide()
        self:RefreshWindows()
        return
    end
    for _, other in ipairs(self.windows) do
        other.favorites:Hide()
    end
    frame.favoriteOffset = 0
    if frame.config.collapsed then
        frame.config.collapsed = false
        self:ApplyWindowLayout(frame)
    end
    frame.favorites:Show()
    self:RefreshWindows()
end

local function CreateFavorites(frame)
    local overlay = CreateFrame("Frame", nil, frame)
    frame.favorites = overlay
    overlay:SetFrameLevel(frame.body:GetFrameLevel() + 1)
    overlay:SetAllPoints(frame.body)
    overlay:SetClipsChildren(true)
    overlay:EnableMouse(true)
    overlay.buttons = {}
    overlay:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then
            app:ToggleFavorites(frame)
        end
    end)
    overlay:EnableMouseWheel(true)
    overlay:SetScript("OnMouseWheel", frame:GetScript("OnMouseWheel"))
    overlay:Hide()
end

local function AddSessionDuration(description, session)
    local duration = session.durationSeconds and SecondsToClock(session.durationSeconds) or ""
    description:AddInitializer(function(button)
        local time = button:AttachFontString()
        time:SetFontObject("GameFontHighlightSmall")
        time:SetWidth(55)
        time:SetHeight(20)
        time:SetPoint("RIGHT", -8, 0)
        time:SetJustifyH("RIGHT")
        time:SetText(duration)
        local name = button.fontString
        local width = 35 + name:GetUnboundedStringWidth() + 12 + 55
        name:SetPoint("RIGHT", time, "LEFT", -12, 0)
        return width, 20
    end)
end

function app:ShowSessionMenu(frame)
    if frame.config.statistic == "Threat" then
        return
    end
    local function GenerateMenu(_, root)
        root:SetScrollMode(SESSION_MENU_MAX_HEIGHT)
        if not (self.IsEditingWindows and self:IsEditingWindows()) then
            local sessions = self.combatService:ListSessions()
            for _, session in ipairs(sessions) do
                local name = session.name ~= "" and session.name
                    or (L["Combat %s"]:format(session.archiveID or session.sessionID))
                local label = self.combatService:Describe(session, true)
                local description = root:CreateRadio(label, function()
                    return session.archiveID and frame.config.archiveID == session.archiveID
                        or (
                            not session.archiveID
                            and not frame.config.archiveID
                            and frame.config.sessionID == session.sessionID
                        )
                end, function()
                    frame.config.sessionID, frame.config.sessionName = session.sessionID, name
                    frame.config.archiveID, frame.config.sessionGeneration =
                        session.archiveID, session.sessionGeneration
                    frame.offset = 0
                    self:RefreshWindows()
                end)
                AddSessionDuration(description, session)
            end
            if #sessions > 0 then
                root:CreateDivider()
            end
        end
        for _, key in ipairs({ "Current", "Overall" }) do
            local label = key == "Current" and L["Current"] or L["Overall"]
            root:CreateRadio(label, function()
                return not frame.config.archiveID and not frame.config.sessionID and frame.config.session == key
            end, function()
                frame.config.session, frame.config.sessionID, frame.config.sessionName = key, nil, nil
                frame.config.archiveID, frame.config.sessionGeneration = nil, nil
                frame.offset = 0
                self:RefreshWindows()
            end)
        end
        local fight = self.combatService:GetMetadata(frame.config)
        if fight then
            root:CreateDivider()
            root:CreateButton(fight.pinned and L["Unpin selected fight"] or L["Pin selected fight"], function()
                self.combatService:Pin(fight.id)
            end)
            local delete = root:CreateButton(L["Delete selected saved fight"])
            delete:CreateButton(L["Confirm deletion"], function()
                self.combatService:Delete(fight.id)
            end)
            local older = root:CreateButton(L["Delete segments older than selected"])
            older:CreateButton(L["Confirm deletion (including pinned segments)"], function()
                self.combatService:DeleteOlderSegments(fight.id)
            end)
        end
        if not (self.IsEditingWindows and self:IsEditingWindows()) then
            local clear = root:CreateButton(L["Clear saved segments"])
            clear:CreateButton(L["Confirm deletion (including pinned segments)"], function()
                self.combatService:ClearHistory()
            end)
        end
    end
    local menu = OpenMenuAbove(frame.session, GenerateMenu)
    if menu and menu.ScrollBox and menu.ScrollBox:IsShown() then
        menu.ScrollBox:ScrollToEnd(true)
    end
end

local function HideRowTooltip(row)
    local tooltip = app.detailTooltip
    if tooltip and tooltip.owner == row then
        tooltip.owner, tooltip.breakdown = nil, nil
        tooltip:Hide()
    end
end

local function IsPublic(value)
    return not (issecretvalue and issecretvalue(value))
end

local function PublicClassFilename(value)
    if IsPublic(value) and value and value ~= "" then
        return value
    end
end

-- ClassIconsTWW.blp uses 64px cells on a 512px sheet, with 2px padding per side.
local CLASS_ICON_CELLS = {
    WARRIOR = { 0, 0 },
    MAGE = { 1, 0 },
    ROGUE = { 2, 0 },
    DRUID = { 3, 0 },
    EVOKER = { 4, 0 },
    HUNTER = { 0, 1 },
    SHAMAN = { 1, 1 },
    PRIEST = { 2, 1 },
    WARLOCK = { 3, 1 },
    PALADIN = { 0, 2 },
    DEATHKNIGHT = { 1, 2 },
    MONK = { 2, 2 },
    DEMONHUNTER = { 3, 2 },
}

local function SetClassIcon(icon, config, classFilename)
    local cell = CLASS_ICON_CELLS[classFilename]
    if not cell or app:GetWindowSetting(config, "barStyle") == "simple" then
        return false
    end
    local x, y = cell[1] * 64, cell[2] * 64
    icon:SetTexture(BAR_TEXTURES .. "ClassIconsTWW.blp")
    icon:SetTexCoord((x + 2) / 512, (x + 62) / 512, (y + 2) / 512, (y + 62) / 512)
    return true
end

local function HasShareTotal(total)
    return IsPublic(total) and type(total) == "number" and total > 0
end

local function Percentage(amount, total)
    if HasShareTotal(total) and IsPublic(amount) and type(amount) == "number" then
        return math.floor(amount / total * 100 + 0.5)
    end
end

local TOTAL_COLUMN_DIGITS = 6
local RATE_COLUMN_DIGITS = 4

local function ColumnDigits(value, limit)
    if not IsPublic(value) then
        return limit
    end
    if type(value) == "number" then
        return math.min(limit, #string.format("%.0f", value))
    end
    return 1
end

local function UsesFraction(value)
    return not IsPublic(value) or (type(value) == "number" and math.abs(value) < 100 and value % 1 ~= 0)
end

local function IncludeColumnValues(columns, source, total)
    columns.totalDigits = math.max(columns.totalDigits, ColumnDigits(source.totalAmount, TOTAL_COLUMN_DIGITS))
    if columns.rate then
        columns.rateDigits = math.max(columns.rateDigits, ColumnDigits(source.amountPerSecond, RATE_COLUMN_DIGITS))
        columns.rateDecimal = columns.rateDecimal or UsesFraction(source.amountPerSecond)
    end
    local share
    if columns.threat then
        share = source.threatPercentage
    else
        share = Percentage(source.totalAmount, total)
    end
    if not IsPublic(share) then
        columns.shareDigits = math.max(columns.shareDigits, 3)
    elseif share ~= nil then
        columns.shareDigits = math.max(columns.shareDigits, #string.format("%d", share))
    end
end

local function SetNumericText(label, value, rate, scale)
    if not IsPublic(value) then
        label:SetFormattedText(rate and "%.1f" or "%.0f", value)
    elseif type(value) == "number" then
        local rounded = string.format("%.0f", value)
        if rate and UsesFraction(value) then
            label:SetFormattedText("%.1f", value)
        else
            label:SetText(BreakUpLargeNumbers(tonumber(rounded)))
        end
        -- Keep the columns aligned and size unusually large public numbers on their own.
        local digits = #rounded
        local typicalDigits = rate and RATE_COLUMN_DIGITS or TOTAL_COLUMN_DIGITS
        if digits > typicalDigits then
            local groupedLength = digits + math.floor((digits - 1) / 3)
            local typicalLength = typicalDigits + math.floor((typicalDigits - 1) / 3)
            scale = scale * typicalLength / groupedLength
        end
    else
        label:SetText("")
    end
    label:SetTextScale(scale)
end

-- Measure fixed samples in the chosen font, never the combat text itself.
local percentageMeasure, totalMeasure, rateMeasure
local function SetRowValues(row, config, amount, rate, percentage, enemyPercentage, columns)
    local labelY = LayoutBar(row, config, app:GetWindowSetting(config, "showIcons"))
    app:StyleWindowLabel(row.name, config, true)
    local labels = { row.enemyPercentageValue, row.value, row.secondaryValue, row.percentageValue }
    local gap = 2
    if not percentageMeasure then
        percentageMeasure = Label(UIParent)
        percentageMeasure:Hide()
        totalMeasure = Label(UIParent)
        totalMeasure:Hide()
        rateMeasure = Label(UIParent)
        rateMeasure:Hide()
    end
    percentageMeasure:SetText(string.rep("8", math.max(1, columns.shareDigits or 3)) .. "%")
    app:StyleWindowLabel(percentageMeasure, config, true)
    local totalSample = tonumber(string.rep("8", columns.totalDigits or TOTAL_COLUMN_DIGITS))
    local rateSample = tonumber(string.rep("8", columns.rateDigits or RATE_COLUMN_DIGITS))
    totalMeasure:SetText(BreakUpLargeNumbers(totalSample))
    local rateSuffix = (columns.rateDecimal or columns.rateDigits == nil) and ".8" or ""
    rateMeasure:SetText(BreakUpLargeNumbers(rateSample) .. rateSuffix)
    app:StyleWindowLabel(totalMeasure, config, true)
    app:StyleWindowLabel(rateMeasure, config, true)
    local percentageWidth = math.ceil(percentageMeasure:GetStringWidth()) + 1
    local totalWidth = math.ceil(totalMeasure:GetStringWidth()) + 1
    local rateWidth = math.ceil(rateMeasure:GetStringWidth()) + 1
    local rateFirst = columns.rateFirst
    local widths = {
        percentageWidth,
        rateFirst and rateWidth or totalWidth,
        rateFirst and totalWidth or rateWidth,
        percentageWidth,
    }
    local numbers = app:GetWindowSetting(config, "numbers")
    local complete = numbers ~= "minimal" and numbers ~= "compact"
    local showPercentage = columns.share and (complete or (numbers == "compact" and not columns.rate))
    local showEnemy = columns.enemy and complete
    local shown = { showEnemy, true, columns.rate and numbers ~= "minimal", showPercentage }
    local fixedWidth = (showPercentage and percentageWidth + gap or 0) + (showEnemy and percentageWidth + gap or 0)
    local numericWidth = widths[2] + (shown[3] and widths[3] or 0)
    local available = app:GetWindowSetting(config, "width")
        - (app:GetWindowSetting(config, "showIcons") and app:GetWindowRowHeight(config) or 0)
        - 36
    -- Give names at least a third of the usable line before reducing the numeric font.
    local budget = available * 2 / 3 - fixedWidth - (shown[3] and gap or 0)
    local factor = math.min(1, math.max(1, budget) / numericWidth)
    local offset = 3
    for index = 4, 1, -1 do
        local label = labels[index]
        app:StyleWindowLabel(label, config, true)
        label:SetJustifyH("RIGHT")
        label:ClearAllPoints()
        local width = widths[index] * ((index == 1 or index == 4) and 1 or factor)
        label:SetWidth(width)
        label:SetShown(shown[index] and true or false)
        if shown[index] then
            label:SetPoint("RIGHT", row, "RIGHT", -offset, labelY)
            offset = offset + width + gap
        end
    end
    row.name:ClearAllPoints()
    row.name:SetPoint("LEFT", 2, labelY)
    row.name:SetPoint(
        "RIGHT",
        showEnemy and enemyPercentage ~= nil and row.enemyPercentageValue or row.value,
        "LEFT",
        -math.max(4, gap),
        0
    )
    local primary, secondary = amount, rate
    if rateFirst then
        primary, secondary = rate, amount
    end
    SetNumericText(row.value, primary, rateFirst, factor)
    SetNumericText(row.secondaryValue, secondary, not rateFirst, factor)
    if not IsPublic(percentage) or percentage ~= nil then
        row.percentageValue:SetFormattedText("%d%%", percentage)
    else
        row.percentageValue:SetText("")
    end
    if enemyPercentage ~= nil then
        row.enemyPercentageValue:SetFormattedText("%d%%", enemyPercentage)
    else
        row.enemyPercentageValue:SetText("")
    end
end

local function CreateDetailTooltip()
    local tooltip = CreateFrame("Frame", nil, UIParent)
    tooltip:SetFrameStrata("TOOLTIP")
    tooltip:SetClampedToScreen(true)
    tooltip:EnableMouse(false)
    tooltip.rows = {}
    local background = tooltip:CreateTexture(nil, "BACKGROUND", nil, -1)
    background:SetColorTexture(0, 0, 0, 1)
    background:SetAllPoints()
    tooltip.body = CreateFrame("Frame", nil, tooltip)
    tooltip.body:SetPoint("TOPLEFT", 5, -5)
    tooltip.body:SetPoint("BOTTOMRIGHT", -5, 5)
    tooltip.body:SetClipsChildren(true)
    tooltip.body:EnableMouse(false)
    tooltip.targetLabel = Label(tooltip.body)
    tooltip.targetLabel:SetJustifyH("LEFT")
    tooltip.targetLabel:SetWordWrap(false)
    tooltip.targetMessage = Label(tooltip.body)
    tooltip.targetMessage:SetJustifyH("LEFT")
    tooltip.targetMessage:SetWordWrap(true)
    tooltip:Hide()
    return tooltip
end

local function UpdateDetailRow(bar, spell, index, config, details, source, targetDetails, inCombat, showEnemy)
    local rowHeight = app:GetWindowRowHeight(config)
    local spacing = app:GetWindowSetting(config, "rowSpacing")
    local statistic = app:GetStatistic(config.statistic)
    local showRate = not details.deathEvents and statistic.key ~= "Interrupts" and statistic.key ~= "Dispels"
    bar.entry:SetHeight(rowHeight)
    bar.entry:ClearAllPoints()
    bar.entry:SetPoint("TOPLEFT", 0, -(index - 1) * (rowHeight + spacing))
    bar.entry:SetPoint("RIGHT", 0, 0)
    bar.icon:SetShown(app:GetWindowSetting(config, "showIcons"))
    bar.icon:SetSize(rowHeight, rowHeight)
    local spellID = spell.spellID
    if IsPublic(spellID) and spellID == nil then
        spellID = spell.spellId
    end
    if IsPublic(spellID) and type(spellID) ~= "number" then
        spellID = nil
    end
    local event = details.deathEvents and spell.event
    local melee = IsPublic(event) and event == "SWING_DAMAGE"
    local unitDetails = spell.combatSpellDetails
    if not app.live:IsReadableTable(unitDetails) then
        unitDetails = nil
    end
    local name = spell.spellName
    if IsPublic(name) and (name == nil or name == "") then
        -- Both spell lookups accept secret identifiers in tainted addon code.
        if not IsPublic(spellID) or spellID ~= nil then
            name = C_Spell.GetSpellName(spellID)
        end
        if IsPublic(name) and (name == nil or name == "") then
            name = UNKNOWN
        end
        if melee then
            name = L["Melee"]
        elseif IsPublic(event) and event == "ENVIRONMENTAL_DAMAGE" then
            local environmentalType = spell.environmentalType
            if IsPublic(environmentalType) and type(environmentalType) == "string" then
                name = _G["ACTION_ENVIRONMENTAL_DAMAGE_" .. string.upper(environmentalType)] or name
            end
        end
    end
    local unit = spell.creatureName
    if IsPublic(unit) and (unit == nil or unit == "") then
        unit = spell.sourceName
        if unitDetails then
            unit = unitDetails.unitName
        end
    end
    if not inCombat and (not IsPublic(unit) or (unit ~= nil and unit ~= "")) then
        bar.name:SetFormattedText(L["%s (%s)"], name, unit)
    else
        bar.name:SetText(name)
    end
    local detailClass = unitDetails and PublicClassFilename(unitDetails.unitClassFilename)
    local specIconID = unitDetails and unitDetails.specIconID
    if melee then
        spellID = 88163
    end
    -- Newer clients can restrict specialization icons in combat; only inspect public IDs.
    if not IsPublic(specIconID) or (specIconID and specIconID ~= 0) then
        bar.icon:SetTexture(specIconID)
        bar.icon:SetTexCoord(0.1, 0.9, 0.1, 0.9)
    elseif detailClass then
        bar.icon:SetAtlas(GetClassAtlas(detailClass))
    else
        local texture
        if not IsPublic(spellID) or spellID ~= nil then
            texture = C_Spell.GetSpellTexture(spellID)
        end
        bar.icon:SetTexture(texture)
        bar.icon:SetTexCoord(0.1, 0.9, 0.1, 0.9)
    end
    local amount = spell.totalAmount
    if IsPublic(amount) and amount == nil then
        amount = spell.amount
    end
    if IsPublic(amount) and amount == nil then
        amount = 0
    end
    local rate = spell.amountPerSecond
    local total = spell.isTarget and targetDetails.totalAmount or details.totalAmount
    local percentage = Percentage(amount, total)
    local enemyPercentage = spell.isTarget and spell.enemyShare and math.floor(spell.enemyShare + 0.5) or nil
    SetRowValues(bar, config, amount, rate, percentage, enemyPercentage, {
        rate = showRate,
        rateFirst = statistic.rate,
        share = HasShareTotal(details.totalAmount) or (targetDetails and HasShareTotal(targetDetails.totalAmount)),
        enemy = showEnemy,
    })
    -- The API provides the scale; restricted amounts go directly to the widgets.
    local maximum = spell.isTarget and targetDetails.maxAmount or details.maxAmount
    if IsPublic(maximum) and maximum == nil then
        maximum = 1
    end
    bar:SetMinMaxValues(0, maximum)
    bar:SetValue(amount)
    local classFilename = detailClass or PublicClassFilename(source.classFilename)
    local color = RAID_CLASS_COLORS[classFilename]
    if color and app:GetWindowSetting(config, "classColors") then
        bar:SetStatusBarColor(color.r, color.g, color.b, 1)
    else
        bar:SetStatusBarColor(unpack(app:GetWindowSetting(config, "barColor")))
    end
    bar:Show()
end

local function ShowRowTooltip(row, frame)
    if
        frame.detail
        or not row.source
        or row.preview
        or frame.config.statistic == "Threat"
        or app:IsWindowCollapsed(frame.config)
    then
        HideRowTooltip(row)
        return
    end
    local details, detailReason = app:GetSourceDetails(frame.config, row.source)
    local breakdown = { details = details, reason = detailReason }
    details = details or { combatSpells = {}, totalAmount = row.source.totalAmount, maxAmount = row.source.totalAmount }
    local spells = details.deathEvents or details.combatSpells or {}
    local entries = {}
    for _, spell in ipairs(spells) do
        entries[#entries + 1] = spell
    end
    local inCombat = UnitAffectingCombat("player")
    local targetDetails, targetReason
    if not inCombat and (frame.config.statistic == "DamageDone" or frame.config.statistic == "Dps") then
        targetDetails, targetReason = app:GetTargetBreakdown(frame.config, row.source)
        if targetDetails and #targetDetails.entries > 0 then
            entries[#entries + 1] = { isTargetHeading = true }
            for _, target in ipairs(targetDetails.entries) do
                entries[#entries + 1] = target
            end
            if targetDetails.message then
                targetReason = targetDetails.message
                entries[#entries + 1] = { isTargetMessage = true }
            end
        end
    elseif not inCombat and frame.config.statistic == "EnemyDamageTaken" then
        targetDetails, targetReason = app.combatService:GetEnemyContributors(frame.config, row.source)
        if targetDetails and #targetDetails.entries > 0 then
            entries = { { isTargetHeading = true } }
            for _, contributor in ipairs(targetDetails.entries) do
                entries[#entries + 1] = contributor
            end
            if not targetDetails.complete then
                targetReason = L["Available contributions only; totals do not fully reconcile."]
                entries[#entries + 1] = { isTargetMessage = true }
            end
        end
    end
    if #entries == 0 then
        targetReason = detailReason or L["No details available."]
        entries[1] = { isTargetMessage = true }
    end
    local poolKey = inCombat and "combatSpellTooltip" or "postCombatTooltip"
    local tooltip = app[poolKey]
    if not tooltip then
        tooltip = CreateDetailTooltip()
        app[poolKey] = tooltip
    end
    if app.detailTooltip and app.detailTooltip ~= tooltip then
        HideRowTooltip(app.detailTooltip.owner)
    end
    app.detailTooltip = tooltip
    local config = frame.config
    local rowHeight = app:GetWindowRowHeight(config)
    local spacing = app:GetWindowSetting(config, "rowSpacing")
    local scale = frame:GetEffectiveScale() / UIParent:GetEffectiveScale()
    local capacity =
        math.max(1, math.floor((UIParent:GetHeight() * 0.75 / scale - 10 + spacing) / (rowHeight + spacing)))
    if tooltip.owner ~= row then
        tooltip.offset = 0
    end
    tooltip.owner, tooltip.config = row, config
    tooltip.breakdown = breakdown
    tooltip.capacity, tooltip.count = capacity, #entries
    tooltip.offset = math.max(0, math.min(tooltip.offset or 0, #entries - capacity))
    tooltip:SetScale(scale)
    tooltip:SetHeight(10 + math.min(capacity, #entries) * (rowHeight + spacing) - spacing)
    tooltip:ClearAllPoints()
    tooltip:SetPoint("BOTTOMLEFT", row.entry, "TOPLEFT", 0, 0)
    tooltip:SetPoint("BOTTOMRIGHT", row.entry, "TOPRIGHT", 0, 0)
    local statistic = app:GetStatistic(frame.config.statistic)
    local showEnemy = targetDetails and #targetDetails.entries > 0 and statistic.key ~= "EnemyDamageTaken"
    tooltip.targetLabel:Hide()
    tooltip.targetMessage:Hide()
    app:StyleWindowLabel(tooltip.targetLabel, config)
    app:StyleWindowLabel(tooltip.targetMessage, config)
    for index = 1, math.min(capacity, #entries) do
        local spell = entries[index + tooltip.offset]
        local bar = tooltip.rows[index]
        if not bar then
            bar = CreateRow(tooltip, -1)
            bar.entry:EnableMouse(false)
            bar.entry:EnableMouseWheel(false)
            bar:EnableMouse(false)
            tooltip.rows[index] = bar
        end
        if spell.isTargetHeading or spell.isTargetMessage then
            local label = spell.isTargetHeading and tooltip.targetLabel or tooltip.targetMessage
            label:ClearAllPoints()
            label:SetPoint("TOPLEFT", 2, -(index - 1) * (rowHeight + spacing))
            label:SetPoint("RIGHT", -2, 0)
            label:SetHeight(rowHeight)
            local heading = frame.config.statistic == "EnemyDamageTaken" and L["Contributors (% of enemy)"]
                or L["Targets (% of enemy; % of yours)"]
            label:SetText(spell.isTargetHeading and heading or targetReason)
            label:Show()
            bar:Hide()
        else
            UpdateDetailRow(bar, spell, index, config, details, row.source, targetDetails, inCombat, showEnemy)
        end
    end
    for index = math.min(capacity, #entries) + 1, #tooltip.rows do
        tooltip.rows[index]:Hide()
    end
    tooltip:Show()
end

CreateRow = function(frame, index)
    local rowHeight = app:GetWindowRowHeight(frame.config)
    local entry = CreateFrame("Frame", nil, frame.body)
    entry:SetHeight(rowHeight)
    entry:SetPoint("TOPLEFT", 0, 0)
    entry:SetPoint("RIGHT", 0, 0)
    entry:SetClipsChildren(true)
    local row = CreateFrame("StatusBar", nil, entry)
    row.entry = entry
    row.window = frame
    entry:EnableMouse(true)
    entry:EnableMouseWheel(true)
    entry:SetScript("OnMouseWheel", function(owner, delta)
        local tooltip = app.detailTooltip
        if tooltip and tooltip.owner == row and tooltip.count > tooltip.capacity then
            tooltip.offset = tooltip.offset - delta * 3
            ShowRowTooltip(row, frame)
        else
            local scroll = frame:GetScript("OnMouseWheel")
            if scroll then
                scroll(owner, delta)
            end
        end
    end)
    entry:SetScript("OnEnter", function()
        ShowRowTooltip(row, frame)
    end)
    entry:SetScript("OnLeave", function()
        HideRowTooltip(row)
    end)
    entry:SetScript("OnHide", function()
        HideRowTooltip(row)
    end)
    entry:SetScript("OnMouseUp", function(_, button)
        if button == "RightButton" then
            if frame.detail then
                frame.detail = nil
                frame.offset = frame.sourceOffset or 0
                app:RefreshWindows()
            else
                app:ToggleFavorites(frame)
            end
        elseif
            button == "LeftButton"
            and row.source
            and not row.preview
            and not frame.detail
            and frame.config.statistic ~= "Threat"
        then
            local tooltip = app.detailTooltip
            local hoveredBreakdown = tooltip and tooltip.owner == row and tooltip:IsShown() and tooltip.breakdown
            HideRowTooltip(row)
            frame.sourceOffset = frame.offset
            frame.detail = {
                source = row.source,
                config = frame.config,
                statistic = frame.config.statistic,
                session = frame.config.session,
                sessionID = frame.config.sessionID,
                archiveID = frame.config.archiveID,
                generation = app.combatService.generation,
            }
            frame.offset = 0
            local session, message = app:GetSession(frame.config)
            app:RefreshWindow(frame, session, message, hoveredBreakdown)
        end
    end)
    row:SetScript("OnHide", function()
        HideRowTooltip(row)
        row.source = nil
    end)
    row.fill = row:CreateTexture(nil, "ARTWORK")
    row.background = row:CreateTexture(nil, "BACKGROUND")
    row.border = row:CreateTexture(nil, "ARTWORK", nil, 1)
    row.border:SetTexture(CASTING_BAR_ART)
    row.border:SetTexCoord(0.412109375, 0.828125, 0.001953125, 0.060546875)
    row.border:SetPoint("TOPLEFT", row, "TOPLEFT", -2, 2)
    row.border:SetPoint("BOTTOMRIGHT", row, "BOTTOMRIGHT", 2, -2)
    LayoutBar(row, frame.config, app:GetWindowSetting(frame.config, "showIcons"))
    row:SetStatusBarTexture(row.fill)
    row.icon = row:CreateTexture(nil, "ARTWORK")
    row.icon:SetSize(rowHeight, rowHeight)
    row.icon:SetPoint("LEFT", entry, "LEFT", 0, 0)
    row.icon:SetTexCoord(0, 1, 0, 1)
    row.name = Label(row, "NumberFontNormal")
    row.name:SetPoint("LEFT", 2, 0)
    row.name:SetJustifyH("LEFT")
    row.name:SetWordWrap(false)
    row.value = Label(row, "NumberFontNormal")
    row.value:SetPoint("RIGHT", -3, 0)
    row.value:SetJustifyH("RIGHT")
    row.value:SetWordWrap(false)
    for _, key in ipairs({ "secondaryValue", "percentageValue", "enemyPercentageValue" }) do
        row[key] = Label(row, "NumberFontNormal")
        row[key]:SetJustifyH("RIGHT")
        row[key]:SetWordWrap(false)
        row[key]:Hide()
    end
    row.name:SetPoint("RIGHT", row.value, "LEFT", -25, 0)
    if index > 0 then
        frame.rows[index] = row
    end
    return row
end

local function UpdateRow(row, source, sourceIndex, session, statistic, config, columns)
    local interactive = not config.noninteractive or (app.IsEditingWindows and app:IsEditingWindows()) or false
    row.entry:EnableMouse(interactive)
    row.entry:EnableMouseWheel(interactive)
    row.source, row.preview = source, session.isPreview
    local rowHeight = app:GetWindowRowHeight(config)
    row.entry:SetHeight(rowHeight)
    row.icon:SetShown(app:GetWindowSetting(config, "showIcons"))
    row.icon:SetSize(rowHeight, rowHeight)
    row.name:SetFormattedText(L["%d. %s"], sourceIndex, source.name)
    local threat = statistic.key == "Threat"
    local pet = threat and source.isPet
    local classFilename = PublicClassFilename(source.classFilename)
    if pet then
        row.icon:SetTexture(nil)
    elseif not SetClassIcon(row.icon, config, classFilename) then
        if not IsPublic(source.specIconID) or (source.specIconID and source.specIconID ~= 0) then
            row.icon:SetTexture(source.specIconID)
            row.icon:SetTexCoord(0.1, 0.9, 0.1, 0.9)
        elseif classFilename then
            row.icon:SetAtlas(GetClassAtlas(classFilename))
        else
            row.icon:SetTexture(nil)
        end
    end
    local percentage = source.threatPercentage
    if not threat then
        percentage = Percentage(source.totalAmount, session.totalAmount)
    end
    SetRowValues(row, config, source.totalAmount, source.amountPerSecond, percentage, nil, columns)
    row:SetMinMaxValues(0, threat and 100 or session.maxAmount)
    if threat then
        row:SetValue(source.threatPercentage)
    else
        row:SetValue(source.totalAmount)
    end
    local color
    if pet then
        color = IsPublic(source.reaction) and FACTION_BAR_COLORS[source.reaction]
    else
        color = RAID_CLASS_COLORS[classFilename]
    end
    if threat then
        color = color or FACTION_BAR_COLORS[5]
    end
    if color and (threat or app:GetWindowSetting(config, "classColors")) then
        row:SetStatusBarColor(color.r, color.g, color.b, 1)
    else
        row:SetStatusBarColor(unpack(app:GetWindowSetting(config, "barColor")))
    end
    row:Show()
    if app.detailTooltip and app.detailTooltip.owner == row then
        ShowRowTooltip(row, row.window)
    end
end

-- Follow a source across fresh API tables only through public identity fields.
local function FindDetailSource(sources, selected)
    for _, source in ipairs(sources) do
        if source == selected then
            return source
        end
        if
            IsPublic(selected.isLocalPlayer)
            and selected.isLocalPlayer
            and IsPublic(source.isLocalPlayer)
            and source.isLocalPlayer
        then
            return source
        end
        for _, key in ipairs({ "sourceGUID", "sourceCreatureID" }) do
            local identity, candidate = selected[key], source[key]
            if
                IsPublic(identity)
                and IsPublic(candidate)
                and identity ~= nil
                and identity ~= ""
                and identity ~= 0
                and candidate == identity
            then
                return source
            end
        end
    end
end

function app:RefreshWindow(frame, session, message, hoveredBreakdown)
    local config = frame.config
    local preview = session and session.isPreview
    local collapsed = self:IsWindowCollapsed(config)
    local statistic = self:GetStatistic(config.statistic)
    local detail = frame.detail
    if
        detail
        and (
            preview
            or detail.config ~= config
            or detail.statistic ~= config.statistic
            or detail.session ~= config.session
            or detail.sessionID ~= config.sessionID
            or detail.archiveID ~= config.archiveID
            or detail.generation ~= self.combatService.generation
        )
    then
        frame.detail, detail, frame.offset = nil, nil, 0
    end
    local title = frame.favorites:IsShown() and L["Favorites"] or statistic.label
    frame.statistic.text:SetText(title)
    if detail and not frame.favorites:IsShown() then
        frame.statistic.text:SetFormattedText(L["Back: %s"], detail.source.name)
    end
    if statistic.key == "Threat" and not frame.favorites:IsShown() and session then
        local targetName = session.targetName
        if not IsPublic(targetName) or targetName ~= nil then
            frame.statistic.text:SetFormattedText(L["Threat: %s"], targetName)
        end
    end
    frame.session.text:SetText(
        preview and L["Preview"]
            or (statistic.key == "Threat" and "")
            or (config.archiveID and ("S" .. config.archiveID))
            or config.sessionID
            or (config.session == "Overall" and L["Overall (short)"] or L["Current (short)"])
    )
    frame.session:SetWidth(preview and 60 or (statistic.key == "Threat" and 1 or frame.session.normalWidth))
    frame.session:SetShown(statistic.key ~= "Threat")
    local duration = self.combatService:GetDuration(config, session)
    if
        IsPublic(duration)
        and duration
        and duration > 0
        and (preview or config.archiveID or config.sessionID or UnitAffectingCombat("player"))
    then
        frame.timer:SetFormattedText("[%s]", SecondsToClock(duration))
    else
        frame.timer:SetText("")
    end
    frame.statistic:ClearAllPoints()
    frame.statistic:SetPoint("TOPLEFT", frame, "TOPLEFT", 3, 0)
    local hideTypeSelector = self:GetWindowSetting(config, "hideTypeSelector")
    frame.statistic.arrow:SetShown(not hideTypeSelector)
    UpdateInteraction(frame)
    frame.statistic.text:ClearAllPoints()
    frame.statistic.text:SetPoint("TOPLEFT", frame.statistic, "TOPLEFT", 25, -9)
    local availableWidth = math.max(0, frame:GetWidth() - 28 - frame.session:GetWidth() - 62)
    local labelWidth = availableWidth
    if statistic.key ~= "Threat" and not detail then
        -- The displayed label can still return a secret width after showing a restricted name.
        if not statisticMeasure then
            statisticMeasure = Label(UIParent, SELECTOR_FONT)
            statisticMeasure:Hide()
        end
        statisticMeasure:SetText(title)
        labelWidth = math.min(statisticMeasure:GetStringWidth(), availableWidth)
    end
    frame.statistic.text:SetWidth(labelWidth)
    frame.statistic:SetWidth(detail and (labelWidth + 25) or 25)
    frame.timer:ClearAllPoints()
    frame.timer:SetPoint("LEFT", frame.statistic.text, "RIGHT", 5, 0)
    frame.timer:SetWidth(0)
    frame.timer:SetShown(not self:GetWindowSetting(config, "hideCombatTimer"))
    local sources = session and session.combatSources or {}
    local details
    if detail then
        if hoveredBreakdown then
            details, message = hoveredBreakdown.details, hoveredBreakdown.reason
            detail.unavailableReason = message
        elseif session then
            local source = FindDetailSource(sources, detail.source)
            if source then
                detail.source = source
                details, message = self:GetSourceDetails(config, source)
                detail.unavailableReason = message
            else
                -- A restricted row can lose its identity when the client returns fresh rows.
                message = detail.unavailableReason or L["This source is no longer available."]
            end
            if not details and detail.details and self.live:IsRestricted() then
                -- Keep the selected breakdown on screen while the client restricts its identity.
                details, message = detail.details, nil
            end
        end
        detail.details = details
        sources = details and (details.deathEvents or details.combatSpells) or {}
        if #sources == 0 then
            message = message or L["No details available."]
        end
    end
    local localIndex
    local columns
    if not detail then
        local threat = statistic.key == "Threat"
        columns = {
            rate = not threat
                and statistic.key ~= "Interrupts"
                and statistic.key ~= "Dispels"
                and statistic.key ~= "Deaths",
            rateFirst = statistic.rate,
            threat = threat,
            shareDigits = 0,
            totalDigits = 1,
            rateDigits = 1,
        }
        for index, source in ipairs(sources) do
            if IsPublic(source.isLocalPlayer) and source.isLocalPlayer then
                localIndex = index
                break
            end
        end
    end
    local rowHeight = self:GetWindowRowHeight(config)
    local rowSpacing = self:GetWindowSetting(config, "rowSpacing")
    local viewportRows = (self:GetWindowSetting(config, "height") - HEADER_HEIGHT - 8 + rowSpacing)
        / (rowHeight + rowSpacing)
    local capacity = math.max(1, math.floor(viewportRows))
    local favoritesShown = frame.favorites:IsShown()
    local count = favoritesShown and (self.db.profile.maxVisibleFavorites + 1) or #sources
    local offsetKey = ScrollOffsetKey(frame)
    local scrollable = count > capacity
    frame.body:SetPoint("BOTTOMRIGHT", scrollable and -16 or -1, 6)
    frame.scrollbar:SetShown(scrollable and not collapsed)
    frame[offsetKey] = math.max(0, math.min(frame[offsetKey] or 0, count - capacity))
    frame.updatingScroll = true
    frame.scrollbar:SetMinMaxValues(0, math.max(0, count - capacity))
    frame.scrollbar:SetValue(frame[offsetKey])
    if scrollable then
        frame.thumb:SetHeight(math.max(23, frame.scrollbar:GetHeight() * capacity / count))
    end
    frame.updatingScroll = false
    local pinTop = localIndex and localIndex <= frame.offset
    local pinBottom = localIndex and localIndex > frame.offset + capacity
    local pinned = not favoritesShown and not collapsed and (pinTop or pinBottom)
    local visibleSlots = pinned and capacity - 1 or math.max(capacity, math.ceil(viewportRows))
    local visibleCount = collapsed and 0 or math.min(visibleSlots, #sources - frame.offset)
    for index, row in ipairs(frame.rows) do
        if favoritesShown or index > visibleCount then
            row:Hide()
        end
    end
    if favoritesShown then
        if frame.localRow then
            frame.localRow:Hide()
        end
        frame.message:Hide()
        self:UpdateFavorites(frame)
        return
    end
    if columns and (visibleCount > 0 or pinned) then
        for index = 1, visibleCount do
            IncludeColumnValues(columns, sources[frame.offset + index], session.totalAmount)
        end
        if pinned then
            IncludeColumnValues(columns, sources[localIndex], session.totalAmount)
        end
        columns.share = columns.shareDigits > 0
    end
    -- Preserve the client's ordering. Never compare, sort or calculate with secret combat values.
    for index = 1, visibleCount do
        local sourceIndex = index + frame.offset
        local source = sources[sourceIndex]
        local row = frame.rows[index] or CreateRow(frame, index)
        row.entry:ClearAllPoints()
        local slot = pinned and pinTop and index + 1 or index
        row.entry:SetPoint("TOPLEFT", 0, -(slot - 1) * (rowHeight + rowSpacing))
        row.entry:SetPoint("RIGHT", 0, 0)
        if detail then
            row.source, row.preview = nil, nil
            UpdateDetailRow(
                row,
                source,
                index,
                config,
                details,
                detail.source,
                nil,
                UnitAffectingCombat("player"),
                false
            )
        else
            UpdateRow(row, source, sourceIndex, session, statistic, config, columns)
        end
    end
    if frame.localRow and not pinned then
        frame.localRow:Hide()
    end
    if pinned then
        local row = frame.localRow or CreateRow(frame, 0)
        frame.localRow = row
        local entry = row.entry
        local slot = pinTop and 1 or capacity
        entry:ClearAllPoints()
        entry:SetPoint("TOPLEFT", 0, -(slot - 1) * (rowHeight + rowSpacing))
        entry:SetPoint("RIGHT", 0, 0)
        UpdateRow(row, sources[localIndex], localIndex, session, statistic, config, columns)
    end
    frame.message:SetText(
        message or (config.statistic == "AvoidableDamageTaken" and DAMAGE_METER_AVOIDABLE_DAMAGE_NOT_ACTIVE) or ""
    )
    frame.message:SetShown(#sources == 0)
end

function app:RefreshThreatWindows()
    self.combatService.cache["l:Threat"] = nil
    if self.IsEditingWindows and self:IsEditingWindows() then
        return
    end
    for _, frame in ipairs(self.windows) do
        if frame:IsShown() and frame.config.statistic == "Threat" then
            local session, message = self:GetSession(frame.config)
            self:RefreshWindow(frame, session, message)
        end
    end
end

function app:RefreshWindows(skipThreat)
    self.combatService:BeginRefresh()
    for _, frame in ipairs(self.windows) do
        if frame:IsShown() and not (skipThreat and frame.config.statistic == "Threat") then
            local config = frame.config
            local session, message = self:GetSession(config)
            self:RefreshWindow(frame, session, message)
        end
    end
end

function app:CreateWindow(id)
    local frame = CreateFrame("Frame", "SeamlessDamageMeterWindow" .. id, UIParent)
    frame.windowID = id
    frame:Hide()
    frame.rows, frame.offset = {}, 0
    frame:SetFrameStrata("MEDIUM")
    frame:SetClampedToScreen(true)
    frame:SetMovable(true)
    frame:SetResizable(true)
    frame:SetResizeBounds(200, 120, 800, 900)
    frame:EnableMouse(true)
    frame.background = frame:CreateTexture(nil, "BACKGROUND", nil, -1)
    frame.background:SetAtlas("damagemeters-background")
    frame.background:SetAllPoints(frame)
    frame.background:SetAlpha(1)
    local header = frame:CreateTexture(nil, "BACKGROUND")
    header:SetAtlas("ui-damagemeters-header-bar")
    header:SetPoint("TOPLEFT")
    header:SetPoint("TOPRIGHT")
    header:SetHeight(HEADER_HEIGHT)
    frame.header = header
    frame.timer = Label(frame, "GameFontNormalMed1")
    frame.timer:SetWordWrap(false)
    frame.timer:SetJustifyH("LEFT")
    frame.body = CreateFrame("Frame", nil, frame)
    frame.body:SetPoint("TOPLEFT", 5, -HEADER_HEIGHT - 2)
    frame.body:SetPoint("BOTTOMRIGHT", -1, 6)
    frame.body:SetClipsChildren(true)

    local title = CreateFrame("Frame", nil, frame)
    frame.title = title
    title:SetPoint("TOPLEFT")
    title:SetPoint("TOPRIGHT", -52, 0)
    title:SetHeight(HEADER_HEIGHT)
    -- Dragging also works over either selector in the compact header.
    title:EnableMouse(true)
    title:RegisterForDrag("LeftButton")
    title:SetScript("OnDragStart", function()
        if not app.db.profile.locked and not app:GetWindowSetting(frame.config, "lockPosition") then
            frame.editing = true
            frame:StartMoving()
        end
    end)
    title:SetScript("OnDragStop", function()
        SaveGeometry(frame)
    end)
    local close = Button(frame, "", 18, function()
        if self.IsEditingWindows and self:IsEditingWindows() then
            return
        end
        frame.config.collapsed = not frame.config.collapsed
        self:ApplyWindowLayout(frame)
        self:RefreshWindows()
    end)
    close:SetSize(18, 19)
    close:SetPoint("TOPRIGHT", -3, -5)
    AtlasButton(
        close,
        "ui-questtrackerbutton-collapse-all",
        "ui-questtrackerbutton-collapse-all-pressed",
        "ui-questtrackerbutton-red-highlight"
    )
    local menu = Button(frame, "", 27, function(button)
        local dropdown = OpenMenuAbove(button, function(_, root)
            root:CreateButton(L["Settings"], function()
                self.core:OpenOptions("SeamlessDamageMeter", "window" .. id)
            end)
            local editmode = root:CreateButton(L["Editmode"], function()
                if not InCombatLockdown() then
                    SettingsPanel:Close(true)
                    ShowUIPanel(EditModeManagerFrame)
                end
            end)
            editmode:SetEnabled(not InCombatLockdown())
            root:CreateSpacer()
            root:CreateButton(
                self:GetWindowSetting(frame.config, "lockPosition") and L["Unlock Position"] or L["Lock Position"],
                function()
                    frame.config.overrides.lockPosition = not self:GetWindowSetting(frame.config, "lockPosition")
                    self:RebuildWindows()
                end
            )
            root:CreateButton(
                frame.config.noninteractive and L["Make Interactive"] or L["Make Noninteractive"],
                function()
                    frame.config.noninteractive = not frame.config.noninteractive
                    frame.favorites:Hide()
                    if self.detailTooltip then
                        self.detailTooltip:Hide()
                    end
                    self:RefreshWindows()
                end
            )
            local reset = root:CreateButton(L["Reset Data"], function()
                self.live:ResetData()
            end)
            reset:SetEnabled(C_DamageMeter and C_DamageMeter.ResetAllCombatSessions ~= nil)
            root:CreateButton(L["Delete Window"], function()
                self:SetWindowEnabled(frame.config, false)
            end)
            root:CreateSpacer()
            local create = root:CreateButton(L["Create New Window"], function()
                self:AddWindow()
            end)
            create:SetEnabled(self:GetUnusedWindowSlot() ~= nil)
        end)
        if dropdown then
            button:SetNormalAtlas("common-dropdown-a-button-settings-open-shadowless")
            dropdown:HookScript("OnHide", function()
                button:SetNormalAtlas("common-dropdown-a-button-settings-shadowless")
            end)
        end
    end)
    frame.settings = menu
    menu:SetSize(27, 27)
    menu:SetPoint("RIGHT", close, "LEFT", -2, -2)
    AtlasButton(
        menu,
        "common-dropdown-a-button-settings-shadowless",
        "common-dropdown-a-button-settings-pressed-shadowless",
        "common-dropdown-a-button-settings-hover-shadowless"
    )
    frame.statistic = Selector(frame, function()
        if frame.detail then
            frame.detail = nil
            frame.offset = frame.sourceOffset or 0
            self:RefreshWindows()
        else
            self:ShowStatisticMenu(frame)
        end
    end)
    frame.statistic:SetSize(25, 25)
    frame.statistic.arrow:ClearAllPoints()
    -- Match the settings button's center; both use the same dropdown atlas family.
    -- Anchor to the left arrow slot: nested views widen the button over the label.
    frame.statistic.arrow:SetPoint("CENTER", frame.statistic, "LEFT", 12.5, -4)
    frame.session = Selector(frame, function()
        self:ShowSessionMenu(frame)
    end, true)
    -- Dropdown selectors toggle their menu on mouse down. Like the client's dropdown buttons, they
    -- claim that press so the menu manager doesn't close the menu before the click reopens it.
    for _, selector in ipairs({ frame.statistic, frame.session, menu }) do
        selector:RegisterForClicks("LeftButtonDown")
        selector.HandlesGlobalMouseEvent = HandlesMenuToggle
    end
    frame.session:SetSize(math.max(#L["O"], #L["C"]) > 1 and 32 or 18, 18)
    frame.session:SetPoint("RIGHT", menu, "LEFT", -2, 3)
    frame.session.normalWidth = frame.session:GetWidth()
    frame.statistic:SetPoint("TOPLEFT", frame, "TOPLEFT", 3, 0)
    for _, selector in ipairs({ frame.statistic, frame.session }) do
        -- Keep selector clicks above the mouse-enabled header used for dragging.
        selector:SetFrameLevel(title:GetFrameLevel() + 1)
        selector:RegisterForDrag("LeftButton")
        selector:SetScript("OnDragStart", title:GetScript("OnDragStart"))
        selector:SetScript("OnDragStop", title:GetScript("OnDragStop"))
    end

    frame.message = Label(frame.body, "GameFontNormalMed1")
    frame.message:SetPoint("TOPLEFT", 15, 2)
    frame.message:SetPoint("BOTTOMRIGHT", -20, 0)
    frame.message:SetJustifyH("CENTER")
    local resize = Button(frame, "", 60, function() end)
    resize:SetSize(60, 60)
    resize:SetPoint("BOTTOMRIGHT", 9, -8)
    resize:SetAlpha(0)
    AtlasButton(
        resize,
        "damagemeters-scalehandle",
        "damagemeters-scalehandle-pressed",
        "damagemeters-scalehandle-hover"
    )
    resize:SetScript("OnMouseDown", function(_, button)
        if
            button == "LeftButton"
            and self:GetWindowSetting(frame.config, "showResizeHandle")
            and not self:GetWindowSetting(frame.config, "lockSize")
            and (not self.db.profile.locked or (self.IsEditingWindows and self:IsEditingWindows()))
        then
            frame.editing = true
            frame:StartSizing("BOTTOMRIGHT")
        end
    end)
    resize:SetScript("OnMouseUp", function()
        SaveGeometry(frame, true)
        self:RefreshWindows()
    end)
    frame.resize, frame.collapse = resize, close
    local scrollbar = CreateFrame("Slider", nil, frame)
    scrollbar:SetWidth(8)
    scrollbar:SetPoint("TOPLEFT", frame.body, "TOPRIGHT", 0, -19)
    scrollbar:SetPoint("BOTTOMLEFT", frame.body, "BOTTOMRIGHT", 0, 27)
    scrollbar:SetOrientation("VERTICAL")
    scrollbar:SetValueStep(1)
    scrollbar:SetObeyStepOnDrag(true)
    local thumb = scrollbar:CreateTexture(nil, "ARTWORK")
    frame.thumb = thumb
    thumb:SetAtlas("minimal-scrollbar-small-thumb-middle")
    thumb:SetSize(8, 23)
    scrollbar:SetThumbTexture(thumb)
    for _, cap in ipairs({
        { "TOP", "minimal-scrollbar-small-thumb-top" },
        { "BOTTOM", "minimal-scrollbar-small-thumb-bottom" },
    }) do
        local texture = scrollbar:CreateTexture(nil, "OVERLAY")
        texture:SetAtlas(cap[2], true)
        texture:SetPoint(cap[1], thumb, cap[1])
    end
    local track = scrollbar:CreateTexture(nil, "BACKGROUND")
    track:SetAtlas("!minimal-scrollbar-track-middle")
    track:SetAllPoints()
    for _, direction in ipairs({ { "TOP", "top", -1 }, { "BOTTOM", "bottom", 1 } }) do
        local step = Button(scrollbar, "", 17, function()
            local offsetKey = ScrollOffsetKey(frame)
            frame[offsetKey] = math.max(0, (frame[offsetKey] or 0) + direction[3])
            self:RefreshWindows()
        end)
        step:SetSize(17, 11)
        step:SetPoint(direction[1], scrollbar, direction[1], 0, direction[3] * -19)
        AtlasButton(
            step,
            "minimal-scrollbar-arrow-" .. direction[2],
            "minimal-scrollbar-arrow-" .. direction[2] .. "-down",
            "minimal-scrollbar-arrow-" .. direction[2] .. "-over"
        )
    end
    scrollbar:SetAlpha(0.3)
    scrollbar:SetScript("OnValueChanged", function(_, value)
        local offset = math.floor(value + 0.5)
        local offsetKey = ScrollOffsetKey(frame)
        if not frame.updatingScroll and frame[offsetKey] ~= offset then
            frame[offsetKey] = offset
            self:RefreshWindows()
        end
    end)
    frame.scrollbar = scrollbar
    frame:SetScript("OnUpdate", function(_, elapsed)
        local hover = frame:IsMouseOver() and not self:IsWindowCollapsed(frame.config)
        local editing = self.IsEditingWindows and self:IsEditingWindows()
        local resizeTarget = (editing or (hover and not self.db.profile.locked)) and 1 or 0
        local scrollTarget = hover and 1 or 0.3
        local step = math.min(1, elapsed / 0.25)
        resize:SetAlpha(resize:GetAlpha() + (resizeTarget - resize:GetAlpha()) * step)
        scrollbar:SetAlpha(scrollbar:GetAlpha() + (scrollTarget - scrollbar:GetAlpha()) * step)
    end)
    frame:SetScript("OnSizeChanged", function()
        if frame.config and not self:IsWindowCollapsed(frame.config) and not frame.applyingLayout then
            if frame.editing then
                frame.config.overrides.width = frame:GetWidth()
                if not self:GetWindowSetting(frame.config, "fixedHeight") then
                    frame.config.overrides.height = frame:GetHeight()
                end
            end
            self:RefreshWindows()
        end
    end)
    frame:SetScript("OnHide", function()
        frame:StopMovingOrSizing()
        frame.editing = nil
    end)
    frame:EnableMouseWheel(true)
    frame:SetScript("OnMouseWheel", function(_, delta)
        local offsetKey = ScrollOffsetKey(frame)
        frame[offsetKey] = math.max(0, (frame[offsetKey] or 0) - delta * 3)
        self:RefreshWindows()
    end)
    frame.body:EnableMouseWheel(true)
    frame.body:SetScript("OnMouseWheel", frame:GetScript("OnMouseWheel"))
    scrollbar:EnableMouseWheel(true)
    scrollbar:SetScript("OnMouseWheel", frame:GetScript("OnMouseWheel"))
    CreateFavorites(frame)
    -- Mouse-enabled children consume clicks, so route their right-clicks too.
    for _, region in ipairs({ frame, frame.body, title, frame.statistic, frame.session, close, menu, scrollbar, resize }) do
        local mouseUp = region:GetScript("OnMouseUp")
        region:SetScript("OnMouseUp", function(owner, button)
            if button == "RightButton" and not frame.config.noninteractive then
                self:ToggleFavorites(frame)
            elseif mouseUp then
                mouseUp(owner, button)
            end
        end)
    end
    frame:SetScript("OnHide", function()
        frame:StopMovingOrSizing()
        frame.editing = nil
        frame.favorites:Hide()
    end)
    return frame
end

function app:ApplyWindowLayout(frame)
    frame.favorites:Hide()
    local config = frame.config
    local collapsed = self:IsWindowCollapsed(config)
    frame.applyingLayout = true
    local height = self:GetWindowSetting(config, "height")
    local fixed = self:GetWindowSetting(config, "fixedHeight")
    frame:SetResizeBounds(200, collapsed and HEADER_HEIGHT or (fixed and height or 120), 800, fixed and height or 900)
    frame:SetHeight(collapsed and HEADER_HEIGHT or self:GetWindowSetting(config, "height"))
    self:PositionWindow(frame)
    frame.applyingLayout = false
    frame.body:SetShown(not collapsed)
    frame.background:SetShown(not collapsed)
    frame.resize:SetShown(
        not collapsed
            and self:GetWindowSetting(config, "showResizeHandle")
            and not self:GetWindowSetting(config, "lockSize")
    )
    AtlasButton(
        frame.collapse,
        collapsed and "ui-questtrackerbutton-expand-all" or "ui-questtrackerbutton-collapse-all",
        collapsed and "ui-questtrackerbutton-expand-all-pressed" or "ui-questtrackerbutton-collapse-all-pressed",
        "ui-questtrackerbutton-red-highlight"
    )
    if self.SyncWindowEditMode then
        self:SyncWindowEditMode(frame)
    end
end

function app:RebuildWindows()
    self:PrepareWindowSettings()
    self:HideWindows()
    for index = #self.windows, 1, -1 do
        self.windows[index] = nil
    end
    for index, config in ipairs(self.db.profile.windows) do
        local frame = self.windowFrames[config.id]
        if not frame then
            frame = self:CreateWindow(config.id)
            self.windowFrames[config.id] = frame
        end
        self.windows[index] = frame
        frame.config = nil
        frame.anchorTarget = nil
        frame.offset = 0
        frame:SetResizeBounds(200, 120, 800, 900)
        frame:ClearAllPoints()
        frame:SetScale(self:GetWindowSetting(config, "scale"))
        frame:SetSize(self:GetWindowSetting(config, "width"), self:GetWindowSetting(config, "height"))
        frame:SetAlpha(self:GetWindowSetting(config, "windowAlpha"))
        frame.background:SetVertexColor(unpack(self:GetWindowSetting(config, "backgroundColor")))
        frame.header:SetVertexColor(unpack(self:GetWindowSetting(config, "headerColor")))
        self:StyleWindowLabel(frame.message, config)
        frame.config = config
        self:ApplyWindowLayout(frame)
        frame:SetShown(config.enabled and not config.hidden)
    end
    -- All frames must exist before another window can use one as its anchor.
    for index, config in ipairs(self.db.profile.windows) do
        local frame = self.windows[index]
        local target = UIParent
        if config.anchorTo and self:CanAnchorTo(config, config.anchorTo) then
            for targetIndex, candidate in ipairs(self.db.profile.windows) do
                if candidate.id == config.anchorTo then
                    target = self.windows[targetIndex]
                    break
                end
            end
        else
            config.anchorTo = nil
        end
        frame.anchorTarget = target
        self:PositionWindow(frame)
        if self.SyncWindowEditMode then
            self:SyncWindowEditMode(frame)
            frame:SetShown(self:WindowShouldBeShown(frame))
        end
    end
    self:RefreshWindows()
    self:UpdateWindowOptions()
end

function app:StyleWindowLabel(label, config, barLabel)
    local media = LibStub("LibSharedMedia-3.0")
    local font = self:GetWindowSetting(config, "font")
    local fontPath
    if font == "Default damage meter" then
        local useCastBarFont = barLabel and self:GetWindowSetting(config, "barStyle") ~= "simple"
        fontPath = (useCastBarFont and GameFontHighlight or NumberFontNormal):GetFont()
    else
        fontPath = media:Fetch("font", font)
    end
    label:SetFont(fontPath, self:GetWindowSetting(config, "fontSize"), self:GetWindowSetting(config, "fontFlags"))
    label:SetTextColor(unpack(self:GetWindowSetting(config, "textColor")))
end
