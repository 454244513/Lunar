# Lunar

Lunar is a Roblox client UI library for windows, tabs, controls, notifications, and saved preferences.

Lunar continues the Moon UI library in a standalone repository.

[Homepage](https://454244513.github.io/Lunar/) · [Documentation](https://454244513.github.io/Lunar/overview.html) · [Quickstart](https://454244513.github.io/Lunar/getting-started.html)

| Path | Purpose |
| --- | --- |
| [src/init.luau](src/init.luau) | Luau module entry point |
| [examples/ui-demo.lua](examples/ui-demo.lua) | Interactive control demo |
| [docs/](docs/) | English documentation and GitHub Pages site files |

## Run the UI demo

In a compatible Roblox client host with `loadstring`, `gethui()`, and `game:HttpGet`, run:

```lua
local window = assert(loadstring(game:HttpGet(
    "https://raw.githubusercontent.com/454244513/Lunar/main/examples/ui-demo.lua"
)))()
```

The gallery includes tagged controls, single- and multi-color pickers, live stats, themes, notifications, and dialogs.

For local use, place `src/init.luau` and `examples/ui-demo.lua` at those paths in the client host's file workspace and run `assert(loadstring(readfile("examples/ui-demo.lua")))()`. The demo also accepts an already loaded Lunar module as its first argument.

## Migrate from Moon UI

1. Point the old project's UI loader at [Lunar's module entry point](src/init.luau). In a compatible host, the GitHub loader is:

   ```lua
   local Lunar = assert(loadstring(game:HttpGet(
       "https://raw.githubusercontent.com/454244513/Lunar/main/src/init.luau"
   )))()
   ```

2. Verify that the project opens with Lunar, then remove its bundled Moon UI files and obsolete loader references. Update window and control calls against the [Windows guide](docs/windows.html). Use `Dark` if your old configuration selected the `Default` theme.
3. Keep your project translations and adapt them to the [localization API](docs/localization.html). If a legacy file uses a different encoding, identify it before converting the file to UTF-8.
4. Preserve user profiles when removing the bundled library. Lunar's default profile path is under `Lunar/Configs/`. If the old project used a different path, see the [Saving guide](docs/saving.html) for configuring the profile folder before migrating any files.

## Documentation

Read the [Lunar documentation](https://454244513.github.io/Lunar/overview.html) on GitHub Pages for the quickstart, component examples, and configuration guides. For offline browsing, open [docs/overview.html](docs/overview.html) from a local checkout.
