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

  -- Turns picture-by-picture on and off.
  toggle_key = "SUPER + CTRL + ALT + P",
}
