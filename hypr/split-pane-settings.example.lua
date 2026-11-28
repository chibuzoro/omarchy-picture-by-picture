-- Settings for omarchy-split-pane. The installer copies this to
-- ~/.config/hypr/split-pane-settings.lua, which updates never touch.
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

  -- Switches the second input off and on.
  toggle_key = "SUPER + CTRL + ALT + P",
}
