local withEmbed = ... ~= "without-embed"
-- The complete page contract, without AceConfigRegistry/AceConfigDialog or a game client.
unpack = unpack or table.unpack
local L = setmetatable({}, {
    __index = function(_, key)
        return key
    end,
})
local libs = {
    ["AceLocale-3.0"] = {
        GetLocale = function()
            return L
        end,
    },
    ["AceDBOptions-3.0"] = {
        GetOptionsTable = function()
            return { type = "group", name = "Profiles", args = {} }
        end,
    },
}
function LibStub(name)
    return assert(libs[name], "Unexpected library: " .. name)
end
local support = dofile("src/tests/settings-support.lua")
local coreApp = {
    addon = {},
    db = { RegisterCallback = function() end },
    logger = { level = { INFO = 1 } },
    defaultLayout = { LAYOUT_NAME = "Seamless" },
}
function coreApp.addon:NewModule(_, module)
    return setmetatable({}, { __index = module })
end
for _, file in ipairs({
    "core/db.lua",
    "config/schema.lua",
    "config/registry.lua",
    "config/model.lua",
    "config/position.lua",
    "core/options.lua",
    "core/editmodepages.lua",
    "embed/embed.lua",
}) do
    if withEmbed or file ~= "embed/embed.lua" then
        assert(loadfile("Seamless/src/" .. file))("Seamless", coreApp)
    end
end
support.pages("Seamless", coreApp)
coreApp.dbDefaults = coreApp.addon:GetOptionsDefaults(coreApp.optionPages, coreApp.dbDefaults)
coreApp.options:OnInitialize()
assert(coreApp.dbDefaults.profile.tweaks.reloadShortcut)
assert(coreApp.config.categories["Seamless:tweaks"].parent == "Seamless")
assert(coreApp.config.categories["Seamless:profiles"])
if withEmbed then
    assert(coreApp.config.categories["Seamless:embedded"].header)
    assert(coreApp.config.categories["Seamless:embed"].parent == "Seamless:embedded")
    assert(next(coreApp.optionPages.embed.config.args) == nil)
else
    assert(coreApp.config.categories["Seamless:embed"] == nil)
    assert(coreApp.config.categories["Seamless:embedded"] == nil)
    assert(coreApp.embed == nil)
end
local core = coreApp.addon
core.GetEditModeButtonSection = support.buttonSection
core.GetEditModePositionButton = support.positionButton
local customVisibilityIDs = {}
function core:GetCustomEditModeVisibility(id, get, set)
    customVisibilityIDs[id] = (customVisibilityIDs[id] or 0) + 1
    return support.customVisibility(self, id, get, set)
end
function core:GetEditModeVisibility(setting, update)
    assert(type(setting) == "number" and type(update) == "function")
    return function()
        return false
    end
end
function core:GetEditModeLibrary()
    return {
        SettingType = { Button = "seamless-button" },
        IsInEditMode = function()
            return false
        end,
    }
end
function core:GetNativePositionOptions(getFrame, scale)
    return {
        type = "group",
        order = 10,
        name = "Position",
        args = {},
        getFrame = getFrame,
        scale = scale,
        layoutStored = true,
    }, {
        type = "group",
        name = "Size",
        layoutStored = true,
        editModeSize = true,
        order = 11,
        args = {},
    }
end
local bagSize, bagEditable = 100, true
function core:GetFramePositionService()
    return {
        ReadSetting = function(_, frame, setting)
            return setting == 99 and bagSize or 0
        end,
        GetDefaultSetting = function(_, frame, setting)
            assert(frame == BagsBar and setting == 99)
            return 100
        end,
        CanEdit = function()
            return bagEditable
        end,
        ApplySetting = function(_, frame, setting, value)
            assert(frame == BagsBar and setting == 99)
            bagSize = value
            return true
        end,
    }
end
function core:RegisterOptions(name, spec)
    coreApp.options:RegisterAddon(name, spec)
end
function core:RefreshOptions() end
function core:RegisterEditModeOptions() end
function InCombatLockdown()
    return false
end
function time()
    return 1
end
Enum = { EditModeUnitFrameSetting = { FrameSize = 1 }, EditModeCastBarSetting = { BarSize = 1, LockToPlayerFrame = 2 } }
Enum.EditModeAccountSetting = { ShowPetFrame = 24 }
Enum.EditModeBagsSetting = { Size = 99 }
Settings = {}
C_CVar = {
    GetCVar = function()
        return "1"
    end,
    -- value, defaultValue, isStoredServerAccount, isStoredServerCharacter
    GetCVarInfo = function()
        return "1", "0", false, false
    end,
}
C_Item = { GetItemQualityColor = function() end }
local function noop() end
local function feature(key)
    return {
        featureName = key,
        featureDesc = key,
        GetOptionButtons = function()
            return {}
        end,
        Settings = function()
            return {}
        end,
        GetSettings = function()
            return {}
        end,
    }
end
local apps = {}
UIParent = {
    GetWidth = function()
        return 1920
    end,
    GetHeight = function()
        return 1080
    end,
}
for _, addon in ipairs({
    "SeamlessActionBars",
    "SeamlessCastbar",
    "SeamlessChat",
    "SeamlessDamageMeter",
    "SeamlessDarkmode",
    "SeamlessTooltip",
    "SeamlessUI",
    "SeamlessUnitframes",
}) do
    local modules = {}
    local app = { core = core, addon = {}, optionPages = {}, MAX_WINDOWS = 6 }
    function app.addon:NewModule(name, module)
        if type(module) ~= "table" then
            module = {}
        end
        local instance = setmetatable({}, { __index = module })
        modules[name] = instance
        return instance
    end
    function app.addon:GetModule(key)
        modules[key] = modules[key] or feature(key)
        return modules[key]
    end
    app.features = {
        GetModule = function(_, key)
            return app.addon:GetModule(key)
        end,
    }
    app.endCaps = { { key = "left", name = "Left endcap" }, { key = "right", name = "Right endcap" } }
    app.EndCapScaleOption = function()
        return { type = "range", name = "Scale", default = 1 }
    end
    app.EndCapTextureOption = function()
        return { type = "select", name = "Texture", values = {}, default = "default" }
    end
    app.EndCapHiddenOption = function()
        return { type = "toggle", name = "Hide", default = function() end }
    end
    app.BarHiddenOption = function(_, name, order)
        return { type = "toggle", name = name, order = order, default = false }
    end
    app.StatusBarScaleOption = function()
        return { type = "range", name = "Scale", default = 1 }
    end
    app.StatusBarWidthOption = function()
        return { type = "range", name = "Width", default = function() end }
    end
    app.StatusBarTextOptions = function()
        return {
            type = "group",
            inline = true,
            name = "Style",
            args = { alwaysShowText = { type = "toggle", name = "Always show status bar text", default = false } },
        }
    end
    app.EndCapFrame = function() end
    app.MicroMenuOptions = function()
        return { type = "group", name = "Style", args = {} }
    end
    app.position = {
        GetOptions = function()
            return { type = "group", args = {} }, { type = "group", name = "Size", args = {} }
        end,
    }
    app.totPosition = app.position
    app.media = {
        LSM = { MediaType = {} },
        Values = function()
            return {}
        end,
    }
    app.archive, app.combatService = { maxSegments = 1000 }, { saveSessions = false }
    app.addon.Refresh = noop
    app.fpsDisplay = {
        GetPositionBinding = function()
            return { default = function() end }
        end,
    }
    app.combinedBags = {
        GetPositionBinding = function()
            return { default = function() end }
        end,
    }
    app.blizzardEditMode = {
        GetOptionsFrames = function()
            return {}, {}
        end,
    }
    local file = (
        addon == "SeamlessChat"
        or addon == "SeamlessTooltip"
        or addon == "SeamlessUI"
        or addon == "SeamlessUnitframes"
    )
            and "core/db.lua"
        or "db.lua"
    assert(loadfile(addon .. "/src/" .. file))(addon, app)
    if addon == "SeamlessUnitframes" then
        assert(loadfile(addon .. "/src/core/unitframes.lua"))(addon, app)
    end
    if addon == "SeamlessDarkmode" then
        assert(loadfile(addon .. "/src/frames.lua"))(addon, app)
    end
    if addon == "SeamlessCastbar" then
        assert(loadfile(addon .. "/src/playerposition.lua"))(addon, app)
    end
    support.pages(addon, app)
    app.dbDefaults = core:GetOptionsDefaults(app.optionPages, app.dbDefaults)
    app.db = { profile = app.dbDefaults.profile }
    if addon == "SeamlessDamageMeter" then
        app.PrepareWindowSettings, app.BuildWindowOptions, app.BuildSkinOptions = noop, noop, noop
        app.MAX_WINDOWS = 6
        app:RegisterOptions()
    else
        modules.Options:OnInitialize()
    end
    for key, page in pairs(app.optionPages) do
        assert(page.config.type == "group" and type(page.config.args) == "table", addon .. ":" .. key)
        assert(coreApp.config.categories[addon .. ":" .. key], "Missing page " .. key)
        local args = page.config.args
        if args.position and args.position.type == "group" then
            assert(args.size and args.size.type == "group", addon .. ":" .. key .. " declares Size beside Position")
            assert(args.position.args.scale == nil, "Position has no Scale slider")
        end
    end
    apps[addon] = app
end
-- Footer ownership belongs to each frame page, not its Edit Mode registration module.
for addon, keys in pairs({
    SeamlessActionBars = {
        "bar1",
        "bar2",
        "bar3",
        "bar4",
        "bar5",
        "bar6",
        "bar7",
        "bar8",
        "petBar",
        "vehicleLeave",
        "microMenu",
        "bags",
        "statusBar1",
        "statusBar2",
        "endCapLeft",
        "endCapRight",
    },
    SeamlessUnitframes = { "player", "pet", "target", "focus", "party", "targettarget", "focustarget" },
    SeamlessCastbar = { "player", "target", "focus" },
    SeamlessUI = { "fpsDisplay", "minimap" },
    SeamlessDamageMeter = { "window1", "window2", "window3", "window4", "window5", "window6" },
}) do
    for _, key in ipairs(keys) do
        local config = apps[addon].optionPages[key].config
        local section = config.buttonSection
        assert(section and section.options[1].name == "revert" and section.options[2].name == "resetPosition")
        assert(
            coreApp.options.panels[addon].options.args[key].buttonSection == section,
            "schema retains the declaration"
        )
        if addon == "SeamlessDamageMeter" then
            assert(
                #section.options == 5
                    and section.options[3].name == "Edit selected skin"
                    and section.options[4].name == "Create new window"
                    and section.options[5].name == "Remove window"
            )
        end
    end
    local general = apps[addon].optionPages.general
    assert(not general or not general.config.buttonSection, "unrelated pages do not inherit a footer")
end
local footerCount = 0
for _, app in pairs(apps) do
    for _, page in pairs(app.optionPages) do
        local config = page.config
        if config.buttonSection then
            footerCount = footerCount + 1
        end
        local position = config.args.position
        if position and position.getFrame then
            assert(config.buttonSection and config.editModeFrame, "every native frame page declares its footer")
        end
    end
end
assert(footerCount == 35, "all 35 frame pages explicitly declare their actions")
local bagsFooter = apps.SeamlessUI.optionPages.combinedBags.config.buttonSection
assert(bagsFooter.options[1].name == "revert" and bagsFooter.options[2].name == "Reset to default position")
-- Every native frame resolves back to its actual per-frame page, with no default fallback.
local nativePages = {
    SeamlessUI = { minimap = "MinimapCluster" },
    SeamlessActionBars = {
        bar1 = "MainActionBar",
        bar2 = "MultiBarBottomLeft",
        bar3 = "MultiBarBottomRight",
        bar4 = "MultiBarRight",
        bar5 = "MultiBarLeft",
        bar6 = "MultiBar5",
        bar7 = "MultiBar6",
        bar8 = "MultiBar7",
        petBar = "PetActionBar",
        vehicleLeave = "MainMenuBarVehicleLeaveButton",
        microMenu = "MicroMenuContainer",
        bags = "BagsBar",
        statusBar1 = "MainStatusTrackingBarContainer",
        statusBar2 = "SecondaryStatusTrackingBarContainer",
        endCapLeft = "TestLeftEndcap",
        endCapRight = "TestRightEndcap",
    },
    SeamlessUnitframes = {
        player = "PlayerFrame",
        pet = "PetFrame",
        target = "TargetFrame",
        focus = "FocusFrame",
        party = "PartyFrame",
    },
    SeamlessCastbar = { player = "SeamlessCastbarPlayerPreview" },
}
for _, pages in pairs(nativePages) do
    for _, name in pairs(pages) do
        _G[name] = {}
    end
end
local bars = apps.SeamlessActionBars
local bagScale = bars.optionPages.bags.config.args.size.args.scale
assert(bagScale.min == 0.75 and bagScale.max == 2 and bagScale.step == 0.05)
assert(bagScale.get() == 1 and bagScale.default() == 1 and bagScale.layoutStored)
bagScale.set(nil, 0.75)
assert(bagSize == 75 and bagScale.get() == 0.75, "Scale writes the native Bags Size setting in percent")
bagScale.set(nil, 2)
assert(bagSize == 200 and bagScale.get() == 2)
bagSize = 125
assert(bagScale.get() == 1.25, "Scale reads external native Edit Mode changes")
bagEditable = false
assert(bagScale.disabled(), "Scale respects native layout editing guards")
bagEditable, bagSize = true, 100
local xpSections
for _, pageKey in ipairs({ "statusBar1", "statusBar2" }) do
    local sections = core:GetEditModePageSections("SeamlessActionBars", pageKey)
    local sizes, tooltips = {}, {}
    local style
    for _, section in ipairs(sections) do
        if section.key == "settings:size" then
            sizes[#sizes + 1] = section
        elseif section.name == "Style" then
            style = section
        else
            tooltips[#tooltips + 1] = section
        end
    end
    assert(#sizes == 1, "Status bar page supplies one shared Size section")
    assert(#sizes[1].options == 2 and sizes[1].options[1].key == "scale", "Scale replaces the placeholder")
    assert(sizes[1].options[2].key == "width", "Native Width shares the Size header")
    assert(style and #style.options == 1 and style.options[1].setting.path[3] == "alwaysShowText")
    assert(#tooltips == 1 and #tooltips[1].options == 6, "Each page supplies the shared XP tooltip controls once")
    xpSections = tooltips
end
local xpRows = {}
for _, row in ipairs(xpSections[1].options) do
    local key = row.setting.path[#row.setting.path]
    xpRows[key] = row
    assert(row.default() == bars.dbDefaults.profile.xpBarTooltip[key])
end
assert(xpRows.levelPlaytime.default() == true)
xpRows.automaticRestedXP.set(false)
assert(bars.db.profile.xpBarTooltip.automaticRestedXP == false)
assert(not xpRows.restedXPCap.disabled())
xpRows.restedXPCap.set(180)
assert(bars.db.profile.xpBarTooltip.restedXPCap == 180)
xpRows.restedXPCap.set(150)
xpRows.automaticRestedXP.set(true)
assert(xpRows.restedXPCap.disabled())
for _, page in ipairs({ "statusBar1", "statusBar2" }) do
    for key, expected in pairs({
        enabled = true,
        completedQuests = true,
        automaticRestedXP = true,
        restedXPCap = 150,
        restedXPRate = 5,
    }) do
        local value = coreApp.config.optionInfo.SeamlessActionBars({ page, "xpBarTooltip", key })
        assert(value == expected, page .. ": XP tooltip default for " .. key)
    end
end
bars.EndCapFrame = function(entry)
    return entry.key == "left" and TestLeftEndcap or TestRightEndcap
end
apps.SeamlessCastbar.GetPlayerPreview = function()
    return SeamlessCastbarPlayerPreview
end
local nativeCount = 0
for addon, pages in pairs(nativePages) do
    for key, name in pairs(pages) do
        local config = apps[addon].optionPages[key].config
        assert(config.editModeFrame() == _G[name], addon .. ":" .. key .. " resolves the correct frame")
        assert(
            core:GetEditModeFrameButtonSection(_G[name]) == config.buttonSection,
            "details use the declared config footer"
        )
        nativeCount = nativeCount + 1
    end
end
assert(
    nativeCount == 23 and not core:GetEditModeFrameButtonSection({}) and not core:GetEditModeFrameButtonSection(nil),
    "all 23 native frame pages are covered without a fallback"
)
local declaredPlayer = apps.SeamlessUnitframes.optionPages.player.config.buttonSection
apps.SeamlessUnitframes.optionPages.player.config.buttonSection = nil
assert(not core:GetEditModeFrameButtonSection(PlayerFrame), "removing a declaration removes the footer")
apps.SeamlessUnitframes.optionPages.player.config.buttonSection = declaredPlayer
assert(not pcall(function()
    core:PrepareSettingsOptions({ type = "group", buttonSection = { kind = "wrong", options = {} } })
end), "invalid footer schema is rejected")
assert(not pcall(function()
    core:PrepareSettingsOptions({
        type = "group",
        buttonSection = {
            kind = "seamless-button-section",
            options = { { kind = "seamless-button", name = "Missing callback" } },
        },
    })
end), "invalid footer buttons are rejected")
-- AceAddon returns an instance inheriting from the prototype. Exercise every page's
-- first-open callback after registration, rather than only inspecting its declaration.
function coreApp.config:CreateOptionsPage(page, root, key, name)
    page.option = self.Option:New(root, { key }, name)
end
for name, panel in pairs(coreApp.options.panels) do
    for key in pairs(panel.options.args) do
        local page = { SetScript = function() end }
        coreApp.config.categories[name .. ":" .. key].create(page)
        assert(page.option.root == panel.options and page.option.path[1] == key)
    end
end
-- Every setting declares its default: a literal `default`, a `default` function (the game's own
-- preset or CVar default, resolved at use time) or the page's tooltip resolver over its declared
-- schema. Run before the tests below replace profile tables.
apps.SeamlessCastbar.PlayerSizeDefault = function(axis)
    return apps.SeamlessCastbar.optionPages.player.defaults.profile.player[axis]
end
do
    local VALUE_TYPES = { toggle = true, select = true, range = true, color = true, input = true }
    -- Not stored settings: a picker for which saved fight to show.
    local notSettings = { ["SeamlessDamageMeter:history.fight"] = true }
    local missing = {}
    local function walk(root, group, path, name)
        for key, child in pairs(group.args or {}) do
            local childPath = { unpack(path) }
            childPath[#childPath + 1] = key
            local id = name .. ":" .. table.concat(childPath, ".")
            if child.type == "group" then
                walk(root, child, childPath, name)
            elseif VALUE_TYPES[child.type] and not notSettings[id] and name ~= "Test" then
                local option = core:GetSettingsOption(root, childPath, name)
                local ok, value = pcall(option.DefaultValue, option)
                -- Damage meter window controls need live windows; damage-meter-settings covers them.
                local liveWindow = not ok and name == "SeamlessDamageMeter" and childPath[1]:match("^window%d$")
                -- Core's dead Scale placeholder in a Size group is always disabled and has no value.
                local placeholder = key == "scale" and path[#path] == "size" and option:Read("disabled") == true
                if
                    not liveWindow
                    and not placeholder
                    and option:Read("default") == nil
                    and (not ok or value == nil)
                then
                    missing[#missing + 1] = id .. (ok and "" or (" (" .. tostring(value) .. ")"))
                end
            end
        end
    end
    for name, panel in pairs(coreApp.options.panels) do
        walk(panel.options, panel.options, {}, name)
    end
    table.sort(missing)
    assert(#missing == 0, "settings without a declared default:\n" .. table.concat(missing, "\n"))
end
local cast = apps.SeamlessCastbar
local castOptions = coreApp.options.panels.SeamlessCastbar.options
for _, key in ipairs({ "width", "height", "scale", "iconSize" }) do
    local option = core:GetSettingsOption(castOptions, { "player", "size", key }, "SeamlessCastbar")
    assert(not option:InEditModeLayout(), key .. " is profile-stored and must not claim Edit Mode layout storage")
end
assert(
    core:GetSettingsOption(castOptions, { "player", "position" }, "SeamlessCastbar"):InEditModeLayout(),
    "custom player position retains its layout storage tooltip"
)
-- The actual shared position builder must load before a feature's database exists.
-- Its bounds are resolved later and follow the current profile, including off-screen offsets.
local meter = apps.SeamlessDamageMeter
function meter:GetWindowSetting(config, key)
    return config.position[key]
end
meter.db.profile.windows[1] = { position = { x = 2500, y = -1400 } }
local position = core:GetSettingsOption(
    coreApp.options.panels.SeamlessDamageMeter.options,
    { "window1", "position", "x" },
    "SeamlessDamageMeter"
)
assert(position:Read("min") == -2500 and position:Read("max") == 2500)
local vertical = core:GetSettingsOption(
    coreApp.options.panels.SeamlessDamageMeter.options,
    { "window1", "position", "y" },
    "SeamlessDamageMeter"
)
assert(vertical:Read("min") == -1400 and vertical:Read("max") == 1400)
meter.db.profile = { windows = { { position = { x = -3500, y = 40 } } } }
assert(position:Read("min") == -3500 and position:Read("max") == 3500)
assert(vertical:Read("min") == -1080 and vertical:Read("max") == 1080)
assert(cast.optionPages.player.defaults.profile.player.icon.enabled)
assert(not cast.optionPages.target.defaults.profile.target.icon)
assert(cast.optionPages.player.config.args.rank.type == "toggle")
assert(cast.optionPages.player.config.args.castTime.args.enabled)
assert(cast.optionPages.player.config.args.hold.args.success.max == 3)
cast.db.profile.player = { enabled = true, rank = { enabled = true } }
local rank =
    core:GetSettingsOption(coreApp.options.panels.SeamlessCastbar.options, { "player", "rank" }, "SeamlessCastbar")
rank:Read("set", false)
assert(not rank:Read("get") and not rank:Read("disabled"), "A disabled feature can be enabled again")
rank:Read("set", true)
assert(rank:Read("get"))
cast.db.profile.player = { enabled = false, rank = { enabled = true } }
assert(not rank:Read("disabled"), "Obsolete bar enable values no longer guard feature switches")
assert(coreApp.config.categories.SeamlessTooltip.header)
assert(coreApp.config.categories["SeamlessTooltip:units"])
assert(apps.SeamlessChat.dbDefaults.profile.features.timestamps.format == "%H:%M:%S")
assert(apps.SeamlessChat.optionPages.general.config.args.sync == nil)
assert(apps.SeamlessChat.dbDefaults.profile.sync == nil)
assert(apps.SeamlessChat.optionPages.windows.config.args.background.args.color.hasAlpha)
assert(apps.SeamlessTooltip.dbDefaults.profile.features.Backdrop.backgroundColor.r == 0.09)
assert(apps.SeamlessUnitframes.dbDefaults.profile.unitFrames.player.healthBarColor == "class")

-- Metadata survives registration and refresh; changes are deferred past widget callbacks.
local profile = { enabled = true, color = { r = 1, g = 0, b = 0 } }
local changes = 0
local tagged = {
    type = "group",
    feature = true,
    new = true,
    blizzard = true,
    editMode = true,
    name = "Feature",
    settings = function()
        return profile
    end,
    toggled = function()
        changes = changes + 1
    end,
    args = { color = { type = "color", name = "Color", default = false } },
}
coreApp.options:RegisterAddon("Test", {
    title = "Test",
    pages = {
        general = { defaults = {}, config = { type = "group", name = "General", args = { tagged = tagged } } },
    },
})
assert(tagged.new and tagged.blizzard and tagged.editMode and tagged.args.color.default == false)
core:PrepareSettingsOptions(tagged) -- Repeated preparation must not duplicate the Enable row.
local tree = coreApp.options.panels.Test.options
local enabled = core:GetSettingsOption(tree, { "general", "tagged", "enabled" }, "Test")
enabled:Read("set", false)
assert(not profile.enabled and changes == 1)
profile = { enabled = true, color = { r = 0, g = 1, b = 0 } }
assert(enabled:Read("get"), "Getters follow the current profile")
local color = core:GetSettingsOption(tree, { "general", "tagged", "color" }, "Test")
assert(color:InEditModeLayout() and color:Read("default") == false)
color:Read("set", 0.2, 0.3, 0.4)
assert(profile.color.r == 0.2 and profile.color.b == 0.4)
local refreshed = 0
function coreApp.config:CreateOptionsPage() end
function coreApp.config:RefreshOptionsPage()
    refreshed = refreshed + 1
end
local page = {
    SetScript = function(self, _, fn)
        self.update = fn
    end,
}
coreApp.config.categories["Test:general"].create(page)
coreApp.config.pages["Test:general"] = page
coreApp.options:Refresh("Test")
assert(refreshed == 0)
page.update()
assert(refreshed == 1)
coreApp.options:Refresh("Seamless")
page.update()
assert(refreshed == 1)
local ok = pcall(function()
    core:GetOptionsDefaults({
        one = { defaults = { profile = { value = 1 } }, config = {} },
        two = { defaults = { profile = { value = 2 } }, config = {} },
    })
end)
assert(not ok, "Conflicting defaults must fail before AceDB starts")
for _, id in ipairs({
    "SeamlessCastbar.target",
    "SeamlessCastbar.focus",
    "SeamlessUnitframes.targettarget",
    "SeamlessUnitframes.focustarget",
    "SeamlessUI.fpsDisplay",
    "SeamlessUI.combinedBags",
}) do
    assert(customVisibilityIDs[id] == 1, "Custom frame must declare its header checkbox: " .. id)
end
assert(customVisibilityIDs["SeamlessDamageMeter.windows"] == 6, "Every meter page uses the same visibility setting")
for id in pairs(customVisibilityIDs) do
    assert(not id:match("^SeamlessDamageMeter%.window%d"), "No per-window meter visibility settings")
end
-- Exercise the real category lookup: shortcuts and General's addon buttons must
-- open an existing page even when the addon has no General page.
function coreApp.config:CreateWindow()
    self.frame = { Show = function() end, Raise = function() end }
end
function coreApp.config:Refresh() end
for _, addon in ipairs({ "SeamlessUnitframes", "SeamlessCastbar" }) do
    coreApp.options:Open(addon)
    assert(coreApp.config.selected == addon .. ":player", addon .. " shortcut opens Player")
    coreApp.options.addonButtons[addon].func()
    assert(coreApp.config.selected == addon .. ":player", addon .. " button opens Player")
    coreApp.options:Open(addon, "target")
    assert(coreApp.config.selected == addon .. ":target", "Explicit tabs remain selected")
end
-- General takes precedence over earlier pages; hidden pages are skipped and
-- equal-order pages use the same key ordering as the navigation tree.
local hidden = false
coreApp.options:RegisterAddon("Routing", {
    title = "Routing",
    pages = {
        general = {
            defaults = {},
            config = {
                type = "group",
                name = "General",
                order = 100,
                hidden = function()
                    return hidden
                end,
                args = {},
            },
        },
        first = { defaults = {}, config = { type = "group", name = "First", order = 10, args = {} } },
        tied = { defaults = {}, config = { type = "group", name = "Tied", order = 10, args = {} } },
        unavailable = {
            defaults = {},
            config = { type = "group", name = "Hidden", order = 0, hidden = true, args = {} },
        },
    },
})
coreApp.options:Open("Routing")
assert(coreApp.config.selected == "Routing:general")
hidden = true
coreApp.options:Open("Routing")
assert(coreApp.config.selected == "Routing:first", "Fallback follows visible navigation order")
coreApp.options:Open()
assert(coreApp.config.selected == "Seamless:general", "Core still defaults to General")
print("All addon page declarations, defaults, profile bindings, metadata, deferred refresh and shortcuts OK")
