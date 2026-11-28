# Split pane for Omarchy

An Omarchy plugin for one monitor with two inputs, such as the LG 45GX950A,
whose DisplayPort and HDMI inputs can share the screen (picture-by-picture) at
a lower refresh rate.

- **Both inputs on:** two ordinary monitors, each on its best mode, side by
  side.
- **One input off** (cable pulled, or <kbd>Super + Ctrl + Alt + P</kbd>): the
  remaining input runs its full resolution and refresh rate (5120x2160 at
  165Hz on the 45GX950A), and the missing input becomes a pane on the side it
  was on, at the share of the width it had. Its workspaces stay its own and go
  back to it when it returns.

## Keys

| Keys | Both inputs on | One input off |
|---|---|---|
| <kbd>Super + 1..5</kbd> | DisplayPort's workspaces 1-5 | Main side's workspaces 1-5 |
| <kbd>Super + 6..0</kbd> | HDMI's workspaces 1-5 | The pane shows HDMI's workspace 1-5 |
| <kbd>Super + Shift + N</kbd> | Move the window to that workspace | The same; 6-0 put it in the pane |
| <kbd>Super + Shift + Alt + N</kbd> | The same, without following it | The same |
| <kbd>Super + Shift + Ctrl + Left/Right</kbd> | Move the window to the other monitor | Move it across the split |
| <kbd>Ctrl + Alt + Tab</kbd> | Focus the other monitor | Focus the other side |
| <kbd>Super + Ctrl + Alt + P</kbd> | Switch HDMI off and split | Switch HDMI back on |

New windows open on the side that has focus. Windows on DisplayPort's
workspaces 6-10 move to HDMI's 1-5, since those keys now belong to HDMI.

The bar widget shows which: two monitors, or the split icon with the key of the
workspace in the pane. Clicking it does what <kbd>Super + Ctrl + Alt + P</kbd>
does.

The toggle is for when the HDMI cable stays plugged in but the monitor shows
only DisplayPort (picture-by-picture off): Linux still sees HDMI as connected
then, so nothing else can tell it is not on screen.

## Requirements

- Omarchy 4 with the Lua Hyprland config (`~/.config/hypr/hyprland.lua`).
- Hyprland 0.57 or later (Lua layouts and events).

Tested on Omarchy edge (4.0.0.r8512) with Hyprland 0.57.2, on an LG 45GX950A.

## Install

```bash
omarchy plugin add https://github.com/chibuzoro/omarchy-split-pane.git --enable
~/.config/omarchy/plugins/chibuzoro.split-pane/bin/setup
```

`bin/setup` links the Hyprland module into `~/.config/hypr/split-pane.lua`,
writes `~/.config/hypr/split-pane-settings.lua` (once, finding the monitor
whose two inputs are connected), adds `require("hypr.split-pane")` to the end
of `~/.config/hypr/hyprland.lua`, and reloads Hyprland. It is safe to run
again; run it after `omarchy refresh hyprland`, which resets `hyprland.lua`.

## Update

```bash
omarchy plugin update chibuzoro.split-pane
hyprctl reload
```

## Settings

`~/.config/hypr/split-pane-settings.lua`, never touched by updates:

```lua
return {
  monitor = "LG Electronics LG ULTRAGEAR+",  -- start of its description in `hyprctl monitors`
  main_input = "DP",      -- left with both on; Super + 1..5
  second_input = "HDMI",  -- Super + 6..0; switched by the toggle key
  main_keys = 5,          -- how many of Super + 1..0 belong to the main input
  toggle_key = "SUPER + CTRL + ALT + P",
}
```

Nothing happens while `monitor` is empty.

## Uninstall

```bash
~/.config/omarchy/plugins/chibuzoro.split-pane/bin/unsetup
omarchy plugin remove chibuzoro.split-pane
```

`bin/unsetup` brings pane windows back to ordinary workspaces first, then
removes the link, the `require` line and the plugin's state.

## How it works

- Omarchy already gives each monitor its own block of workspaces (DisplayPort
  1-10, HDMI 11-20) and moves an unplugged monitor's workspaces elsewhere,
  recording where they came from. The plugin reads that record.
- A pane window carries the tag `pane<id>`, `<id>` being its workspace on the
  missing input. The pane's shown workspace sits on the main side's active
  workspace; the others wait on hidden special workspaces `special:pane<id>`.
- The `lua:pane` layout tiles the two sides: one window fills a side, two sit
  side by side, more keep the first on the left and stack the rest.
- Both inputs are set to their best mode (largest, then fastest) after every
  monitor change.
- State lives in `~/.local/state/omarchy-split-pane/`.

## Limits

- The bar lists each monitor's own workspaces; while split, the pane's
  workspaces are not in that list (the widget shows the one on screen).
- The plugin replaces Omarchy's default tiling layout with `lua:pane`, so
  dwindle's split-direction and resize keys do not apply.
- With both inputs on, DisplayPort is placed on the left. Swap `main_input`
  and `second_input` if your monitor puts them the other way round.

## License

MIT
