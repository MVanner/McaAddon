# MyAddon

Extensible addon skeleton for WoW: Forever. Features are modules, one file
each. A settings page is generated for every module from a few lines of
declaration.

## Install

Copy the `MyAddon` folder to:

```
World of Warcraft\_forever_\Interface\AddOns\MyAddon
```

Then set the real interface number in `MyAddon.toc`. In-game, run:

```
/dump select(4, GetBuildInfo())
```

Replace `120000` on the `## Interface:` line with the number it prints.

Open the settings with `/myaddon` or Esc > Options > AddOns > MyAddon.

## Files

| File | Purpose |
|------|---------|
| `MyAddon.toc` | Load order and saved variables. Add each new module here. |
| `Core.lua` | Namespace, saved variables, module registry, events, `/myaddon`. |
| `Settings.lua` | Builds the settings panel from module declarations. |
| `Modules/Example.lua` | Template module. Copy it to start a feature. |

## Add a feature

1. Copy `Modules/Example.lua` to `Modules/MyFeature.lua`.
2. Change the name in `MyAddon:NewModule("MyFeature", { ... })`.
3. Edit `defaults` and `options`.
4. Add `Modules\MyFeature.lua` to the end of `MyAddon.toc`.
5. `/reload` in-game.

## Module API

```lua
local _, ns = ...
local MyAddon = ns.MyAddon

local M = MyAddon:NewModule("Name", {
    defaults = { key = value, ... }, -- saved in MyAddonDB.modules.Name
    options  = { option, ... },      -- shown on the module's settings page
})
```

Fields and methods on a module:

| Name | What it does |
|------|--------------|
| `M.db` | The module's saved settings, e.g. `M.db.key`. |
| `M.enabled` | `true` while the module is switched on. |
| `M:RegisterEvent(event, handler?)` | Listen to an event. The handler is a function `(module, event, ...)`, a method name, or (by default) the method named after the event. |
| `M:UnregisterEvent(event)` | Stop listening to an event. |
| `M:UnregisterAllEvents()` | Stop listening to all events. |
| `M:Print(...)` | Print to chat, prefixed with the addon and module name. |

Hooks you can define (all optional):

| Hook | When it runs |
|------|--------------|
| `M:OnInitialize()` | Once, after saved variables are loaded. |
| `M:OnEnable()` | At login if enabled, and when the player switches it on. Register events here. |
| `M:OnDisable()` | When the player switches it off. Events are already unregistered. |
| `M:OnSettingChanged(key, value)` | After the player changes one of the module's options. |

Addon-level helpers: `MyAddon:GetModule(name)`, `MyAddon:IterateModules()`,
`MyAddon:SetModuleEnabled(name, enabled)`, `MyAddon:Print(...)`.

## Options

Every option needs a matching key in `defaults`. The default's type decides
the saved type. An "Enabled" checkbox is added to every module automatically.

```lua
{ key = "show",  type = "checkbox", label = "Show frame", tooltip = "Optional" }
{ key = "scale", type = "slider",   label = "Scale", min = 0.5, max = 2, step = 0.1 }
{ key = "mode",  type = "dropdown", label = "Mode",
  values = { { value = "a", label = "Option A" }, { value = "b", label = "Option B" } } }
```

Saved data stays valid when you add options later: missing keys get their
default, and a saved value of the wrong type is reset to the default.

Options for the addon itself (not a module) live in `MyAddon.coreDefaults`
and `MyAddon.coreOptions` in `Core.lua`. They show on the main MyAddon page.

## Tests

Tests run outside the game with LuaJIT (Lua 5.1, the same as WoW) against
a small mock of the WoW API in `tests/wow_mock.lua`. From the folder that
contains `MyAddon/` and `tests/`:

```
luajit tests/run.lua
```

Add a test file as `tests/<name>_spec.lua`. If a new module uses a WoW API
the mock does not have, add a stub for it to `tests/wow_mock.lua`.
