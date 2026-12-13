--[[
    MyAddon - Settings

    Builds the options panel (Esc > Options > AddOns > MyAddon) from the
    declarations in Core.lua (coreOptions) and in each module (options).
    You should not need to edit this file to add a feature: declare
    options on your module instead.

    Option fields:
      key      saved-variable key; must have a value in the module's defaults
      type     "checkbox" | "slider" | "dropdown"
      label    text shown in the panel
      tooltip  optional hover text
      min, max, step                 slider only
      values = { { value = ..., label = "..." }, ... }   dropdown only
]]

local ADDON_NAME, ns = ...
local MyAddon = ns.MyAddon

local SettingsPanel = {}
ns.Settings = SettingsPanel

---------------------------------------------------------------------------
-- Control builders, one per option type
---------------------------------------------------------------------------

local builders = {}

function builders.checkbox(category, setting, option)
    Settings.CreateCheckbox(category, setting, option.tooltip)
end

function builders.slider(category, setting, option)
    local sliderOptions = Settings.CreateSliderOptions(option.min or 0, option.max or 100, option.step or 1)
    sliderOptions:SetLabelFormatter(MinimalSliderWithSteppersMixin.Label.Right)
    Settings.CreateSlider(category, setting, sliderOptions, option.tooltip)
end

function builders.dropdown(category, setting, option)
    local function getOptions()
        local container = Settings.CreateControlTextContainer()
        for _, entry in ipairs(option.values or {}) do
            container:Add(entry.value, entry.label)
        end
        return container:GetData()
    end
    Settings.CreateDropdown(category, setting, getOptions, option.tooltip)
end

---------------------------------------------------------------------------
-- Registration
---------------------------------------------------------------------------

--[[
    Add one option to a category.
      owner     name used in errors and in the variable id ("Core" or module name)
      db        saved table the value lives in
      defaults  defaults table the option's default comes from
      onChange  function(key, value), called after the player changes it
]]
local function addOption(category, owner, db, defaults, option, onChange)
    local default = defaults[option.key]
    if default == nil then
        error("Module '" .. owner .. "' option '" .. tostring(option.key) .. "' has no default", 0)
    end
    local build = builders[option.type]
    if not build then
        error("Module '" .. owner .. "' option '" .. option.key .. "' has unknown type '" .. tostring(option.type) .. "'", 0)
    end

    local variable = ADDON_NAME .. "_" .. owner .. "_" .. option.key
    local setting = Settings.RegisterAddOnSetting(
        category, variable, option.key, db, type(default), option.label or option.key, default)

    -- Read the value from db rather than from the callback's arguments:
    -- their order has changed between client versions.
    setting:SetValueChangedCallback(function()
        onChange(option.key, db[option.key])
    end)

    build(category, setting, option)
end

local function buildModulePage(rootCategory, module)
    local category = Settings.RegisterVerticalLayoutSubcategory(rootCategory, module.name)

    local enabledOption = {
        key = "enabled",
        type = "checkbox",
        label = "Enabled",
        tooltip = "Turn the " .. module.name .. " module on or off.",
    }
    addOption(category, module.name, module.db, module.defaults, enabledOption, function(_, value)
        MyAddon:SetModuleEnabled(module.name, value)
    end)

    for _, option in ipairs(module.options) do
        addOption(category, module.name, module.db, module.defaults, option, function(key, value)
            MyAddon.SafeCall(module, "OnSettingChanged", key, value)
        end)
    end
end

-- Called once by Core after saved variables are loaded.
function SettingsPanel:Build()
    local root = Settings.RegisterVerticalLayoutCategory(ADDON_NAME)
    self.category = root

    for _, option in ipairs(MyAddon.coreOptions) do
        addOption(root, "Core", MyAddon.db.core, MyAddon.coreDefaults, option, function() end)
    end

    for _, module in MyAddon:IterateModules() do
        buildModulePage(root, module)
    end

    Settings.RegisterAddOnCategory(root)
end

function SettingsPanel:Open()
    if self.category then
        Settings.OpenToCategory(self.category:GetID())
    end
end
