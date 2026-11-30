---@type string, SeamlessCastbar
local _, app = ...

function app.PlayerSizeDefault(axis)
    return app.dbDefaults.profile.player[axis]
end

---@param bar StatusBar
function app.ApplyPlayerTextLayout(bar)
    local settings = app.db.profile.player
    local inside = settings.textInsideBar
    local width = settings.width or app.PlayerSizeDefault("width")
    local inset = math.min(5, width * 0.1)
    local nameLeft = inset
    if bar.Icon then
        local size = settings.iconSize or app.PlayerSizeDefault("iconSize")
        bar.Icon:ClearAllPoints()
        if inside and settings.iconInsideBar then
            size = math.min(size, (settings.height or app.PlayerSizeDefault("height")) - 2)
            bar.Icon:SetPoint("LEFT", bar, "LEFT", inset, 0)
            if settings.icon.enabled then
                nameLeft = inset * 2 + size
            end
        else
            -- CastingBarFrameBaseTemplate in the client XML.
            bar.Icon:SetPoint("RIGHT", bar, "LEFT", -5, 0)
        end
        bar.Icon:SetSize(size, size)
    end
    local name, time, border = bar.Text, bar.CastTimeText, bar.TextBorder
    if not name then
        return
    end
    name:ClearAllPoints()
    name:SetWordWrap(not inside)
    if time then
        time:ClearAllPoints()
    end
    if border then
        border:SetShown(not inside)
        border:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 0, settings.compactLayout and -16 or -12)
    end
    if inside or settings.compactLayout then
        local left = inside and "LEFT" or "BOTTOMLEFT"
        local right = inside and "RIGHT" or "BOTTOMRIGHT"
        local y = inside and 0 or -8
        name:SetWidth(0)
        name:SetJustifyH("LEFT")
        name:SetPoint("LEFT", bar, left, nameLeft, y)
        local nameRight = inset
        if time then
            time:SetFontObject(name:GetFontObject())
            time:SetJustifyH("RIGHT")
            time:SetPoint("RIGHT", bar, right, -inset, y)
            -- The timer's rendered width can be secret. Size both columns from the
            -- profile and anchor them directly to our bar.
            local timeWidth = math.min(100, width * 0.45)
            time:SetWidth(timeWidth)
            if settings.showCastTime then
                nameRight = inset * 2 + timeWidth
            end
        end
        name:SetPoint("RIGHT", bar, right, -nameRight, y)
    else
        -- CastingBarFrame.lua SetLook("CLASSIC") and CastingBarFrameTemplate in the client XML.
        -- Keep the name bottom-relative when the configured bar height changes.
        name:SetWidth(185)
        name:SetJustifyH("CENTER")
        name:SetPoint("TOP", bar, "BOTTOM", 0, bar.classicStyleCastBar and 18 or 1)
        if time then
            time:SetWidth(0)
            time:SetJustifyH("CENTER")
            time:SetFontObject("GameFontHighlightLarge")
            time:SetPoint("LEFT", bar, "RIGHT", 10, 0)
        end
    end
end

function app.ApplyPlayerSize()
    local bar = app.GetPlayerBar()
    if not bar or not app.addon:IsEnabled() then
        return
    end
    local settings = app.db.profile.player
    local width = settings.width or app.PlayerSizeDefault("width")
    bar:SetScale(settings.scale or app.PlayerSizeDefault("scale"))
    bar:SetWidth(width)
    bar:SetHeight(settings.height or app.PlayerSizeDefault("height"))
    if bar.BorderMask then
        -- The native mask clips the cast trail but has a fixed width (CastingBarFrame.xml).
        bar.BorderMask:SetWidth(width)
    end
    if bar.InterruptGlow then
        -- The native InterruptGlow uses a fixed atlas size and half scale.
        -- Fit it to the resized bar with a small margin for the glow.
        local glow = bar.InterruptGlow
        glow:SetScale(1)
        glow:ClearAllPoints()
        glow:SetPoint("TOPLEFT", bar, "TOPLEFT", -4, 4)
        glow:SetPoint("BOTTOMRIGHT", bar, "BOTTOMRIGHT", 4, -4)
    end
    app.ApplyPlayerTextLayout(bar)
end
