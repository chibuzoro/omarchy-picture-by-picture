# Changelog

## 3.8.1

- A window opened on an empty side opens there, not on the other side. Before,
  after a menu or launcher closed (or the side's last window did), Hyprland
  focused the other side's window and the plugin took that side as focused.
- Moving the pointer onto a side focuses it, as moving onto a monitor does.
- Ctrl + Alt + Tab onto an empty side moves the pointer there.

## 3.8.0

- Every key the plugin adds or changes says so in Omarchy's keybindings menu
  (Super + K): search it for "picture". The descriptions name the input
  (DP, HDMI) and what changes in picture-by-picture.
- `main_keys` out of range falls back to 5.
- README rewritten: settings and how to change them, the bar row, focus and
  the pointer, switching, unplugging.

## 3.7.0

- `row_position` places the pane's workspace row by the bar's groups of
  widgets: `"left"` after DisplayPort's workspace row and the menu button,
  `"center"` after the clock and the icons around it, `"right"` before the
  right-hand icons. It reads the bar's layout, so it follows widgets moved
  between sections.

## 3.6.0

- New settings `row_position` and `row_gap` (default 24, was 8): where the
  pane's row goes and how far it keeps from the bar's own widgets. It is
  placed again every second while it shows, as those widgets change.

## 3.5.1

- The pane's row no longer covers the clock and the icons around it.

## 3.5.0

- The pane is half the screen by default, as the monitor's own
  picture-by-picture splits it; new setting `pane_share`.

## 3.4.0

- The two sides take focus and the pointer as two monitors do in Omarchy: a
  workspace key for the other side moves the pointer there, one for the same
  side leaves it, clicks on the bar leave it.

## 3.3.3

- Clicking the pane's workspace numbers no longer moves the pointer into the
  pane's window.

## 3.3.2

- The pane no longer flickers when the main side switches workspace.

## 3.3.1

- Clicking the main side's workspace numbers no longer switches the pane.

## 3.3.0

- The Omarchy menu button follows the pane's workspace row.

## 3.2.0

- The pane's workspace row sits on the bar where the pane starts.

## 3.1.0

- The pane's workspaces show on the bar, the way Omarchy's workspace row
  shows a monitor's.

## 3.0.0

- Plugin id renamed to `chibuzoro.picture-by-picture`.

## 2.0.0

- Renamed to picture-by-picture (`omarchy-pbp`), with the module and settings
  renamed to `pbp.lua` and `pbp-settings.lua`.
- Turning it on and off no longer freezes the screen: the second input is
  mirrored instead of switched off.

## 1.0.2

- Each input stays on its own workspaces when one comes back.

## 1.0.1

- The unplugged input's workspaces are found by its own block of numbers.

## 1.0.0

- First release, as `chibuzoro.split-pane`.
