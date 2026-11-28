-- Settings for omarchy-pbp. bin/setup copies this to
-- ~/.config/hypr/pbp-settings.lua, which updates never touch.
return {
  -- The monitor, by the start of its description in `hyprctl monitors`.
  -- Required: nothing happens while it is empty.
  monitor = "",

  -- The main input (left side, Super + 1..5) and the second input
  -- (Super + 6..0, switched by the toggle key), by connector name prefix.
  main_input = "DP",
  second_input = "HDMI",

  -- How many of Super + 1..0 belong to the main input.
  main_keys = 5,

  -- The share of the screen's width the pane takes (0.1 to 0.9). Half, as
  -- the monitor's own picture-by-picture splits it.
  pane_share = 0.5,

  -- Where the pane's workspace row sits on the bar: "left" (right after the
  -- main input's workspace row and the menu button), "center" (after the
  -- clock and the icons around it) or "right" (before the right-hand icons).
  -- It keeps clear of the bar's own widgets wherever they are, by at least
  -- row_gap (in the bar's spacing units).
  row_position = "center",
  row_gap = 24,

  -- Turns picture-by-picture on and off.
  toggle_key = "SUPER + CTRL + ALT + P",
}
