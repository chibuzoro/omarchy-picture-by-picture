# Picture-by-picture for Omarchy

Picture-by-picture by software, for one monitor with two inputs, such as the
LG 45GX950A. The monitor's own picture-by-picture mode shows DisplayPort and
HDMI side by side, but at a lower refresh rate (75Hz and 60Hz on the
45GX950A). This plugin does it in software instead: the DisplayPort input keeps
the whole screen at its full resolution and refresh rate (5120x2160 at 165Hz),
and HDMI's workspaces fill a pane on the side HDMI had, half the screen by
default.

- **Picture-by-picture on** (<kbd>Super + Ctrl + Alt + P</kbd>, the bar widget,
  or HDMI's cable pulled): one screen, split in two. HDMI's workspaces are in
  the pane, half the screen wide unless set otherwise.
- **Picture-by-picture off**: HDMI is a screen of its own again and gets its
  workspaces back. You see it only while the monitor's own picture-by-picture
  mode is on.

## Keys

| Keys | Picture-by-picture off | Picture-by-picture on |
|---|---|---|
| <kbd>Super + 1..5</kbd> | DisplayPort's workspaces 1-5 | Main side's workspaces 1-5 |
| <kbd>Super + 6..0</kbd> | HDMI's workspaces 1-5 | The pane shows HDMI's workspace 1-5 |
| <kbd>Super + Shift + N</kbd> | Move the window to that workspace | The same; 6-0 put it in the pane |
| <kbd>Super + Shift + Alt + N</kbd> | The same, without following it | The same |
| <kbd>Super + Shift + Ctrl + Left/Right</kbd> | Move the window to the other monitor | Move it across the split |
| <kbd>Ctrl + Alt + Tab</kbd> | Focus the other monitor | Focus the other side |
| <kbd>Super + Ctrl + Alt + P</kbd> | Turn picture-by-picture on | Turn it off |

The two sides take focus and the pointer as two monitors do in Omarchy:

- A workspace key for the side that has focus leaves the pointer where it is.
- A workspace key for the other side moves the pointer there first, to the
  middle of the window last focused on that side (or of the side, if it holds
  none), as switching to another monitor's workspace does.
- Clicking a workspace number on the bar leaves the pointer on the bar.
- <kbd>Ctrl + Alt + Tab</kbd> moves focus and the pointer to the other side.

One difference remains: on two monitors, switching to an empty workspace
leaves no window focused. On one screen, Hyprland always focuses a window, so
the other side's window keeps the keyboard; the empty side still counts as
focused for the keys.

New windows open on the side that has focus. Windows on DisplayPort's
workspaces 6-10 move to HDMI's 1-5, since those keys belong to HDMI.

The bar widget is a button that turns picture-by-picture on and off. While it
is on, the pane's workspaces also show on the bar, the way Omarchy's workspace
row shows a monitor's, and where the second input's own bar would begin: at
the pane's left edge. They carry their keys (6 to 0), fade while empty, and the
one on screen is drawn as a square; click one to show it, or scroll along the
row. The Omarchy menu button follows them, as it follows the workspace row on
every screen's bar.

Two monitors give the second input a bar of its own; here the pane shares the
main input's, so where the row goes is a setting, `row_position`: `"left"`
(right after the main input's workspace row and the menu button), `"center"`
(after the clock and the icons around it, the default) or `"right"` (before
the right-hand icons). It follows those groups as you move widgets between
the bar's sections (it reads the bar's layout), and keeps at least `row_gap`
clear of every bar widget: it measures them every second while it shows, and
moves to the free stretch nearest its place as they grow, shrink, move or
come and go. Where no stretch is long enough, the row goes beside the button
instead. A fullscreen window covers the row as it covers the bar. With the bar down
the side of the screen, or the pane on the left (DisplayPort unplugged), the
row stays beside the button instead.

## Requirements

- Omarchy 4 with the Lua Hyprland config (`~/.config/hypr/hyprland.lua`).
- Hyprland 0.57 or later (Lua layouts and events).

Tested on Omarchy edge (4.0.0.r8512) with Hyprland 0.57.2, on an LG 45GX950A.

## Install

```bash
omarchy plugin add https://github.com/chibuzoro/omarchy-picture-by-picture.git --enable
~/.config/omarchy/plugins/chibuzoro.picture-by-picture/bin/setup
```

`bin/setup` links the Hyprland module into `~/.config/hypr/pbp.lua`, writes
`~/.config/hypr/pbp-settings.lua` (once, finding the monitor whose two inputs
are connected), adds `require("hypr.pbp")` to the end of
`~/.config/hypr/hyprland.lua`, and reloads Hyprland. It is safe to run again;
run it after `omarchy refresh hyprland`, which resets `hyprland.lua`. It also
moves an install of this plugin's earlier ids, `chibuzoro.pbp` and
`chibuzoro.split-pane`, over; remove the old one afterwards with
`omarchy plugin remove <old id>`.

## Update

```bash
omarchy plugin update chibuzoro.picture-by-picture
hyprctl reload
omarchy restart shell   # when the update changed the bar widget
```

The running shell keeps the widget it loaded; `omarchy-shell shell
reloadPlugins` did not replace it in testing, `omarchy restart shell` did.

## Settings

`~/.config/hypr/pbp-settings.lua`, never touched by updates:

```lua
return {
  monitor = "LG Electronics LG ULTRAGEAR+",  -- start of its description in `hyprctl monitors`
  main_input = "DP",      -- keeps the screen; Super + 1..5
  second_input = "HDMI",  -- goes into the pane; Super + 6..0
  main_keys = 5,          -- how many of Super + 1..0 belong to the main input
  pane_share = 0.5,       -- the pane's share of the screen's width
  row_position = "center", -- the pane's workspace row: after the left group, the center group, or before the right
  row_gap = 24,           -- the least space between it and the bar's own widgets
  toggle_key = "SUPER + CTRL + ALT + P",
}
```

Nothing happens while `monitor` is empty.

## Uninstall

```bash
~/.config/omarchy/plugins/chibuzoro.picture-by-picture/bin/unsetup
omarchy plugin remove chibuzoro.picture-by-picture
```

`bin/unsetup` turns picture-by-picture off and brings pane windows back to
ordinary workspaces first, then removes the link, the `require` line and the
plugin's state.

## How it works

- Turning picture-by-picture on mirrors HDMI onto DisplayPort. Hyprland then
  stops giving HDMI a screen of its own at once; switching the HDMI output off
  instead blocks Hyprland for about 3.5 seconds on the 45GX950A, and the
  screen freezes for that long. The mirror costs nothing measurable at idle.
- Omarchy gives each monitor its own block of workspaces (DisplayPort 1-10,
  HDMI 11-20). A pane window carries the tag `pane<id>`, `<id>` being its
  workspace on HDMI. The pane's shown workspace sits on the main side's
  active workspace; the others wait on hidden special workspaces
  `special:pane<id>`.
- When HDMI's cable is pulled, Omarchy moves its workspaces onto DisplayPort
  and records where they came from; the plugin reads that record.
- The `lua:pane` layout tiles the two sides: one window fills a side, two sit
  side by side, more keep the first on the left and stack the rest.
- Both inputs are set to their best mode (largest, then fastest) after every
  monitor change, and each is kept on its own workspaces.
- State lives in `~/.local/state/omarchy-pbp/`.

## Limits

- The bar lists each monitor's own workspaces; while picture-by-picture is on,
  the pane's workspaces are not in that list (the widget shows the one on
  screen).
- The plugin replaces Omarchy's default tiling layout with `lua:pane`, so
  dwindle's split-direction and resize keys do not apply.
- With picture-by-picture off, DisplayPort is placed on the left. Swap
  `main_input` and `second_input` if your monitor puts them the other way
  round.
- The mirror's cost was measured at idle only, not under load such as video
  playing at 165Hz.

## License

MIT
