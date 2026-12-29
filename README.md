# Lunar

Lunar is a Roblox client UI library for windows, tabs, controls, notifications, and saved preferences.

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

## Documentation

Open [docs/index.html](docs/index.html) directly in a browser to read the quickstart and API guides locally.
