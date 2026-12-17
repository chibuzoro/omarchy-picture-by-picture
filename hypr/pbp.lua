-- omarchy-pbp: picture-by-picture by software, for one monitor with two
-- inputs (DisplayPort and HDMI).
--
-- Picture-by-picture off: both inputs are ordinary monitors, each on its best
-- mode, side by side (the monitor's own picture-by-picture mode shows both).
--
-- Picture-by-picture on (Super + Ctrl + Alt + P, or the second input's cable
-- pulled): the main input runs its full resolution and refresh rate, and the
-- second input's workspaces fill a pane on the side it was on, at the share
-- of the width it had. They go back to it when picture-by-picture goes off.
--
--   Super + 1..5                 the main input's workspaces 1-5
--   Super + 6..0                 the second input's workspaces 1-5, on its
--                                screen or in the pane
--   Super + Shift [+ Alt] + N    move the window there (Alt: stay put)
--   Super + Shift + Ctrl + arrow move the window across
--   Ctrl + Alt + Tab             focus the other side
--   Super + Ctrl + Alt + P       picture-by-picture on and off
--
-- Settings live in ~/.config/hypr/pbp-settings.lua (see the README).
--
-- How: a pane window carries the tag pane<id>, <id> being its workspace number
-- on the second input. The pane's shown workspace sits on the main side's
-- active one; the others wait on special:pane<id>, which are never shown. The
-- lua:pane layout tiles the two sides. State is kept in files so it outlives
-- config reloads.

local paths = require("default.hypr.paths")

local ok, user = pcall(require, "hypr.pbp-settings")
if not ok or type(user) ~= "table" then
  user = {}
end

-- The monitor this applies to, by the start of its description in
-- `hyprctl monitors`. Nothing happens without it.
local MONITOR = user.monitor or ""

-- The main input (left with both on, keys 1-5) and the second one (keys 6-0,
-- the one the toggle key switches), by the start of their connector names.
local LEFT_INPUT = user.main_input or "DP"
local PANE_INPUT = user.second_input or "HDMI"

-- How many workspace keys belong to the main input; the rest of 1-0 go to
-- the second one.
local MAIN_KEYS = math.tointeger(tonumber(user.main_keys)) or 5
if MAIN_KEYS < 1 or MAIN_KEYS > 9 then
  MAIN_KEYS = 5
end

-- The share of the screen's width the pane takes, as the monitor's own
-- picture-by-picture splits it: half, unless set otherwise.
local PANE_SHARE = tonumber(user.pane_share) or 0.5
if PANE_SHARE < 0.1 or PANE_SHARE > 0.9 then
  PANE_SHARE = 0.5
end

-- Where the pane's workspace row sits on the bar: "left" after the bar's left
-- section (the main input's workspace row and the menu button), "center"
-- after its center sections (the clock and the icons around it), "right"
-- before its right section. Wherever bar widgets are in the way, it takes the
-- nearest free place, at least ROW_GAP (in the bar's spacing units) from them.
local ROW_POSITION = ({ left = "left", center = "center", right = "right" })[user.row_position] or "center"
local ROW_GAP = tonumber(user.row_gap) or 24
if ROW_GAP < 0 or ROW_GAP > 200 then
  ROW_GAP = 24
end

local TOGGLE_KEY = user.toggle_key or "SUPER + CTRL + ALT + P"

local SLOTS = 10
-- The tiling layout this file registers, by the name Hyprland knows it as.
-- Omarchy's per-workspace layouts (Appearance > Workspace Layout, and its
-- layout key) can give a workspace another one, which overrides this default.
local LAYOUT = "pane"
local LAYOUT_NAME = "lua:" .. LAYOUT
local STATE_DIR = paths.state_home .. "/omarchy-pbp"
local STATE_FILE = STATE_DIR .. "/pane"
local STATUS_FILE = STATE_DIR .. "/status.json"

-- nil, or { host, side, share, block, shown }: the input still connected, the
-- side and share of the width the pane takes, the unplugged input's workspace
-- block (ids block*10+1 .. block*10+10) and the workspace the pane shows.
local pane = nil

-- Whether the pane, rather than the main side, has focus.
local pane_focus = false

-- Defined with the keys below; run after every monitor change.
local fold

-- Defined further down; used by the workspace switch wrapper.
local focus_in_place, first_on_main, settle_side

local function set_of(window)
  local tags = window and window.tags
  if type(tags) ~= "table" then
    return nil
  end
  for _, tag in ipairs(tags) do
    local id = tag:match("^pane(%d+)%*?$")
    if id then
      return tonumber(id)
    end
  end
  return nil
end

local function save()
  local file = io.open(STATE_FILE, "w")
  if not file then
    os.execute("mkdir -p " .. o.shell_quote(STATE_DIR))
    file = io.open(STATE_FILE, "w")
  end
  if not file then
    return
  end
  if pane then
    file:write(table.concat({ pane.host, pane.side, tostring(pane.share), tostring(pane.block), tostring(pane.shown) }, "\t"), "\n")
  end
  file:close()

  -- What the bar widget shows: whether picture-by-picture is on and why, the
  -- side the pane is on, and the key that shows its current workspace.
  local status = io.open(STATUS_FILE, "w")
  if status then
    if pane then
      local slot = pane.shown - pane.block * SLOTS
      local main_is_host = pane.host:sub(1, #LEFT_INPUT) == LEFT_INPUT
      local manual = io.open(STATE_DIR .. "/pbp", "r")
      local by_toggle = manual and (manual:read("*l") or "") ~= ""
      if manual then
        manual:close()
      end
      -- One entry per key that shows a pane workspace, as the bar's own
      -- workspace row has one per workspace: whether it holds windows.
      local occupied = {}
      for _, window in ipairs(hl.get_windows()) do
        local id = set_of(window)
        if id then
          occupied[id] = true
        end
      end
      local first, last = 1, MAIN_KEYS
      if main_is_host then
        first, last = MAIN_KEYS + 1, SLOTS
      end
      local entries = {}
      for key_slot = first, last do
        local id = pane.block * SLOTS + key_slot - first + 1
        entries[#entries + 1] = string.format('{"index":%d,"occupied":%s}', key_slot, occupied[id] and "true" or "false")
      end
      status:write(string.format('{"pbp":true,"cause":"%s","side":"%s","key":%d,"input":"%s","main":"%s","host":"%s","share":%.4f,"rowPosition":"%s","rowGap":%d,"keys":[%s]}\n',
        by_toggle and "toggle" or "unplugged", pane.side, (main_is_host and (MAIN_KEYS + slot) or slot) % 10,
        main_is_host and PANE_INPUT or LEFT_INPUT, main_is_host and LEFT_INPUT or PANE_INPUT, pane.host, pane.share,
        ROW_POSITION, ROW_GAP, table.concat(entries, ",")))
    else
      status:write(string.format('{"pbp":false,"input":"%s"}\n', PANE_INPUT))
    end
    status:close()
  end
end

local function load()
  local file = io.open(STATE_FILE, "r")
  if not file then
    return
  end
  local line = file:read("*l")
  file:close()
  local host, side, share, block, shown = (line or ""):match("^([^\t]+)\t(%a+)\t([%d.]+)\t(%d+)\t(%d+)$")
  if host then
    pane = { host = host, side = side, share = tonumber(share), block = tonumber(block), shown = tonumber(shown) }
  end
end

load()
-- A pane already on screen takes a changed setting at the next reload.
if pane then
  pane.share = PANE_SHARE
end
save()

local function ours(monitor)
  return MONITOR ~= "" and monitor ~= nil and not monitor.is_mirror and (monitor.description or ""):sub(1, #MONITOR) == MONITOR
end


local function addr(window)
  return "address:" .. window.address
end

local function tag(window, value)
  hl.dispatch(hl.dsp.window.tag({ window = addr(window), tag = value }))
end

local function move(window, workspace)
  hl.dispatch(hl.dsp.window.move({ window = addr(window), workspace = workspace, follow = false }))
end

local function park(id)
  return "special:pane" .. id
end

local function uses_pane_layout(workspace)
  return workspace ~= nil and workspace.tiled_layout == LAYOUT_NAME
end

-- The message goes to the focused workspace's layout, and any other layout
-- rejects it ("Unknown dwindle layoutmsg: refresh").
local function refresh()
  if uses_pane_layout(hl.get_active_workspace()) then
    hl.dispatch(hl.dsp.layout("refresh"))
  end
end

local function host_workspace()
  local monitor = pane and hl.get_monitor(pane.host)
  local workspace = monitor and monitor.active_workspace
  if workspace and not workspace.special then
    return workspace
  end
  return nil
end

-- Put the pane's shown workspace on the main side's active one, and park the
-- rest.
local function gather()
  local here = host_workspace()
  for _, window in ipairs(hl.get_windows()) do
    local id = set_of(window)
    if id and window.workspace then
      local target = (here and id == pane.shown) and here.name or park(id)
      if window.workspace.name ~= target then
        move(window, target)
      end
    end
  end
end

-- Modes and placement ---------------------------------------------------------

local function best_mode(monitor)
  local top = nil
  for _, mode in ipairs(type(monitor.available_modes) == "table" and monitor.available_modes or {}) do
    local area, best = mode.width * mode.height, top and top.width * top.height or -1
    if area > best or (area == best and mode.refresh_rate > top.refresh_rate) then
      top = mode
    end
  end
  return top
end

-- Each input of the monitor on its best mode, the DisplayPort one on the left.
local function apply_modes()
  local inputs = {}
  for _, monitor in ipairs(hl.get_monitors()) do
    if ours(monitor) then
      inputs[#inputs + 1] = monitor
    end
  end
  table.sort(inputs, function(a, b)
    local la, lb = a.name:sub(1, #LEFT_INPUT) == LEFT_INPUT, b.name:sub(1, #LEFT_INPUT) == LEFT_INPUT
    if la ~= lb then
      return la
    end
    return a.name < b.name
  end)

  local x = 0
  for _, monitor in ipairs(inputs) do
    local mode = best_mode(monitor)
    if mode then
      local same = monitor.width == mode.width and monitor.height == mode.height
        and math.abs(monitor.refresh_rate - mode.refresh_rate) < 0.5 and monitor.x == x and monitor.y == 0
      if not same then
        hl.monitor({
          output = monitor.name,
          mode = string.format("%dx%d@%.2f", mode.width, mode.height, mode.refresh_rate),
          position = x .. "x0",
          scale = monitor.scale,
        })
      end
      x = x + math.floor(mode.width / monitor.scale + 0.5)
    end
  end
end

-- After Omarchy's own handlers, which apply the monitor panel's saved choices
-- and move workspaces between monitors.
--
-- The timer is held until it fires: one nobody refers to can be garbage
-- collected first, and then never fires.
local pending = {}

local function later(fn, ms)
  local timer
  timer = hl.timer(function()
    pending[timer] = nil
    fn()
  end, { type = "oneshot", timeout = ms or 1500 })
  pending[timer] = true
end

-- The bar's pane row shows which pane workspaces hold windows, so its status
-- follows windows opening, closing and moving while the pane is there.
local status_due = false

local function save_soon()
  if not pane or status_due then
    return
  end
  status_due = true
  later(function()
    status_due = false
    save()
  end, 100)
end

for _, event in ipairs({ "window.open", "window.destroy", "window.move_to_workspace" }) do
  hl.on(event, save_soon)
end

-- Unplug and replug ----------------------------------------------------------

local function restore(name)
  local shown = pane and pane.shown
  local sets = {}
  for _, window in ipairs(hl.get_windows()) do
    local id = set_of(window)
    if id then
      sets[id] = sets[id] or {}
      table.insert(sets[id], window)
    end
  end

  pane = nil
  pane_focus = false
  save()

  for id, windows in pairs(sets) do
    for _, window in ipairs(windows) do
      tag(window, "-pane" .. id)
      move(window, tostring(id))
    end
    hl.dispatch(hl.dsp.workspace.move({ workspace = tostring(id), monitor = name }))
  end

  local monitor = hl.get_monitor(name)
  if monitor and shown and hl.get_workspace(shown) then
    monitor:set_workspace(tostring(shown))
  end
  refresh()
end

-- Workspaces Omarchy merged into another block while their input was
-- unplugged, as { current id = original id }, for those from `block`.
local MERGED_FILE = paths.state_home .. "/omarchy/monitors/workspaces-merged"

local function merged_from(block)
  local found = {}
  local file = io.open(MERGED_FILE, "r")
  if not file then
    return found
  end
  for line in file:lines() do
    local current, original = line:match("^(%d+)\t(%d+)\t")
    if current and (block == nil or math.floor((tonumber(original) - 1) / SLOTS) == block) then
      found[tonumber(current)] = tonumber(original)
    end
  end
  file:close()
  return found
end

-- Each monitor's recent active regular workspaces, newest first. Hyprland can
-- switch the remaining input onto the unplugged one's workspace before it
-- reports the unplug, so the one before that has to be at hand.
local history = {}

local remember_on

local function remember(workspace)
  if workspace and workspace.monitor then
    remember_on(workspace.monitor.name, workspace)
  end
end

local function block_of(id)
  return math.floor((id - 1) / SLOTS)
end

-- The latest workspace a monitor showed, from its own block unless none.
local function last_shown(name, block)
  for _, id in ipairs(history[name] or {}) do
    if block == nil or block_of(id) == block then
      return id
    end
  end
  return nil
end

-- An input's own block of workspace numbers, as Omarchy numbers them.
local function own_block(monitor)
  local ok, first = pcall(function() return o.workspaces.workspace_id(monitor, 1) end)
  return ok and type(first) == "number" and block_of(first) or nil
end

-- With both inputs on, each shows a workspace of its own. When an input comes
-- back while one of its workspaces sits on the other, Omarchy moves that
-- workspace home but can leave the input showing an empty one numbered from
-- the other input's block; and a workspace can land on the wrong input.
local function fix_views()
  local inputs = {}
  for _, monitor in ipairs(hl.get_monitors()) do
    if ours(monitor) then
      inputs[#inputs + 1] = monitor
    end
  end
  if #inputs < 2 then
    return
  end

  local owner = {}
  for _, monitor in ipairs(inputs) do
    local block = own_block(monitor)
    if block then
      owner[block] = monitor.name
    end
  end

  -- Workspaces with windows on the wrong input go back to their own.
  for _, workspace in ipairs(hl.get_workspaces()) do
    if not workspace.special and (workspace.id or 0) > 0 and (workspace.windows or 0) > 0
      and workspace.monitor and ours(workspace.monitor) then
      local home = owner[block_of(workspace.id)]
      if home and home ~= workspace.monitor.name then
        hl.dispatch(hl.dsp.workspace.move({ workspace = tostring(workspace.id), monitor = home }))
      end
    end
  end

  local focused = hl.get_active_window()
  local switched = false

  for _, input in ipairs(inputs) do
    local monitor = hl.get_monitor(input.name)
    local block = monitor and own_block(monitor)
    local active = monitor and monitor.active_workspace
    if block and active and not active.special and block_of(active.id) ~= block then
      -- The one it showed last, else its lowest with windows, else its first.
      local pick = last_shown(monitor.name, block)
      if pick and not hl.get_workspace(pick) then
        pick = nil
      end
      if not pick then
        for _, workspace in ipairs(hl.get_workspaces()) do
          if not workspace.special and (workspace.id or 0) > 0 and (workspace.windows or 0) > 0
            and workspace.monitor and workspace.monitor.name == monitor.name and block_of(workspace.id) == block
            and (not pick or workspace.id < pick) then
            pick = workspace.id
          end
        end
      end
      o.workspaces.focus(pick and (pick - block * SLOTS) or 1, monitor.name)()
      switched = true
    end
  end

  -- Going to a workspace focuses its monitor; give focus back.
  if switched and focused and hl.get_window("address:" .. focused.address) then
    hl.dispatch(hl.dsp.focus({ window = "address:" .. focused.address }))
  end
end

function remember_on(name, workspace)
  if workspace and not workspace.special and (workspace.id or 0) > 0 then
    local list = history[name] or {}
    if list[1] ~= workspace.id then
      table.insert(list, 1, workspace.id)
      list[6] = nil
    end
    history[name] = list
  end
end

for _, monitor in ipairs(hl.get_monitors()) do
  remember_on(monitor.name, monitor.active_workspace)
end

hl.on("workspace.active", remember)

hl.on("monitor.removed", function(gone)
  if pane or not ours(gone) then
    return
  end

  local host = nil
  for _, monitor in ipairs(hl.get_monitors()) do
    if monitor.name ~= gone.name and ours(monitor) then
      host = monitor
    end
  end
  if not host then
    return
  end

  -- Which workspace the unplugged input showed. By now Hyprland has already
  -- moved its workspaces, so this comes from what was last seen on it. Omarchy
  -- merges those workspaces into the host's block and records where each came
  -- from, which is read below once it has.
  -- The unplugged input's own block of workspace numbers, as Omarchy numbers
  -- them, rather than whatever it last showed: after a reload Hyprland can
  -- leave an input showing a number from another block.
  local ok, first = pcall(function() return o.workspaces.workspace_id(gone, 1) end)
  local block = ok and type(first) == "number" and block_of(first) or nil
  local shown = last_shown(gone.name, block)
  if not block and shown then
    block = block_of(shown)
  end

  -- What the remaining input showed, to go back to after the merge, which
  -- can switch it to the unplugged input's workspace.
  local host_list = history[host.name] or {}
  local host_was = nil
  for _, id in ipairs(host_list) do
    if block == nil or block_of(id) ~= block then
      host_was = id
      break
    end
  end

  pane = {
    host = host.name,
    side = gone.x > host.x and "right" or "left",
    share = PANE_SHARE,
    block = block or 1,
    shown = shown or (block or 1) * SLOTS + 1,
  }
  pane_focus = false
  save()

  -- Hyprland's own move, Omarchy's merge and the unplug event arrive in an
  -- order and with delays that vary, so settle more than once; each pass only
  -- does what is still undone.
  -- Without a record of what it showed, the remaining input's lowest own
  -- workspace, or its first.
  local function own_workspace(monitor, merged)
    local best = nil
    for _, workspace in ipairs(hl.get_workspaces()) do
      if not workspace.special and (workspace.id or 0) > 0 and workspace.monitor
        and workspace.monitor.name == monitor.name and not merged[workspace.id]
        and block_of(workspace.id) ~= pane.block and (not best or workspace.id < best) then
        best = workspace.id
      end
    end
    return best or o.workspaces.workspace_id(monitor, 1)
  end

  local function settle()
    if not pane or pane.host ~= host.name then
      return
    end
    local merged = merged_from(pane.block)
    if next(merged) == nil then
      -- Still nothing from the recorded block: take the block of whatever
      -- Omarchy merged from outside the remaining input's own.
      local ok_host, host_first = pcall(function() return o.workspaces.workspace_id(host, 1) end)
      local host_block = ok_host and type(host_first) == "number" and block_of(host_first) or nil
      for _, original in pairs(merged_from(nil)) do
        if block_of(original) ~= host_block then
          pane.block = block_of(original)
          break
        end
      end
      merged = merged_from(pane.block)
      if block_of(pane.shown) ~= pane.block then
        local lowest = nil
        for _, original in pairs(merged) do
          lowest = math.min(lowest or original, original)
        end
        pane.shown = lowest or pane.block * SLOTS + 1
      end
      save()
    end
    for current, original in pairs(merged) do
      for _, window in ipairs(hl.get_workspace_windows(tostring(current))) do
        if not set_of(window) then
          tag(window, "+pane" .. original)
        end
      end
    end
    apply_modes()
    -- Back to what the remaining input showed, if the merge put it on one of
    -- the unplugged input's workspaces.
    local monitor = hl.get_monitor(pane.host)
    local now = monitor and monitor.active_workspace
    if now and (merged[now.id] or block_of(now.id) == pane.block) then
      monitor:set_workspace(tostring(host_was or own_workspace(monitor, merged)))
    end
    gather()
    fold()
    refresh()
  end

  later(function()
    settle()
    later(function()
      settle()
      later(settle, 1500)
    end, 1200)
  end, 300)
end)

hl.on("monitor.added", function(monitor)
  local name = monitor and monitor.name
  later(function()
    local arrived = name and hl.get_monitor(name)
    if arrived then
      remember_on(arrived.name, arrived.active_workspace)
    end
    local added = name and hl.get_monitor(name)
    if pane and ours(added) and added.name ~= pane.host then
      restore(added.name)
    end
    apply_modes()
    if pane then
      gather()
    end
    fold()
    fix_views()
    refresh()
  end)
end)

-- A reload re-reads the pane, and catches an input that came back unnoticed.
later(function()
  if pane then
    for _, monitor in ipairs(hl.get_monitors()) do
      if ours(monitor) and monitor.name ~= pane.host then
        restore(monitor.name)
        break
      end
    end
  end
  apply_modes()
  fold()
  fix_views()
  -- Windows and their tags can't be read while the config loads, so the bar's
  -- status is written again once it has.
  save()
end, 500)

-- Layout ----------------------------------------------------------------------

-- Within one side: one window fills it, two sit side by side, more keep the
-- first on the left and stack the rest on the right.
local function tile(ctx, targets, area)
  local n = #targets
  if n == 0 then
    return
  end
  if n == 1 then
    targets[1]:place(area)
    return
  end
  targets[1]:place(ctx:split(area, "left", 0.5))
  local stack = ctx:split(area, "right", 0.5)
  local rows = n - 1
  for i = 2, n do
    local h = stack.h / rows
    targets[i]:place({ x = stack.x, y = stack.y + (i - 2) * h, w = stack.w, h = h })
  end
end

local opposite = { left = "right", right = "left" }

hl.layout.register(LAYOUT, {
  recalculate = function(ctx)
    local main, side = {}, {}
    local split = false
    for _, target in ipairs(ctx.targets) do
      local window = target.window
      if pane and window and window.monitor and window.monitor.name == pane.host then
        split = true
      end
      if pane and set_of(window) then
        table.insert(side, target)
      else
        table.insert(main, target)
      end
    end

    if not split then
      tile(ctx, ctx.targets, ctx.area)
      return
    end

    tile(ctx, main, ctx:split(ctx.area, opposite[pane.side], 1 - pane.share))
    tile(ctx, side, ctx:split(ctx.area, pane.side, pane.share))
  end,

  -- "refresh" only exists to make Hyprland re-run recalculate.
  layout_msg = function(_, msg)
    return msg == "refresh" or ("pane: unknown message " .. msg)
  end,
})

hl.config({ general = { layout = LAYOUT_NAME } })

-- Focus and keys --------------------------------------------------------------

-- The pane's windows sit on the main side's active workspace, so a switch
-- there takes them along: moved after the switch, the pane shows the bare
-- background for a few frames and its windows fade back in. Omarchy's
-- workspace keys, its bar's workspace numbers and their scrolling all switch
-- through o.workspaces.focus, so it carries the pane's windows to the target
-- first, and the pane is already there when the workspace shows. Any other
-- way of switching is still caught by gather() afterwards.
local function carry_to(id)
  local target = tostring(id)
  for _, window in ipairs(hl.get_windows()) do
    if set_of(window) == pane.shown and window.workspace and window.workspace.name ~= target then
      move(window, target)
    end
  end
end

do
  local omarchy_focus = o.workspaces.focus
  o.workspaces.focus = function(slot, monitor_name)
    local action = omarchy_focus(slot, monitor_name)
    local function carried(...)
      local monitor = monitor_name and hl.get_monitor(monitor_name) or hl.get_active_monitor()
      if not (pane and monitor and monitor.name == pane.host) then
        return action(...)
      end
      carry_to(o.workspaces.workspace_id(monitor, slot))

      -- Hyprland moves the pointer to the window last focused on a workspace
      -- it switches to, and the pane's windows are on that workspace too, so
      -- it would land in the pane. Where the pointer goes is the caller's to
      -- say (the workspace keys move it as Omarchy's do between monitors), so
      -- the switch itself leaves it alone.
      local no_warps = hl.get_config("cursor.no_warps")
      hl.config({ cursor = { no_warps = true } })
      local result = action(...)
      hl.config({ cursor = { no_warps = no_warps == true } })

      -- A switch of the main side's workspace focuses the main side, as a
      -- switch on a monitor focuses that monitor: its window, not the pane's.
      settle_side(false)
      local focused = hl.get_active_window()
      if focused and set_of(focused) then
        local window = first_on_main and first_on_main()
        if window then
          focus_in_place(window)
        end
      end
      return result
    end
    -- The keybindings menu replays a bind through the expression it stands for.
    if o.bind_expressions then
      o.bind_expressions[carried] = o.bind_expressions[action]
    end
    return carried
  end
end

hl.on("workspace.active", function(workspace)
  if pane and workspace and not workspace.special and workspace.monitor and workspace.monitor.name == pane.host then
    gather()
  end
end)

-- The window last focused on each side, by address, as Hyprland keeps the
-- last focused window of each monitor.
local last_focused = { main = nil, pane = nil }

-- Which side has focus follows the focused window, except just after one of
-- this module's switches. A switch to an empty workspace leaves no window to
-- focus on that side, and on one monitor Hyprland then focuses a window on the
-- other side rather than none; the side switched to still counts as focused,
-- as an empty monitor does.
local settling = false

function settle_side(in_pane)
  pane_focus = in_pane
  settling = true
  later(function()
    settling = false
  end, 250)
end

-- Whether a side has any window on screen, floating or tiled.
local function side_has_windows(in_pane)
  local here = host_workspace()
  if not here then
    return false
  end
  for _, window in ipairs(hl.get_workspace_windows(here.name)) do
    if (set_of(window) ~= nil) == in_pane then
      return true
    end
  end
  return false
end

hl.on("window.active", function(window)
  if pane and window then
    local in_pane = set_of(window) ~= nil
    -- With the focused side empty, Hyprland still focuses a window, the other
    -- side's: after a menu or launcher closes, or the side's last window does.
    -- On two monitors the empty one keeps focus, so the side does too; moving
    -- the pointer over the other side is what hands focus over.
    local fallback = in_pane ~= pane_focus and not side_has_windows(pane_focus)
    if not settling and not fallback then
      pane_focus = in_pane
    end
    last_focused[in_pane and "pane" or "main"] = window.address
  end
end)

-- The pane's place on the host monitor, in layout coordinates.
local function pane_area()
  local monitor = pane and hl.get_monitor(pane.host)
  if not monitor then
    return nil
  end
  local width = monitor.width / monitor.scale
  local pane_width = width * pane.share
  local pane_left = pane.side == "right" and (width - pane_width) or 0
  return monitor, pane_left, pane_width, width
end

-- With focus following the mouse, moving the pointer onto a monitor focuses
-- it, empty or not; here, moving it onto a side focuses that side. Hyprland
-- tells Lua nothing about pointer motion, so the pointer is read every 100ms
-- while the pane shows, and once more before a window opens.
local last_pointer = nil

local function follow_pointer()
  if not pane or settling then
    return
  end
  local at = hl.get_cursor_pos()
  if not at then
    return
  end
  local x, y = math.floor(at.x), math.floor(at.y)
  local moved = last_pointer ~= nil and (last_pointer.x ~= x or last_pointer.y ~= y)
  last_pointer = { x = x, y = y }
  if not moved or tonumber(hl.get_config("input.follow_mouse")) == 0 then
    return
  end
  local monitor, pane_left, pane_width = pane_area()
  local under = hl.get_monitor_at_cursor()
  if not monitor or not under or under.name ~= monitor.name then
    return
  end
  local left = monitor.x + pane_left
  pane_focus = x >= left and x < left + pane_width
end

local pointer_timer = hl.timer(follow_pointer, { type = "repeat", timeout = 100 })

-- A window opening while the pane has focus opens in the pane. Tagged before
-- it takes focus, so focusing it keeps the pane focused.
hl.on("window.open_early", function(window)
  follow_pointer()
  if pane and pane_focus and window and not set_of(window) then
    tag(window, "+pane" .. pane.shown)
  end
end)

hl.on("window.open", function(window)
  if pane and window and set_of(window) then
    refresh()
  end
end)

-- The first tiled window of a side on the main side's active workspace.
local function first_on(in_pane)
  local here = host_workspace()
  if not here then
    return nil
  end
  for _, window in ipairs(hl.get_workspace_windows(here.name)) do
    if not window.floating and (set_of(window) ~= nil) == in_pane then
      return window
    end
  end
  return nil
end

-- Focus a pane window without moving the pointer. Hyprland puts the pointer
-- in the middle of a window focused by a dispatcher, which a workspace switch
-- from the bar or a key does not do on the main side; with the pointer on the
-- bar's pane row, it would jump into the window on every switch.
function focus_in_place(window)
  local no_warps = hl.get_config("cursor.no_warps")
  hl.config({ cursor = { no_warps = true } })
  hl.dispatch(hl.dsp.focus({ window = addr(window) }))
  hl.config({ cursor = { no_warps = no_warps == true } })
end

-- Where focusing another monitor puts the pointer: the middle of the window
-- last focused on it, if that is on screen, else the middle of the monitor.
-- Here a side stands for a monitor.
local function center_of(window)
  local at, size = window.at, window.size
  local x, y = at.x or at[1], at.y or at[2]
  local w, h = size.x or size[1], size.y or size[2]
  return math.floor(x + w / 2), math.floor(y + h / 2)
end

local function pointer_to_side(in_pane)
  local here = host_workspace()
  local monitor, pane_left, pane_width, width = pane_area()
  if not here or not monitor then
    return
  end

  local target = nil
  local remembered = last_focused[in_pane and "pane" or "main"]
  local window = remembered and hl.get_window("address:" .. remembered)
  if window and window.workspace and window.workspace.name == here.name and not window.floating
    and (set_of(window) ~= nil) == in_pane then
    target = window
  end
  target = target or first_on(in_pane)

  local x, y
  if target then
    x, y = center_of(target)
  else
    local height = monitor.height / monitor.scale
    if in_pane then
      x = monitor.x + pane_left + pane_width / 2
    else
      local main_left = pane.side == "right" and 0 or pane_width
      x = monitor.x + main_left + (width - pane_width) / 2
    end
    y = monitor.y + height / 2
  end
  hl.dispatch(hl.dsp.cursor.move({ x = math.floor(x), y = math.floor(y) }))
end

function first_on_main()
  return first_on(false)
end

local function show(id)
  pane.shown = id
  save()
  gather()
  refresh()
  settle_side(true)
  local window = first_on(true)
  if window then
    focus_in_place(window)
  end
end

local function send(window, id)
  local old = set_of(window)
  if old then
    tag(window, "-pane" .. old)
  end
  tag(window, "+pane" .. id)
  if id ~= pane.shown then
    move(window, park(id))
  elseif window.workspace and host_workspace() and window.workspace.name ~= host_workspace().name then
    move(window, host_workspace().name)
  end
  refresh()
  save_soon()
end

local function other_side(direction)
  return function()
    if not pane then
      hl.dispatch(hl.dsp.focus({ monitor = direction }))
      return
    end
    settle_side(not pane_focus)
    local window = first_on(pane_focus)
    if window then
      hl.dispatch(hl.dsp.focus({ window = addr(window) }))
    else
      -- Nothing to focus there; the pointer still goes, as it goes to an
      -- empty monitor.
      pointer_to_side(pane_focus)
    end
  end
end

-- Every key action, also reachable from a shell:
--   hyprctl dispatch 'pbp_keys.workspace[3]'
local keys = { workspace = {}, click = {}, move = {}, across = {} }
_G.pbp_keys = keys

keys.other = other_side("+1")
-- Each key this module adds or changes says so in the keybindings menu
-- (Super + K), so searching "picture-by-picture" there lists them all.
o.rebind("CTRL + ALT + TAB", "Focus on next monitor, or the other side in picture-by-picture", keys.other)
o.rebind("CTRL + ALT + SHIFT + TAB", "Focus on previous monitor, or the other side in picture-by-picture", other_side("-1"))

-- Super + 1..5 are DisplayPort's workspaces 1-5 and Super + 6..0 are HDMI's
-- 1-5, wherever each input's workspaces are: on its own screen, or in the pane
-- while it is off. Omarchy numbers each monitor's workspaces in a block of its
-- own (DP 1-10, HDMI 11-20) and the bar labels them 1-10 per screen, so HDMI's
-- workspace on Super + 6 is the one its bar calls 1.
local function input_monitor(prefix)
  for _, monitor in ipairs(hl.get_monitors()) do
    if ours(monitor) and monitor.name:sub(1, #prefix) == prefix then
      return monitor
    end
  end
  return nil
end

local function key_target(key_slot)
  if key_slot <= MAIN_KEYS then
    return LEFT_INPUT, key_slot
  end
  return PANE_INPUT, key_slot - MAIN_KEYS
end

-- Move a window onto a monitor's workspace slot, creating it there if need be.
local function move_to(window, monitor, slot, follow)
  local old = set_of(window)
  if old then
    tag(window, "-pane" .. old)
  end
  local id = o.workspaces.workspace_id(monitor, slot)
  hl.dispatch(hl.dsp.window.move({ window = addr(window), workspace = tostring(id), follow = follow }))
  local workspace = hl.get_workspace(id)
  if workspace and workspace.monitor and workspace.monitor.name ~= monitor.name then
    hl.dispatch(hl.dsp.workspace.move({ workspace = tostring(id), monitor = monitor.name }))
  end
  refresh()
end

for key_slot = 1, SLOTS do
  local key = "code:" .. tostring(key_slot + 9)
  local prefix, slot = key_target(key_slot)
  local focus, carry, drop = o.workspaces.focus(key_slot), o.workspaces.move_window(key_slot), o.workspaces.move_window(key_slot, false)

  -- As Omarchy's workspace keys do between monitors: a switch on the side
  -- that has focus leaves the pointer where it is; a switch on the other side
  -- first moves it there, to the window last focused on that side.
  keys.workspace[key_slot] = function()
    local monitor = input_monitor(prefix)
    if pane and monitor and monitor.name == pane.host then
      if pane_focus then
        pointer_to_side(false)
      end
      o.workspaces.focus(slot, monitor.name)()
    elseif monitor then
      o.workspaces.focus(slot, monitor.name)()
    elseif pane then
      if not pane_focus then
        pointer_to_side(true)
      end
      show(pane.block * SLOTS + slot)
    else
      focus()
    end
  end

  -- A click on the pane's workspace numbers on the bar: the pointer is on
  -- that side's bar already, so it stays put, as a click on a monitor's own
  -- workspace numbers leaves it.
  keys.click[key_slot] = function()
    if pane and not input_monitor(prefix) then
      show(pane.block * SLOTS + slot)
    else
      keys.workspace[key_slot]()
    end
  end

  local function mover(follow, fallback)
    return function()
      local window = hl.get_active_window()
      local monitor = input_monitor(prefix)
      if not window then
        return
      end
      if monitor then
        move_to(window, monitor, slot, follow)
      elseif pane then
        send(window, pane.block * SLOTS + slot)
        if follow then
          show(pane.block * SLOTS + slot)
        end
      else
        fallback()
      end
    end
  end

  -- Omarchy's keys reach the focused monitor's workspace; these reach one
  -- input's, wherever it shows.
  local label = (prefix .. " workspace " .. slot)
    .. (key_slot <= MAIN_KEYS and " (picture-by-picture: main side)" or " (picture-by-picture: pane)")
  keys.move[key_slot] = mover(true, carry)
  o.rebind("SUPER + " .. key, "Switch to " .. label, keys.workspace[key_slot])
  o.rebind("SUPER + SHIFT + " .. key, "Move window to " .. label, keys.move[key_slot])
  o.rebind("SUPER + SHIFT + ALT + " .. key, "Move window silently to " .. label, mover(false, drop))
end

-- DisplayPort's workspaces 6-10 have no key of their own any more, so their
-- windows go to HDMI's 1-5: on its screen, or into the pane while it is off.
function fold()
  local dp = input_monitor(LEFT_INPUT)
  if not dp then
    return
  end
  local hdmi = input_monitor(PANE_INPUT)
  for slot = MAIN_KEYS + 1, SLOTS do
    local id = o.workspaces.workspace_id(dp, slot)
    for _, window in ipairs(hl.get_workspace_windows(tostring(id))) do
      if not set_of(window) then
        if hdmi then
          move_to(window, hdmi, slot - MAIN_KEYS, false)
        elseif pane and pane.host == dp.name then
          send(window, pane.block * SLOTS + slot - MAIN_KEYS)
        end
      end
    end
  end
end

for _, direction in ipairs({ "l", "r" }) do
  local fallback = o.workspaces.move_window_to_monitor(direction)
  local name = direction == "l" and "LEFT" or "RIGHT"
  keys.across[direction] = function()
    local window = hl.get_active_window()
    if not pane or not window or window.floating then
      fallback()
      return
    end
    local toward_pane = (direction == "r") == (pane.side == "right")
    if toward_pane and not set_of(window) then
      send(window, pane.shown)
      pane_focus = true
    elseif not toward_pane and set_of(window) then
      tag(window, "-pane" .. set_of(window))
      refresh()
      save_soon()
      pane_focus = false
    else
      fallback()
    end
  end
  o.rebind("SUPER + SHIFT + CTRL + " .. name, "Move window to " .. (direction == "l" and "left" or "right")
    .. " monitor, or across the picture-by-picture split", keys.across[direction])
end

-- Picture-by-picture by software ------------------------------------------
--
-- Turning it on mirrors the second input onto the main one. Hyprland then
-- stops giving the second input a screen of its own straight away, where
-- switching the output off blocks Hyprland for about 3.5 seconds (measured on
-- an LG 45GX950A over HDMI), and its workspaces become the pane. Turning it
-- off ends the mirror and returns them. Mirroring raises no monitor events, so
-- both directions do their own moving. Kept in a file so a config reload
-- keeps it on.

local ON_FILE = STATE_DIR .. "/pbp"

-- The mirrored input and the input it mirrors, or nil.
local function read_on()
  local file = io.open(ON_FILE, "r")
  if not file then
    return nil
  end
  local line = file:read("*l") or ""
  file:close()
  return line:match("^([^\t]+)\t([^\t]+)$")
end

local function write_on(name, host)
  local file = io.open(ON_FILE, "w")
  if not file then
    os.execute("mkdir -p " .. o.shell_quote(STATE_DIR))
    file = io.open(ON_FILE, "w")
  end
  if file then
    file:write(name and (name .. "\t" .. host) or "")
    file:close()
  end
end

do
  local name, host = read_on()
  if name then
    hl.monitor({ output = name, mirror = host })
  end
end

-- Windows don't outlive a session, so a pane's windows are gone at login. A
-- pane turned on with the toggle key is kept all the same, as the mirror above
-- is, and the session opens with it, empty. Any other pane is dropped: one from
-- an unplugged input is found again from the monitors.
hl.on("hyprland.start", function()
  local _, host = read_on()
  if not (pane and host and pane.host == host and hl.get_monitor(host)) then
    pane = nil
  end
  save()
end)

-- A workspace number for `id` in `block`: itself when it belongs there, or the
-- first number of the block no pane window uses yet.
local function in_block(id, block, taken)
  if block_of(id) == block then
    return id
  end
  for slot = 1, SLOTS do
    local candidate = block * SLOTS + slot
    if not taken[candidate] and not hl.get_workspace(candidate) then
      return candidate
    end
  end
  return id
end

local function pbp_on()
  if pane then
    return
  end
  local second, host = nil, nil
  for _, monitor in ipairs(hl.get_monitors()) do
    if ours(monitor) then
      if monitor.name:sub(1, #PANE_INPUT) == PANE_INPUT then
        second = monitor
      else
        host = monitor
      end
    end
  end
  if not second or not host then
    return
  end

  local active = second.active_workspace
  local block = own_block(second) or (active and block_of(active.id)) or 1
  local host_active = host.active_workspace
  local host_was = host_active and not host_active.special and host_active.id or nil
  if host_was and not uses_pane_layout(host_active) then
    hl.exec_cmd(string.format(
      "omarchy-notification-send 'Picture-by-picture' 'Workspace %d has its own layout, so the pane cannot split it. Press Super + L until the layout is picture-by-picture.'",
      host_was))
  end

  -- Tag the second input's windows with their workspace before Hyprland moves
  -- the workspaces onto the main input.
  local taken = {}
  local shown = nil
  for _, workspace in ipairs(hl.get_workspaces()) do
    if not workspace.special and (workspace.id or 0) > 0 and workspace.monitor and workspace.monitor.name == second.name then
      local id = in_block(workspace.id, block, taken)
      taken[id] = true
      if active and workspace.id == active.id then
        shown = id
      end
      for _, window in ipairs(hl.get_workspace_windows(workspace.name)) do
        if not set_of(window) then
          tag(window, "+pane" .. id)
        end
      end
    end
  end

  pane = {
    host = host.name,
    side = second.x > host.x and "right" or "left",
    share = PANE_SHARE,
    block = block,
    shown = shown or last_shown(second.name, block) or block * SLOTS + 1,
  }
  pane_focus = false
  write_on(second.name, host.name)
  save()

  hl.monitor({ output = second.name, mirror = host.name })

  local function settle()
    local monitor = pane and hl.get_monitor(pane.host)
    local now = monitor and monitor.active_workspace
    if host_was and now and now.id ~= host_was and hl.get_workspace(host_was) then
      monitor:set_workspace(tostring(host_was))
    end
    gather()
    refresh()
  end
  settle()
  later(settle, 300)
end

local function pbp_off()
  local name, host = read_on()
  if not name then
    return
  end
  write_on(nil)
  local main = hl.get_monitor(host)
  local scale = main and main.scale or 1

  -- Straight onto its best mode and place: a second mode change a moment
  -- later stalls Hyprland again.
  local mode, position = "preferred", "auto"
  for _, monitor in ipairs(hl.get_monitors({ all = true })) do
    if monitor.name == name then
      local best = best_mode(monitor)
      if best then
        mode = string.format("%dx%d@%.2f", best.width, best.height, best.refresh_rate)
      end
    end
  end
  if main then
    local main_width = math.floor(main.width / main.scale + 0.5)
    local main_left = main.name:sub(1, #LEFT_INPUT) == LEFT_INPUT
    if main_left then
      position = (main.x + main_width) .. "x0"
    end
  end
  hl.monitor({ output = name, mode = mode, position = position, scale = scale, mirror = "" })
  later(function()
    if hl.get_monitor(name) then
      restore(name)
    end
    apply_modes()
    fix_views()
    refresh()
  end, 300)
end

keys.toggle = function()
  if read_on() then
    pbp_off()
  else
    pbp_on()
  end
end

o.bind(TOGGLE_KEY, "Toggle picture-by-picture (" .. PANE_INPUT .. "'s workspaces in a pane beside " .. LEFT_INPUT .. ")", keys.toggle)

-- Omarchy's workspace layout keys, rebound the way ~/.config/hypr/bindings.lua
-- documents, so their cycle comes back to the pane layout: Omarchy's own cycles
-- dwindle, floating and scrolling only (bin/pbp-layout-cycle).
local LAYOUT_CYCLE = "'" .. paths.config_home .. "/omarchy/plugins/chibuzoro.picture-by-picture/bin/pbp-layout-cycle'"
for _, binding in ipairs({
  { "SUPER + L", "Cycle workspace layout", "" },
  { "SUPER + ALT + L", "Cycle workspace layout back", " back" },
  { "XF86Display", "Cycle workspace layout", "" },
}) do
  hl.unbind(binding[1])
  o.bind(binding[1], binding[2], LAYOUT_CYCLE .. binding[3])
end

-- Reachable from a shell too: hyprctl repl 'pbp_state()'
_G.pbp_state = function()
  if not pane then
    return "no pane"
  end
  return string.format("host=%s side=%s share=%.3f block=%d shown=%d focus=%s", pane.host, pane.side, pane.share, pane.block, pane.shown, tostring(pane_focus))
end
