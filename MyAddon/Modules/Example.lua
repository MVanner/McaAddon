--[[
    Example module: a template to copy when you add a feature.

    To make a new feature:
      1. Copy this file to Modules/YourFeature.lua
      2. Change the module name and the defaults/options
      3. Add "Modules\YourFeature.lua" to MyAddon.toc
    Its settings page appears under Esc > Options > AddOns > MyAddon.
]]

local _, ns = ...
local MyAddon = ns.MyAddon

local Example = MyAddon:NewModule("Example", {
    -- Every option below needs a default here. These are saved per account
    -- in MyAddonDB.modules.Example and available as self.db.<key>.
    defaults = {
        greet = true,
        delay = 2,
        style = "short",
    },

    -- What the settings page shows. An "Enabled" checkbox is added for you.
    options = {
        {
            key = "greet",
            type = "checkbox",
            label = "Greet on login",
            tooltip = "Say hello in chat after you enter the world.",
        },
        {
            key = "delay",
            type = "slider",
            label = "Greeting delay (seconds)",
            min = 0, max = 10, step = 1,
        },
        {
            key = "style",
            type = "dropdown",
            label = "Greeting style",
            values = {
                { value = "short", label = "Short" },
                { value = "long", label = "Long" },
            },
        },
    },
})

-- Runs once, after saved variables are loaded. Good for one-time setup.
function Example:OnInitialize()
end

-- Runs at login (when enabled) and whenever the player switches it on.
-- Register events here: they are removed automatically on disable.
function Example:OnEnable()
    self:RegisterEvent("PLAYER_ENTERING_WORLD")
end

-- Runs when the player switches the module off. Undo visible changes here
-- (hide frames, restore hooks). Events are already unregistered.
function Example:OnDisable()
end

-- Runs when the player changes one of this module's options.
function Example:OnSettingChanged(key, value)
end

-- Event handler: same name as the event.
function Example:PLAYER_ENTERING_WORLD()
    -- Greet only the first time per session.
    self:UnregisterEvent("PLAYER_ENTERING_WORLD")

    if not self.db.greet then
        return
    end

    C_Timer.After(self.db.delay, function()
        if not self.enabled then return end -- switched off while waiting
        if self.db.style == "long" then
            self:Print("Hello! Type /myaddon to open the settings.")
        else
            self:Print("Hello!")
        end
    end)
end
