# Picture-by-picture for Omarchy

Picture-by-picture by software, for one monitor with two inputs, such as the
LG 45GX950A.

The monitor's own picture-by-picture mode shows DisplayPort and HDMI side by
side, but each at a lower refresh rate (75Hz and 60Hz on the 45GX950A). This
plugin does it in software instead: DisplayPort keeps the whole screen at its
full resolution and refresh rate (5120x2160 at 165Hz), and HDMI's workspaces
fill a pane beside it, half the screen by default. Turn it off and HDMI is a
screen of its own again, with its workspaces back.

- [Install](#install)
- [Using it](#using-it): turning it on and off, the keys, the bar
- [Settings](#settings): what each does and how to change them
- [How it behaves](#how-it-behaves): focus and the pointer, switching, unplugging
- [Update](#update) · [Uninstall](#uninstall) · [How it works](#how-it-works) · [Limits](#limits) · [Changelog](CHANGELOG.md)

## Install

Needs Omarchy 4 with the Lua Hyprland config (`~/.config/hypr/hyprland.lua`)
and Hyprland 0.57 or later. Tested on Omarchy edge (4.0.0.r8512) with Hyprland
0.57.2, on an LG 45GX950A.

```bash
omarchy plugin add https://github.com/chibuzoro/omarchy-picture-by-picture.git --enable
~/.config/omarchy/plugins/chibuzoro.picture-by-picture/bin/setup
```

`omarchy plugin add` installs the plugin and puts its button on the bar.
`bin/setup` wires its Hyprland part in:

- links the module to `~/.config/hypr/pbp.lua`;
- writes your settings to `~/.config/hypr/pbp-settings.lua`, once, filling in
  the monitor whose two inputs are connected (with only one connected, set
  `monitor` yourself; see [Settings](#settings));
- adds `require("hypr.pbp")` to the end of `~/.config/hypr/hyprland.lua`;
- reloads Hyprland and checks it reports no config errors.

It is safe to run again. Run it after `omarchy refresh hyprland`, which resets
`hyprland.lua`. It also moves an install of this plugin's earlier ids
(`chibuzoro.pbp`, `chibuzoro.split-pane`) over; remove the old one afterwards
with `omarchy plugin remove <old id>`.

## Using it

### On and off

| | What you see |
|---|---|
| **Picture-by-picture on** | One screen at full refresh rate, split in two: DisplayPort's workspaces on one side, HDMI's in the pane on the other. |
| **Picture-by-picture off** | DisplayPort and HDMI are two monitors. You see HDMI only while the monitor's own picture-by-picture mode is on. |

Turn it on or off with <kbd>Super + Ctrl + Alt + P</kbd> or the button on the
bar. It also turns on by itself when HDMI's cable is pulled, and off when it
is plugged back in.

Note the two meanings of "picture-by-picture": this plugin's is on when the
monitor's own is off, and the other way round.

### Keys

Every key the plugin adds or changes is in Omarchy's keybindings menu
(<kbd>Super + K</kbd>); search it for **picture** to list them.

| Keys | Picture-by-picture off | Picture-by-picture on | Omarchy without the plugin |
|---|---|---|---|
| <kbd>Super + 1..5</kbd> | DisplayPort's workspaces 1-5 | The main side's workspaces 1-5 | The focused monitor's workspaces 1-5 |
| <kbd>Super + 6..0</kbd> | HDMI's workspaces 1-5 | The pane shows HDMI's workspace 1-5 | The focused monitor's workspaces 6-10 |
| <kbd>Super + Shift + N</kbd> | Move the window to that workspace | The same; 6-0 put it in the pane | The focused monitor's workspace N |
| <kbd>Super + Shift + Alt + N</kbd> | The same, without following it | The same | The same, focused monitor |
| <kbd>Super + Shift + Ctrl + Left/Right</kbd> | Move the window to the other monitor | Move it across the split | Move it to the other monitor |
| <kbd>Ctrl + Alt + Tab</kbd> | Focus the other monitor | Focus the other side | Focus the next monitor |
| <kbd>Super + Ctrl + Alt + P</kbd> | Turn picture-by-picture on | Turn it off | (not bound) |

So the keys no longer follow the focused monitor: 1-5 always mean
DisplayPort's workspaces and 6-0 HDMI's, wherever those show. Windows on
DisplayPort's workspaces 6-10, which no key reaches any more, move to HDMI's
1-5.

### The bar

The plugin's **button** (among the right-hand icons) turns picture-by-picture
on and off. It shows two monitors while it is off and a split screen while it
is on; hover it for what it will do.

While picture-by-picture is on, the **pane's workspace row** shows on the bar,
the way Omarchy's workspace row shows a monitor's:

- numbers for the keys that show them, 6 to 0;
- faded while empty, the one on screen drawn as a square;
- click one to show it, or scroll along the row;
- the Omarchy menu button after it, as on every screen's bar.

Two monitors give HDMI a bar of its own. Here the pane shares DisplayPort's,
so where the row goes is a setting, [`row_position`](#settings): after the
left group (DisplayPort's workspace row and the menu button), after the
center group (the clock and the icons around it, the default), or before the
right-hand icons. The row keeps clear of the bar's own widgets and moves out
of their way as they change; see [How it behaves](#how-it-behaves).

## Settings

Your settings are in `~/.config/hypr/pbp-settings.lua`. Updates never touch
it.

```lua
return {
  monitor = "LG Electronics LG ULTRAGEAR+",
  main_input = "DP",
  second_input = "HDMI",
  main_keys = 5,
  pane_share = 0.5,
  row_position = "center",
  row_gap = 24,
  toggle_key = "SUPER + CTRL + ALT + P",
}
```

| Setting | Default | What it does |
|---|---|---|
| `monitor` | found by `bin/setup` | The monitor, by the start of its description in `hyprctl monitors`. Nothing happens while it is empty. |
| `main_input` | `"DP"` | The input that keeps the screen, by connector name prefix. Its workspaces are on <kbd>Super + 1..5</kbd>, and with picture-by-picture off it is placed on the left. |
| `second_input` | `"HDMI"` | The input whose workspaces go into the pane; <kbd>Super + 6..0</kbd>. |
| `main_keys` | `5` | How many of <kbd>Super + 1..0</kbd> belong to the main input (1 to 9); the rest go to the second. |
| `pane_share` | `0.5` | The pane's share of the screen's width, 0.1 to 0.9. |
| `row_position` | `"center"` | Where the pane's workspace row goes on the bar: `"left"` (after DisplayPort's workspace row and the menu button), `"center"` (after the clock and the icons around it) or `"right"` (before the right-hand icons). |
| `row_gap` | `24` | The least space between the pane's row and the bar's own widgets, in the bar's spacing units (0 to 200). |
| `toggle_key` | `"SUPER + CTRL + ALT + P"` | The key that turns picture-by-picture on and off. |

**To change one,** edit the file, save, and run:

```bash
hyprctl reload
```

Everything applies at that reload: the keys, the bar row (it moves within a
second), and the pane's width, including a pane already on screen. A setting
left out takes its default, and a value out of range falls back to the
default.

## How it behaves

### Focus and the pointer

The two sides take focus and the pointer as two monitors do in Omarchy
(measured against stock Omarchy with two monitors):

- A workspace key for the side that has focus leaves the pointer where it is.
- A workspace key for the other side moves the pointer there first, to the
  middle of the window last focused on that side (or of the side, if it holds
  none), as switching to another monitor's workspace does.
- Clicking a workspace number on the bar, for either side, leaves the pointer
  on the bar.
- <kbd>Ctrl + Alt + Tab</kbd> moves focus and the pointer to the other side,
  empty or not.
- Moving the pointer onto a side focuses it, as moving onto a monitor does.
- New windows open on the side that has focus, also when it is empty: an app
  started from the Omarchy menu on an empty workspace opens there.

One difference remains: on two monitors, an empty monitor has no window
focused. On one screen Hyprland always focuses a window, so the other side's
window keeps the keyboard; the empty side still counts as focused for new
windows and the keys.

### Switching

- Switching the main side's workspace does not disturb the pane: its windows
  are moved to the new workspace before the switch, so the pane stays still.
- Turning picture-by-picture on or off does not freeze the screen (Hyprland
  stalls for at most a few tens of milliseconds).

### The bar row

- The row measures where the bar's own widgets are every second while it
  shows, and reads which section each is in from the bar's layout
  (`~/.config/omarchy/shell.json`). As widgets grow, shrink, come and go, or
  move between sections, it moves to the free stretch nearest its place.
- Where no stretch is long enough, it goes beside the button instead, as it
  does with the bar down the side of the screen, or with the pane on the left
  (DisplayPort unplugged, so DisplayPort's workspaces are the pane).
- A fullscreen window covers it, as it covers the bar.

### Unplugging

- Pulling HDMI's cable turns picture-by-picture on; plugging it back in turns
  it off and returns HDMI's workspaces, under their own numbers.
- Pulling DisplayPort's works the same way the other round: HDMI keeps the
  screen and DisplayPort's workspaces go into a pane on the left.
- With both on, each input runs its best mode (largest, then fastest) and
  shows a workspace of its own.

## Update

```bash
omarchy plugin update chibuzoro.picture-by-picture
hyprctl reload
omarchy restart shell   # when the update changed the bar widget
```

The running shell keeps the widget it loaded: `omarchy-shell shell
reloadPlugins` did not replace it in testing, `omarchy restart shell` did.
[CHANGELOG.md](CHANGELOG.md) lists what each release changed.

## Uninstall

```bash
~/.config/omarchy/plugins/chibuzoro.picture-by-picture/bin/unsetup
omarchy plugin remove chibuzoro.picture-by-picture
```

`bin/unsetup` turns picture-by-picture off and brings the pane's windows back
to ordinary workspaces first, then removes the link, the `require` line and
the plugin's state. It keeps your settings file.

## How it works

- Turning picture-by-picture on mirrors HDMI onto DisplayPort. Hyprland then
  stops giving HDMI a screen of its own at once; switching the HDMI output off
  instead blocks Hyprland for about 3.5 seconds on the 45GX950A. The mirror
  costs nothing measurable at idle.
- Omarchy gives each monitor its own block of workspaces (DisplayPort 1-10,
  HDMI 11-20). A pane window carries the tag `pane<id>`, `<id>` being its
  workspace on HDMI. The pane's shown workspace sits on the main side's active
  workspace; the others wait on hidden special workspaces `special:pane<id>`.
- When HDMI's cable is pulled, Omarchy moves its workspaces onto DisplayPort
  and records where they came from; the plugin reads that record.
- The `lua:pane` layout tiles the two sides: one window fills a side, two sit
  side by side, more keep the first on the left and stack the rest.
- Omarchy's workspace switch (`o.workspaces.focus`) is wrapped at runtime, not
  edited, so a switch of the main side carries the pane's windows first.
- Hyprland tells its Lua config nothing about pointer motion, so the plugin
  reads the pointer every 100ms while the pane shows, and once more as a
  window opens, to tell which side it is on.
- The bar row is a small surface of its own, on the bar's layer. Its buttons
  handle their own clicks: given the bar, they would answer clicks at the
  same spot on the bar.
- The Hyprland side writes `~/.local/state/omarchy-pbp/status.json` for the
  bar widget; the rest of its state is in the same folder.

## Limits

- The plugin replaces Omarchy's default tiling layout with `lua:pane`, so
  dwindle's split-direction and resize keys do not apply.
- Omarchy's own workspace row lists only the main side's workspaces; the
  pane's are in the plugin's row.
- With picture-by-picture off, DisplayPort is placed on the left. Swap
  `main_input` and `second_input` if your monitor puts them the other way
  round.
- A workspace switch that bypasses Omarchy's (a custom bind or script of your
  own) still moves the pane's windows after it, with a brief flicker.
- The mirror's cost was measured at idle only, not under load such as video
  playing at 165Hz.

## License

MIT
