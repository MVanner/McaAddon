--[[
    MyAddon - Core

    Owns the addon namespace, saved variables, module registry and event
    dispatch. Features live in Modules/*.lua; see Modules/Example.lua for
    the pattern and README.md for the full module API.
]]

local ADDON_NAME, ns = ...

local MyAddon = {}
ns.MyAddon = MyAddon
_G.MyAddon = MyAddon -- global so you can /dump MyAddon in-game

MyAddon.name = ADDON_NAME

-- Settings that belong to the addon itself, not to a module.
-- They are shown on the main "MyAddon" settings page.
MyAddon.coreDefaults = {
    showLoginMessage = true,
}

MyAddon.coreOptions = {
    {
        key = "showLoginMessage",
        type = "checkbox",
        label = "Show login message",
        tooltip = "Print a short message in chat when you log in.",
    },
}

local modules = {}     -- [name] = module
local moduleOrder = {} -- names, in registration order

---------------------------------------------------------------------------
-- Helpers
---------------------------------------------------------------------------

function MyAddon:Print(...)
    print("|cff33ff99" .. ADDON_NAME .. "|r:", ...)
end

-- Copy every key from defaults that is missing in target, recursively.
-- A saved value whose type no longer matches its default is reset, so an
-- old or hand-edited SavedVariables file never breaks the settings panel.
local function applyDefaults(target, defaults)
    for key, default in pairs(defaults) do
        local value = target[key]
        if type(default) == "table" then
            if type(value) ~= "table" then
                value = {}
                target[key] = value
            end
            applyDefaults(value, default)
        elseif value == nil or type(value) ~= type(default) then
            target[key] = default
        end
    end
end

-- Call module:method(...) if it exists. An error is reported through WoW's
-- error handler instead of stopping the caller, so one broken module cannot
-- take the others down. Returns false if the method raised an error.
local function safeCall(module, method, ...)
    local fn = module[method]
    if not fn then
        return true
    end
    local args = { n = select("#", ...), ... }
    return xpcall(function()
        return fn(module, unpack(args, 1, args.n))
    end, geterrorhandler())
end
MyAddon.SafeCall = safeCall

---------------------------------------------------------------------------
-- Module prototype
---------------------------------------------------------------------------

local Module = {}
Module.__index = Module

function Module:Print(...)
    print("|cff33ff99" .. ADDON_NAME .. "|r |cffffd100" .. self.name .. "|r:", ...)
end

-- Register a WoW event for this module.
-- handler: a function(module, event, ...) or the name of a module method.
-- Default handler: the method with the same name as the event.
function Module:RegisterEvent(event, handler)
    handler = handler or event
    if type(handler) == "string" then
        local methodName = handler
        if type(self[methodName]) ~= "function" then
            error("Module '" .. self.name .. "' has no handler for " .. event, 2)
        end
        handler = function(module, ...) return module[methodName](module, ...) end
    end
    self.eventHandlers[event] = handler
    self.eventFrame:RegisterEvent(event)
end

function Module:UnregisterEvent(event)
    self.eventHandlers[event] = nil
    self.eventFrame:UnregisterEvent(event)
end

function Module:UnregisterAllEvents()
    self.eventHandlers = {}
    self.eventFrame:UnregisterAllEvents()
end

---------------------------------------------------------------------------
-- Module registry
---------------------------------------------------------------------------

--[[
    Create and register a module.

    spec.defaults  table of default saved values (module.db is built from it)
    spec.options   list of settings shown on the module's settings page

    Optional methods you can define on the returned module:
      OnInitialize()               once, after saved variables are loaded
      OnEnable()                   at login (if enabled) and when switched on
      OnDisable()                  when switched off; events are already gone
      OnSettingChanged(key, value) when the player changes an option
]]
function MyAddon:NewModule(name, spec)
    if type(name) ~= "string" or name == "" then
        error("NewModule: name must be a non-empty string", 2)
    end
    if modules[name] then
        error("Duplicate module '" .. name .. "'", 2)
    end
    spec = spec or {}

    local defaults = spec.defaults or {}
    if defaults.enabled == nil then
        defaults.enabled = true
    end

    local module = setmetatable({
        name = name,
        defaults = defaults,
        options = spec.options or {},
        enabled = false,
        eventHandlers = {},
        eventFrame = CreateFrame("Frame"),
    }, Module)

    module.eventFrame:SetScript("OnEvent", function(_, event, ...)
        local handler = module.eventHandlers[event]
        if handler and module.enabled then
            handler(module, event, ...)
        end
    end)

    modules[name] = module
    moduleOrder[#moduleOrder + 1] = name
    return module
end

function MyAddon:GetModule(name)
    return modules[name]
end

-- for index, module in MyAddon:IterateModules() do ... end
function MyAddon:IterateModules()
    local i = 0
    return function()
        i = i + 1
        local name = moduleOrder[i]
        if name then
            return i, modules[name]
        end
    end
end

-- Turn a module on or off and remember the choice.
function MyAddon:SetModuleEnabled(name, enabled)
    local module = modules[name]
    if not module then
        error("Unknown module '" .. tostring(name) .. "'", 2)
    end
    enabled = enabled and true or false
    module.db.enabled = enabled

    if enabled and not module.enabled then
        module.enabled = true
        if not safeCall(module, "OnEnable") then
            -- Broken OnEnable: leave the module off and drop half-made state.
            module.enabled = false
            module:UnregisterAllEvents()
        end
    elseif not enabled and module.enabled then
        module.enabled = false
        module:UnregisterAllEvents()
        safeCall(module, "OnDisable")
    end
end

---------------------------------------------------------------------------
-- Startup
---------------------------------------------------------------------------

local function onAddonLoaded()
    MyAddonDB = MyAddonDB or {}
    local db = MyAddonDB
    db.core = db.core or {}
    db.modules = db.modules or {}
    applyDefaults(db.core, MyAddon.coreDefaults)
    MyAddon.db = db

    for _, module in MyAddon:IterateModules() do
        db.modules[module.name] = db.modules[module.name] or {}
        module.db = db.modules[module.name]
        applyDefaults(module.db, module.defaults)
    end

    for _, module in MyAddon:IterateModules() do
        safeCall(module, "OnInitialize")
    end

    ns.Settings:Build()
end

local function onPlayerLogin()
    for _, module in MyAddon:IterateModules() do
        if module.db.enabled then
            MyAddon:SetModuleEnabled(module.name, true)
        end
    end

    if MyAddon.db.core.showLoginMessage then
        MyAddon:Print("loaded. Type /myaddon for settings.")
    end
end

local loader = CreateFrame("Frame")
loader:RegisterEvent("ADDON_LOADED")
loader:RegisterEvent("PLAYER_LOGIN")
loader:SetScript("OnEvent", function(self, event, arg1)
    if event == "ADDON_LOADED" and arg1 == ADDON_NAME then
        self:UnregisterEvent("ADDON_LOADED")
        onAddonLoaded()
    elseif event == "PLAYER_LOGIN" then
        self:UnregisterEvent("PLAYER_LOGIN")
        onPlayerLogin()
    end
end)

---------------------------------------------------------------------------
-- Slash command
---------------------------------------------------------------------------

SLASH_MYADDON1 = "/myaddon"
SlashCmdList.MYADDON = function()
    ns.Settings:Open()
end
