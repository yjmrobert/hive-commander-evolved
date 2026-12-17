local util = require("script/script_util")
local tool_names = names.unit_tools

local function is_unit_type(entity)
  if not (entity and entity.valid) then return false end
  local t = entity.type
  return t == "unit" or t == "spider-unit"
end

local script_data =
{
  button_actions = {},
  groups = {},
  selected_units = {},
  open_frames = {},
  units = {},
  indicators = {},
  unit_unselectable = {},
  debug = false,
  marked_for_refresh = {},
  last_selection_tick = {},
  last_right_click_position = nil,
  target_indicators = {},
  attack_register = {},
  last_location = {},
  clear_on_stack_change = {},
  unit_groups = {},
}

local empty_position = {0,0}

local next_command_type =
{
  move = 1, patrol = 2, scout = 3, idle = 4, attack = 5, follow = 6, hold_position = 7
}

local script_events = {on_unit_spawned = script.generate_event_name()}

local insert = table.insert

local distance = function(position_1, position_2)
  local d_x = position_2.x - position_1.x
  local d_y = position_2.y - position_1.y
  return ((d_x * d_x) + (d_y * d_y)) ^ 0.5
end

local delim = "."
local concat = table.concat
local get_unit_number = function(entity)
  return entity.unit_number or concat{entity.surface.index, delim, entity.position.x, delim, entity.position.y}
end

local function is_hive_player(player)
  return player and player.valid and player.force and player.force.name == "hivemind"
end

local add_unit_indicators
local remove_target_indicator

local set_command = function(unit_data, command)
  remove_target_indicator(unit_data)
  local unit = unit_data.entity
  if not unit.valid then return end
  unit_data.command = command
  unit_data.destination = command.destination
  unit_data.distraction = command.distraction
  unit_data.destination_entity = command.destination_entity
  unit_data.target = command.target
  local speed_mult = 1
  local upgrades = package.loaded["script.unit_upgrades"]
  if upgrades then speed_mult = upgrades.speed_multiplier(unit.surface) end
  if unit.type == "unit" then
    local base_speed = command.speed or unit.prototype.speed
    if base_speed then
      unit.speed = base_speed * speed_mult
    end
  end
  unit.ai_settings.path_resolution_modifier = command.path_resolution_modifier or -2
  unit.ai_settings.do_separation = command.do_separation or true
  unit.commandable.set_command(command)
  return add_unit_indicators(unit_data)
end

local retry_command = function(unit_data)
  local unit = unit_data.entity
  if unit and unit.valid and unit.ai_settings then
    unit.ai_settings.path_resolution_modifier = math.max(unit.ai_settings.path_resolution_modifier + 1, 3)
    if unit.commandable.set_command then return true end
  end
  return
end

local set_unit_idle
local scout_queue = {command_type = next_command_type.scout}
local set_scout_command = function(unit_data, failure, delay)
  unit_data.command_queue = {scout_queue}
  local unit = unit_data.entity
  if not is_unit_type(unit) then return end
  if failure and unit_data.fail_count > 10 then
    unit_data.fail_count = nil
    return set_unit_idle(unit_data, true)
  end
  if delay and delay > 0 then
    return set_command(unit_data, {type = defines.command.stop, ticks_to_wait = delay})
  end
  local position = unit.position
  local surface = unit.surface
  local chunk_x = math.floor(position.x / 32)
  local chunk_y = math.floor(position.y / 32)
  local map_chunk_width = surface.map_gen_settings.width / 64
  local map_chunk_height = surface.map_gen_settings.height / 64
  local in_map = function(cp)
    if map_chunk_width > 0 and (cp.x > map_chunk_width or cp.x < -map_chunk_width) then return false end
    if map_chunk_height > 0 and (cp.y > map_chunk_height or cp.y < -map_chunk_height) then return false end
    return true
  end
  local visible_chunks, non_visible_chunks, uncharted_chunks = {}, {}, {}
  local force = unit.force
  local is_charted = force.is_chunk_charted
  local is_visible = force.is_chunk_visible
  for X = -6, 6 do
    for Y = -6, 6 do
      local cp = {x = chunk_x + X, y = chunk_y + Y}
      if in_map(cp) then
        if (not is_charted(surface, cp)) then insert(uncharted_chunks, cp)
        elseif (not is_visible(surface, cp)) then insert(non_visible_chunks, cp)
        else insert(visible_chunks, cp) end
      end
    end
  end
  local chunk, tile_destination
  local remove = table.remove
  local random = math.random
  local find_non_colliding_position = surface.find_non_colliding_position
  local name = unit.name
  repeat
    if not failure and #uncharted_chunks > 0 then
      local i = random(#uncharted_chunks); chunk = uncharted_chunks[i]; remove(uncharted_chunks, i)
      tile_destination = find_non_colliding_position(name, {(chunk.x * 32) + random(32), (chunk.y * 32) + random(32)}, 0, 4)
    elseif not failure and #non_visible_chunks > 0 then
      local i = random(#non_visible_chunks); chunk = non_visible_chunks[i]; remove(non_visible_chunks, i)
      tile_destination = find_non_colliding_position(name, {(chunk.x * 32) + random(32), (chunk.y * 32) + random(32)}, 0, 4)
    elseif #visible_chunks > 0 then
      local i = random(#visible_chunks); chunk = visible_chunks[i]; remove(visible_chunks, i)
      tile_destination = find_non_colliding_position(name, {(chunk.x * 32) + random(32), (chunk.y * 32) + random(32)}, 0, 4)
    else
      tile_destination = find_non_colliding_position(name, force.get_spawn_position(surface), 0, 4)
    end
  until tile_destination
  return set_command(unit_data,
  {
    type = defines.command.go_to_location,
    distraction = defines.distraction.by_anything,
    destination = tile_destination, radius = 1,
    pathfind_flags = {allow_destroy_friendly_entities = false, cache = true, low_priority = true}
  })
end

local get_selected_units = function(player_index)
  local selected = script_data.selected_units[player_index]
  if not selected then return end
  for unit_number, entity in pairs (selected) do
    if not entity.valid then selected[unit_number] = nil end
  end
  if not next(selected) then
    script_data.selected_units[player_index] = nil
    return
  end
  return selected
end

local add_target_indicator = function(unit_data)
  local player = unit_data.player
  if not player then return end
  local target = unit_data.target
  if not (target and target.valid) then return end
  local target_index = get_unit_number(target)
  local target_indicators = script_data.target_indicators[target_index]
  if not target_indicators then target_indicators = {}; script_data.target_indicators[target_index] = target_indicators end
  local indicator_data = target_indicators[player]
  if not indicator_data then indicator_data = {targeting_me = {}}; target_indicators[player] = indicator_data end
  indicator_data.targeting_me[unit_data.entity.unit_number] = true
  local indicator = indicator_data.indicator
  if not (indicator and indicator.valid) then
    indicator = target.surface.create_entity
    {
      name = "highlight-box", box_type = "not-allowed",
      target = target, render_player_index = player,
      position = empty_position, blink_interval = 0
    }
    indicator_data.indicator = indicator
  end
end

remove_target_indicator = function(unit_data)
  local target = unit_data.target
  if not (target and target.valid) then return end
  local target_index = get_unit_number(target)
  local target_indicators = script_data.target_indicators[target_index]
  if not target_indicators then return end
  local player = unit_data.player
  if not player then return end
  local indicator_data = target_indicators[player]
  if not indicator_data then return end
  indicator_data.targeting_me[unit_data.entity.unit_number] = nil
  if next(indicator_data.targeting_me) then return end
  indicator_data.indicators = nil
  local indicator = indicator_data.indicator
  if indicator and indicator.valid then indicator.destroy(); indicator_data.indicator = nil end
  target_indicators[player] = nil
end

local radius_cache = {}
local get_selection_radius = function(entity)
  local radius = radius_cache[entity.name]
  if radius then return radius end
  radius = (util.radius(entity.prototype.selection_box) * 2) + 0.5
  radius_cache[entity.name] = radius
  return radius
end

local draw_temp_attack_indicator = function(entity, player)
  if not player then return end
  local scale = (32/418) * get_selection_radius(entity)
  rendering.draw_sprite
  {
    sprite = "selection-circle", x_scale = scale, y_scale = scale/(2^0.5),
    tint = {1, 0, 0}, time_to_live = 100, render_layer = "lower-object-above-shadow",
    target = entity, surface = entity.surface, players = {player},
    visible = true, only_in_alt_mode = false
  }
end

local clear_selection_indicator = function(unit_data)
  if unit_data.selection_indicator then
    if unit_data.selection_indicator.valid then unit_data.selection_indicator.destroy() end
    unit_data.selection_indicator = nil
  end
  if unit_data.rendered_selection_box then
    local get_object = rendering.get_object_by_id
    for k, ro in pairs (unit_data.rendered_selection_box) do get_object(ro.id).destroy() end
    unit_data.rendered_selection_box = nil
  end
end

local update_selection_indicators = function(unit_data)
  local player = unit_data.player
  if not player then clear_selection_indicator(unit_data); return end
  if unit_data.rendered_selection_box then return end
  unit_data.rendered_selection_box = {}
  local unit = unit_data.entity
  local scale = (32/418) * get_selection_radius(unit)
  unit_data.rendered_selection_box[1] = rendering.draw_sprite
  {
    sprite = "selection-circle", x_scale = scale, y_scale = scale/(2^0.5),
    tint = {0, 1, 0}, render_layer = "lower-object-above-shadow",
    target = unit, surface = unit.surface, players = {player},
    visible = true, only_in_alt_mode = false
  }
end

local clear_indicators = function(unit_data)
  if not unit_data.indicators then return end
  local get_object = rendering.get_object_by_id
  for indicator, bool in pairs (unit_data.indicators) do get_object(indicator.id).destroy() end
  unit_data.indicators = nil
end

local deselect_unit = function(unit_data)
  if unit_data.player then
    script_data.marked_for_refresh[unit_data.player] = true
    unit_data.player = nil
  end
  clear_selection_indicator(unit_data)
  clear_indicators(unit_data)
end

local move_color =
{
  [defines.distraction.none] = {r = 0, b = 0, g = 1, a = 1},
  [defines.distraction.by_anything] = {r = 1, b = 0, g = 0.5, a = 1},
  [defines.distraction.by_enemy] = {r = 1, b = 0, g = 0.5, a = 1}
}
local get_color = function(d) return move_color[d] or {r = 1, b = 1, g = 1, a = 1} end

add_unit_indicators = function(unit_data)
  update_selection_indicators(unit_data)
  clear_indicators(unit_data)
  local player = unit_data.player
  if not player then return end
  local unit = unit_data.entity
  if not unit and unit.valid then return end
  local indicators = {}
  unit_data.indicators = indicators
  local surface = unit.surface
  local players = {unit_data.player}
  local draw_line = rendering.draw_line
  if unit_data.destination then
    indicators[draw_line{color = get_color(unit_data.distraction), width = 1, to = unit, from = unit_data.destination,
      surface = surface, players = players, gap_length = 1.25, dash_length = 0.25, draw_on_ground = true}] = true
  end
  if unit_data.destination_entity and unit_data.destination_entity.valid then
    indicators[draw_line{color = get_color(unit_data.distraction), width = 1, to = unit, from = unit_data.destination_entity,
      surface = surface, players = players, gap_length = 1.25, dash_length = 0.25, draw_on_ground = true}] = true
  end
  local position = unit_data.destination or unit.position
  for k, command in pairs (unit_data.command_queue) do
    if command.command_type == next_command_type.move then
      indicators[draw_line{color = get_color(command.distraction), width = 1, to = position, from = command.destination,
        surface = surface, players = players, gap_length = 1.25, dash_length = 0.25, draw_on_ground = true}] = true
      position = command.destination
    end
    if command.command_type == next_command_type.patrol then
      for k = 1, #command.destinations do
        local to = command.destinations[k]
        local from = command.destinations[k + 1] or command.destinations[1]
        indicators[draw_line{color = {b = 0.5, g = 0.2, a = 0.05}, width = 1, from = from, to = to,
          surface = surface, players = players, gap_length = 1.25, dash_length = 0.25, draw_on_ground = true}] = true
      end
    end
  end
end

local function is_unit_control_active() return script.active_mods["Unit_Control"] ~= nil end

local reset_rendering = function()
  if is_unit_control_active() then rendering.clear("Unit_Control") end
  for k, unit_data in pairs (script_data.units) do
    local unit = unit_data.entity
    if unit and unit.valid then
      clear_indicators(unit_data); clear_selection_indicator(unit_data); remove_target_indicator(unit_data)
      unit_data.selection_indicators = nil; add_unit_indicators(unit_data)
    else script_data.units[k] = nil end
  end
end

local stop = {type = defines.command.stop}
local hold_position_command = {type = defines.command.stop, speed = 0}

set_unit_idle = function(unit_data)
  local idle_command = {type = defines.command.wander, radius = 0.5, distraction = unit_data.distraction}
  unit_data.idle = true
  unit_data.command_queue = {}
  unit_data.destination = nil
  unit_data.distraction = nil
  unit_data.target = nil
  local unit = unit_data.entity
  if is_unit_type(unit) then
    unit.ai_settings.do_separation = true
    set_command(unit_data, idle_command)
  end
  return add_unit_indicators(unit_data)
end

local set_unit_not_idle = function(unit_data) unit_data.idle = false; return add_unit_indicators(unit_data) end

local get_frame = function(player_index)
  local frame = script_data.open_frames[player_index]
  if not (frame and frame.valid) then script_data.open_frames[player_index] = nil; return end
  return frame
end

local stop_group = function(player, queue)
  local group = get_selected_units(player.index)
  if not group then return end
  local idle_queue = {command_type = next_command_type.idle}
  local units = script_data.units
  for unit_number, unit in pairs (group) do
    local unit_data = units[unit_number]
    if queue and not unit_data.idle then insert(unit_data.command_queue, idle_queue)
    else set_unit_idle(unit_data, true) end
  end
  player.play_sound({path = tool_names.unit_move_sound})
end

local hold_position_group = function(player, queue)
  local group = get_selected_units(player.index)
  if not group then return end
  local hp_queue = {command_type = next_command_type.hold_position}
  local units = script_data.units
  for unit_number, unit in pairs (group) do
    local unit_data = units[unit_number]
    if queue and not unit_data.idle then table.insert(unit_data.command_queue, hp_queue)
    else
      if is_unit_type(unit) then
        unit_data.command_queue = {}; set_command(unit_data, hold_position_command); set_unit_not_idle(unit_data)
      else unit_data.command_queue = {hp_queue}; add_unit_indicators(unit_data) end
    end
  end
  player.play_sound({path = tool_names.unit_move_sound})
end

local clear_selected_units = function(player_index)
  local group = get_selected_units(player_index)
  if not group then return end
  local units = script_data.units
  for unit_number, ent in pairs (group) do deselect_unit(units[unit_number]); group[unit_number] = nil end
end

local check_refresh_gui

local clear_player_group = function(player_index)
  clear_selected_units(player_index)
  script_data.selected_units[player_index] = nil
  check_refresh_gui()
end

local gui_actions =
{
  move_button = function(event)
    local player = game.players[event.player_index]
    if not (player and player.valid) then return end
    player.clear_cursor()
    if not player.cursor_stack then return end
    player.cursor_stack.set_stack{name = tool_names.unit_move_tool}
  end,
  patrol_button = function(event)
    local player = game.players[event.player_index]
    if not (player and player.valid) then return end
    player.clear_cursor()
    if not player.cursor_stack then return end
    player.cursor_stack.set_stack{name = tool_names.unit_patrol_tool}
  end,
  attack_move_button = function(event)
    local player = game.players[event.player_index]
    if not (player and player.valid) then return end
    player.clear_cursor()
    if not player.cursor_stack then return end
    player.cursor_stack.set_stack{name = tool_names.unit_attack_move_tool}
  end,
  hold_position_button = function(event)
    hold_position_group(game.get_player(event.player_index), event.shift)
  end,
  stop_button = function(event)
    stop_group(game.get_player(event.player_index), event.shift)
  end,
  scout_button = function(event)
    local group = get_selected_units(event.player_index)
    if not group then return end
    local append = event.shift
    local scout_queue = {command_type = next_command_type.scout}
    local units = script_data.units
    for unit_number, unit in pairs (group) do
      local unit_data = units[unit_number]
      if append and not unit_data.idle then insert(unit_data.command_queue, scout_queue)
      else set_scout_command(unit_data, false, unit_number % 120); set_unit_not_idle(unit_data) end
    end
    game.get_player(event.player_index).play_sound({path = tool_names.unit_move_sound})
  end,
  exit_button = function(event) clear_player_group(event.player_index) end,
  selected_units_button = function(event, action)
    local unit_name = action.unit
    local group = get_selected_units(event.player_index)
    if not group then return end
    local right = (event.button == defines.mouse_button_type.right)
    local left = (event.button == defines.mouse_button_type.left)
    local units = script_data.units
    if right then
      if event.shift then
        local count = 0
        for _, entity in pairs (group) do if entity.name == unit_name then count = count + 1 end end
        local to_leave = math.ceil(count / 2); count = 0
        for unit_number, entity in pairs (group) do
          if entity.name == unit_name then
            if count > to_leave then deselect_unit(units[unit_number]); group[unit_number] = nil end
            count = count + 1
          end
        end
      else
        for unit_number, entity in pairs (group) do
          if entity.name == unit_name then deselect_unit(units[unit_number]); group[unit_number] = nil; break end
        end
      end
    end
    if left then
      if event.shift then
        for unit_number, entity in pairs (group) do
          if entity.name == unit_name then deselect_unit(units[unit_number]); group[unit_number] = nil end
        end
      else
        for unit_number, entity in pairs (group) do
          if entity.name ~= unit_name then deselect_unit(units[unit_number]); group[unit_number] = nil end
        end
      end
    end
  end
}

local button_map =
{
  move_button = {sprite = "utility/mod_dependency_arrow", tooltip = {tool_names.unit_move_tool}, style = "shortcut_bar_button_small_green"},
  patrol_button = {sprite = "utility/refresh", tooltip = {tool_names.unit_patrol_tool}, style = "shortcut_bar_button_small_blue"},
  attack_move_button = {sprite = "utility/center", tooltip = {tool_names.unit_attack_move_tool}},
  hold_position_button = {sprite = "utility/downloading", tooltip = {"hold-position"}},
  stop_button = {sprite = "utility/close_black", tooltip = {"stop"}, style = "shortcut_bar_button_small_red"},
  scout_button = {sprite = "utility/map", tooltip = {"scout"}}
}

local make_unit_gui = function(player)
  local index = player.index
  local frame = get_frame(index)
  if not (frame and frame.valid) then return end
  util.deregister_gui(frame, script_data.button_actions)
  local group = get_selected_units(index)
  if not group then
    script_data.last_location[index] = frame.location
    frame.destroy()
    return
  end
  script_data.clear_on_stack_change[index] = true
  frame.clear()
  local header_flow = frame.add{type = "flow", direction = "horizontal"}
  local label = header_flow.add{type = "label", caption = {"unit-control"}, style = "heading_2_label"}
  label.drag_target = frame
  local pusher = header_flow.add{type = "empty-widget", direction = "horizontal", style = "draggable_space_header"}
  pusher.style.horizontally_stretchable = true
  pusher.style.height = 24 * player.display_scale
  pusher.drag_target = frame
  local exit_button = header_flow.add{type = "sprite-button", style = "frame_action_button", sprite = "utility/close"}
  util.register_gui(script_data.button_actions, exit_button, {type = "exit_button"})
  local map = {}
  for unit_number, ent in pairs (group) do map[ent.name] = (map[ent.name] or 0) + 1 end
  local inner = frame.add{type = "frame", style = "inside_deep_frame", direction = "vertical"}
  local spam = inner.add{type = "frame", style = "deep_frame_in_shallow_frame"}
  local subfooter = inner.add{type = "frame", style = "subfooter_frame"}
  subfooter.style.horizontally_stretchable = true
  spam.style.minimal_height = 0
  spam.style.width = 400 * player.display_scale
  local tab = spam.add{type = "table", column_count = 10, style = "filter_slot_table"}
  for name, count in pairs (map) do
    local ent = prototypes.entity[name]
    local unit_button = tab.add{type = "sprite-button", sprite = "entity/"..name, tooltip = ent and ent.localised_name or name, number = count, style = "slot_button"}
    util.register_gui(script_data.button_actions, unit_button, {type = "selected_units_button", unit = name})
  end
  subfooter.add{type = "empty-widget"}.style.horizontally_stretchable = true
  local butts = subfooter.add{type = "table", column_count = 6}
  for action, param in pairs (button_map) do
    local button = butts.add{type = "sprite-button", sprite = param.sprite, tooltip = param.tooltip, style = param.style or "shortcut_bar_button_small"}
    button.style.height = 24 * player.display_scale
    button.style.width = 24 * player.display_scale
    util.register_gui(script_data.button_actions, button, {type = action})
  end
end

deregister_unit = function(entity)
  if not (entity and entity.valid) then return end
  local unit_number = entity.unit_number
  if not unit_number then return end
  local unit = script_data.units[unit_number]
  if not unit then return end
  script_data.units[unit_number] = nil
  deselect_unit(unit)
  local group = unit.group
  if group then group[unit_number] = nil end
  local player_index = unit.player
  if not player_index then return end
end

local double_click_delay = 30

local is_double_click = function(event)
  local this_area = event.area
  local radius = util.radius(this_area)
  if radius > 1 then return end
  local last_selection_tick = script_data.last_selection_tick[event.player_index]
  script_data.last_selection_tick[event.player_index] = event.tick
  if not last_selection_tick then return end
  local click_position = this_area.left_top
  local position = script_data.last_left_click_position
  script_data.last_left_click_position = click_position
  if position and click_position then if util.distance(position, click_position) > 1 then return end end
  local duration = event.tick - last_selection_tick
  return duration <= double_click_delay
end

local is_double_right_click = function(event)
  local last_selection_tick = script_data.last_selection_tick[event.player_index]
  script_data.last_selection_tick[event.player_index] = event.tick
  if not last_selection_tick then return end
  local click_position = event.cursor_position
  local position = script_data.last_right_click_position
  script_data.last_right_click_position = click_position
  if position and click_position then if util.distance(position, click_position) > 1 then return end end
  local duration = event.tick - last_selection_tick
  return duration <= double_click_delay
end

local select_similar_nearby = function(entity)
  local r = 32 * 4
  local origin = entity.position
  local area = {{origin.x - r, origin.y - r},{origin.x + r, origin.y + r}}
  return entity.surface.find_entities_filtered{area = area, force = entity.force, name = entity.name}
end

check_refresh_gui = function()
  if not next(script_data.marked_for_refresh) then return end
  for player_index, bool in pairs (script_data.marked_for_refresh) do make_unit_gui(game.get_player(player_index)) end
  script_data.marked_for_refresh = {}
end

local process_unit_selection = function(entities, player)
  local player_index = player.index
  local map = script_data.unit_unselectable
  local group = get_selected_units(player_index) or {}
  local units = script_data.units
  local types = {}
  group = group or {}
  for k, entity in pairs (entities) do
    local name = entity.name
    if not map[name] then
      types[name] = true
      local unit_index = entity.unit_number
      if unit_index then
        group[unit_index] = entity
        local unit_data = units[unit_index]
        if unit_data then deselect_unit(unit_data)
        else
          unit_data = {entity = entity, command_queue = {}, idle = true, is_unit = is_unit_type(entity)}
          units[unit_index] = unit_data
        end
        unit_data.group = group
        unit_data.player = player_index
        add_unit_indicators(unit_data)
      end
    end
  end
  script_data.selected_units[player_index] = group
  local frame = get_frame(player_index)
  if not frame then
    frame = player.gui.screen.add{type = "frame", direction = "vertical"}
    local width = (12 + 400 + 12) * player.display_scale
    local size = player.display_resolution
    local x_position = (size.width / 2) - (width / 2)
    local y_position = size.height - ((200 + (math.ceil(table_size(types) / 10) * 40)) * player.display_scale)
    if script_data.last_location[player_index] then frame.location = script_data.last_location[player_index]
    else frame.location = {x_position, y_position}; script_data.last_location[player_index] = {x_position, y_position} end
    script_data.open_frames[player_index] = frame
  end
  script_data.marked_for_refresh[player_index] = true
  check_refresh_gui()
end

local unit_selection = function(event)
  local entities = event.entities
  if not entities then
    if not (event.name == defines.events.on_player_alt_selected_area) then
      clear_selected_units(event.player_index)
    end
    return
  end
  local append = (event.name == defines.events.on_player_alt_selected_area)
  local player = game.players[event.player_index]
  if not (player and player.valid) then return end
  if not is_hive_player(player) then return end

  -- Жёсткий runtime-фильтр: только unit / spider-unit.
  local filtered = {}
  local has_structure = false
  for i = 1, #entities do
    local e = entities[i]
    if e and e.valid then
      if e.type == "unit" or e.type == "spider-unit" then
        filtered[#filtered + 1] = e
      else
        has_structure = true
      end
    end
  end

  if #filtered == 0 then
    -- Если в рамку попали только здания — снимаем выделение полностью.
    if has_structure then clear_selected_units(event.player_index) end
    return
  end

  if not append then clear_selected_units(event.player_index) end
  local first_index, first = next(filtered)
  if first and is_double_click(event) then filtered = select_similar_nearby(first) end
  process_unit_selection(filtered, player)
end

local positions = {}
local turn_rate = (math.pi * 2) / 1.618
local get_move_offset = function(n, size)
  local size = (size or 1)
  local position = positions[n]
  if position then return {x = position.x * size, y = position.y * size} end
  position = {}
  positions[n] = position
  position.x = math.sin(n * turn_rate) * (n ^ 0.5)
  position.y = math.cos(n * turn_rate) * (n ^ 0.5)
  return {x = position.x * size, y = position.y * size}
end

local path_flags = {allow_destroy_friendly_entities = false, cache = false, no_break = true}
local min = 1
local get_group_size_and_speed = function(group)
  local speed = math.huge
  local size = 0
  local checked = {}
  for k, entity in pairs (group) do
    if not checked[entity.name] then
      checked[entity.name] = true
      if is_unit_type(entity) then
        local spd = entity.prototype.speed
        if spd and spd < speed then speed = spd end
        local es = min + entity.get_radius()
        if es > size then size = es end
      end
    end
  end
  if speed == math.huge then speed = nil end
  return size, speed
end

local make_move_command = function(param)
  local origin = param.position
  local distraction = param.distraction or defines.distraction.by_enemy
  local group = param.group
  local player = param.player
  local surface = player.surface
  local append = param.append
  local find = surface.find_non_colliding_position
  local units = script_data.units
  local i = 0
  local size, speed = get_group_size_and_speed(group)
  for unit_number, entity in pairs (group) do
    local offset = get_move_offset(i, size)
    i = i + 1
    local destination = {origin.x + offset.x, origin.y + offset.y}
    local destination = find(entity.name, destination, 0, 0.5)
    local command =
    {
      command_type = next_command_type.move, type = defines.command.go_to_location,
      distraction = distraction, radius = 0.5, speed = speed,
      pathfind_flags = path_flags, destination = destination, do_separation = true
    }
    local unit_data = units[unit_number]
    if append then
      if unit_data.is_unit and unit_data.idle then set_command(unit_data, command) end
      insert(unit_data.command_queue, command)
    else
      if unit_data.is_unit then set_command(unit_data, command); unit_data.command_queue = {}
      else unit_data.command_queue = {command} end
    end
    set_unit_not_idle(unit_data)
  end
end

local move_units_to_position = function(player, position, append)
  local group = get_selected_units(player.index)
  if not group then script_data.selected_units[player.index] = nil; return end
  make_move_command{position = position, distraction = defines.distraction.none, group = group, append = append, player = player}
  player.play_sound({path = tool_names.unit_move_sound})
end

local attack_move_units_to_position = function(player, position, append)
  local group = get_selected_units(player.index)
  if not group then script_data.selected_units[player.index] = nil; return end
  make_move_command{position = position, distraction = defines.distraction.by_anything, group = group, append = append, player = player}
  player.play_sound({path = tool_names.unit_move_sound})
end

local find_patrol_comand = function(queue)
  if not queue then return end
  for k, command in pairs (queue) do
    if command.command_type == next_command_type.patrol then return command end
  end
end

local process_command_queue

local make_patrol_command = function(param)
  local origin = param.position
  local distraction = param.distraction or defines.distraction.by_anything
  local group = param.group
  local player = param.player
  local surface = player.surface
  local append = param.append
  local find = surface.find_non_colliding_position
  local units = script_data.units
  local size, speed = get_group_size_and_speed(group)
  local i = 0
  for unit_number, entity in pairs (group) do
    local offset = get_move_offset(i, size)
    i = i + 1
    local destination = {origin.x + offset.x, origin.y + offset.y}
    local unit_data = units[unit_number]
    local next_destination = find(entity.name, destination, 0, 0.5)
    local patrol_command = find_patrol_comand(unit_data.command_queue)
    if patrol_command and append then
      insert(patrol_command.destinations, next_destination)
    else
      command =
      {
        command_type = next_command_type.patrol, destinations = {entity.position, next_destination},
        destination_index = "initial", speed = speed, do_separation = true, distraction = distraction
      }
    end
    if not append then
      unit_data.command_queue = {command}; set_unit_not_idle(unit_data)
      if unit_data.is_unit then process_command_queue(unit_data) end
    elseif not patrol_command then
      insert(unit_data.command_queue, command)
      if unit_data.is_unit and unit_data.idle then process_command_queue(unit_data) end
    end
    add_unit_indicators(unit_data)
  end
end

local patrol_units = function(event)
  local group = get_selected_units(event.player_index)
  if not group then return end
  local player = game.players[event.player_index]
  make_patrol_command{position = util.center(event.area), distraction = defines.distraction.by_anything, group = group, append = event.name == defines.events.on_player_alt_selected_area, player = player}
  player.play_sound({path = tool_names.unit_move_sound})
end

local random = math.random
local follow_range = 32
local unit_follow = function(unit_data)
  local command = unit_data.command_queue[1]
  if not command then return end
  local target = command.target
  if not (target and target.valid) then return end
  local unit = unit_data.entity
  if unit == target then set_command(unit_data, stop); return end
  local speed = target.speed
  if speed and distance(target.position, unit.position) > follow_range then
    set_command(unit_data, {type = defines.command.go_to_location, destination_entity = target, radius = follow_range - (target.get_radius() + unit.get_radius() + 1)})
    return
  end
  if speed then
    local us = unit.prototype.speed
    if us then
      speed = math.max(0.05, math.min(us, speed * 1.05))
    else
      speed = nil
    end
  end
  local offset = get_move_offset(10 + unit.unit_number % 100, unit.get_radius())
  set_command(unit_data, {type = defines.command.go_to_location, destination = {target.position.x + offset.x, target.position.y + offset.y}, radius = target.get_radius() + unit.get_radius() + 1, speed = speed})
end

local register_to_attack = function(unit_data) insert(script_data.attack_register, unit_data) end

local make_attack_command = function(group, entities, append)
  if #entities == 0 then return end
  local units = script_data.units
  local next_command = {command_type = next_command_type.attack, targets = entities}
  for unit_number, unit in pairs (group) do
    local commandable = is_unit_type(unit)
    local unit_data = units[unit_number]
    if append then
      table.insert(unit_data.command_queue, next_command)
      if unit_data.idle and commandable then register_to_attack(unit_data) end
    else
      unit_data.command_queue = {next_command}
      if commandable then register_to_attack(unit_data) end
    end
    set_unit_not_idle(unit_data)
  end
end

local make_follow_command = function(group, target, append)
  if not (target and target.valid) then return end
  local units = script_data.units
  for unit_number, unit in pairs (group) do
    local commandable = is_unit_type(unit)
    local next_command = {command_type = next_command_type.follow, target = target}
    local unit_data = units[unit_number]
    if append then
      table.insert(unit_data.command_queue, next_command)
      if unit_data.idle and commandable then unit_follow(unit_data) end
    else
      unit_data.command_queue = {next_command}
      if commandable then unit_follow(unit_data) end
    end
    set_unit_not_idle(unit_data)
  end
end

local multi_move_selection = function(event)
  local entities = event.entities
  if entities and #entities > 0 then
    local group = get_selected_units(event.player_index)
    if not group then return end
    local target = entities[1]
    if not target then return end
    local append = event.name == defines.events.on_player_alt_selected_area
    make_follow_command(group, target, append)
    game.get_player(event.player_index).play_sound({path = tool_names.unit_move_sound})
    return
  end
  local group = get_selected_units(event.player_index)
  if not group then script_data.selected_units[event.player_index] = nil; return end
  local player = game.players[event.player_index]
  make_move_command{position = util.center(event.area), distraction = defines.distraction.none, group = group, append = event.name == defines.events.on_player_alt_selected_area, player = player}
  player.play_sound({path = tool_names.unit_move_sound})
end

local multi_attack_selection = function(event)
  local entities = event.entities
  if entities and #entities > 0 then
    local group = get_selected_units(event.player_index)
    if not group then return end
    local append = event.name == defines.events.on_player_alt_selected_area
    make_attack_command(group, entities, append)
    game.get_player(event.player_index).play_sound({path = tool_names.unit_move_sound})
    return
  end
  local group = get_selected_units(event.player_index)
  if not group then script_data.selected_units[event.player_index] = nil; return end
  local player = game.players[event.player_index]
  make_move_command{position = util.center(event.area), distraction = defines.distraction.by_anything, group = group, append = event.name == defines.events.on_player_alt_selected_area, player = player}
  player.play_sound({path = tool_names.unit_move_sound})
end

local selected_area_actions =
{
  [tool_names.unit_selection_tool] = unit_selection,
  [tool_names.unit_move_tool] = multi_move_selection,
  [tool_names.unit_patrol_tool] = patrol_units,
  [tool_names.unit_attack_move_tool] = multi_attack_selection,
}

local alt_selected_area_actions =
{
  [tool_names.unit_selection_tool] = unit_selection,
  [tool_names.unit_move_tool] = multi_move_selection,
  [tool_names.unit_patrol_tool] = patrol_units,
  [tool_names.unit_attack_move_tool] = multi_attack_selection,
}

local on_player_selected_area = function(event)
  local action = selected_area_actions[event.item]
  if not action then return end
  return action(event)
end

local on_player_alt_selected_area = function(event)
  local action = alt_selected_area_actions[event.item]
  if not action then return end
  return action(event)
end

local on_gui_click = function(event)
  local element = event.element
  if not (element and element.valid) then return end
  if element.name and element.name:sub(1, 8) == "hm-prod-" then return end
  local player_data = script_data.button_actions[event.player_index]
  if not player_data then return end
  local action = player_data[element.index]
  if action then gui_actions[action.type](event, action); return true end
end

local on_entity_removed = function(event)
  local entity = event.entity
  script_data.target_indicators[get_unit_number(entity)] = nil
  deregister_unit(event.entity)
end

process_command_queue = function(unit_data, event)
  local entity = unit_data.entity
  if not (entity and entity.valid) then
    if event then script_data.units[event.unit_number] = nil end
    return
  end
  local failed = (event and event.result == defines.behavior_result.fail)
  if failed then
    unit_data.fail_count = (unit_data.fail_count or 0) + 1
    if unit_data.fail_count < 5 then if retry_command(unit_data) then return end end
  end
  local command_queue = unit_data.command_queue
  local next_command = command_queue[1]
  if not (next_command) then
    entity.ai_settings.do_separation = true
    if not unit_data.idle then set_unit_idle(unit_data) end
    return
  end
  local type = next_command.command_type
  if type == next_command_type.move then
    set_command(unit_data, next_command)
    unit_data.destination = next_command.destination
    unit_data.distraction = next_command.distraction
    table.remove(command_queue, 1)
    return
  end
  if type == next_command_type.patrol then
    if next_command.destination_index == "initial" then
      next_command.destinations[1] = entity.position
      next_command.destination_index = 2
    else next_command.destination_index = next_command.destination_index + 1 end
    local next_destination = next_command.destinations[next_command.destination_index]
    if not next_destination then
      next_command.destination_index = 1
      next_destination = next_command.destinations[next_command.destination_index]
    end
    set_command(unit_data, {type = defines.command.go_to_location, destination = entity.surface.find_non_colliding_position(entity.name, next_destination, 0, 0.5) or entity.position, radius = 1, distraction = next_command.distraction})
    return
  end
  if type == next_command_type.attack then return register_to_attack(unit_data) end
  if type == next_command_type.idle then unit_data.command_queue = {}; return set_unit_idle(unit_data, true) end
  if type == next_command_type.scout then return set_scout_command(unit_data, false) end
  if type == next_command_type.follow then return unit_follow(unit_data) end
  if type == next_command_type.hold_position then return set_command(unit_data, hold_position_command) end
end

local wants_enemy_attack =
{
  [defines.distraction.by_enemy] = true,
  [defines.distraction.by_anything] = true
}

local select_distraction_target = function(unit)
  local command = unit.commandable.command
  local distraction = (command and command.distraction) or defines.distraction.by_enemy
  if not wants_enemy_attack[distraction] then return end
  local vision = unit.prototype.vision_distance or 30
  local params = {position = unit.position, max_distance = vision, force = unit.force}
  local surface = unit.surface
  return surface.find_nearest_enemy(params) or (distraction == defines.distraction.by_anything and surface.find_nearest_enemy_entity_with_owner(params))
end

local process_distraction_completed = function(event)
  local unit_data = script_data.units[event.unit_number]
  if not unit_data then return end
  local unit = unit_data.entity
  if not (unit and unit.valid) then return end
  local enemy = select_distraction_target(unit)
  if not enemy then return end
  unit.commandable.set_distraction_command{type = defines.command.attack, target = enemy}
end

local on_ai_command_completed = function(event)
  if event.was_distracted then process_distraction_completed(event); return end
  local unit_data = script_data.units[event.unit_number]
  if unit_data then return process_command_queue(unit_data, event) end
end

local bulk_attack_closest = function(entities, group)
  for k, entity in pairs (entities) do
    if not (entity.valid and (entity.get_health_ratio() or 0) > 0) then entities[k] = nil end
  end
  local index, top = next(entities)
  if not index then
    for k, unit_data in pairs (group) do table.remove(unit_data.command_queue, 1); process_command_queue(unit_data) end
    return
  end
  local get_closest = top.surface.get_closest
  local command = {type = defines.command.attack, distraction = defines.distraction.none, do_separation = true, target = false}
  for k, unit_data in pairs (group) do
    local unit = unit_data.entity
    if unit.valid then
      command.target = get_closest(unit.position, entities)
      draw_temp_attack_indicator(command.target, unit_data.player)
      set_command(unit_data, command)
    end
  end
end

local process_attack_register = function(tick)
  if tick % 31 ~= 0 then return end
  local register = script_data.attack_register
  if not next(register) then return end
  script_data.attack_register = {}
  local groups = {}
  for k, unit_data in pairs (register) do
    local command = unit_data.command_queue[1]
    if command then
      local targets = command.targets
      if targets then groups[targets] = groups[targets] or {}; insert(groups[targets], unit_data) end
    end
  end
  for entities, group in pairs (groups) do bulk_attack_closest(entities, group) end
end

local on_tick = function(event)
  process_attack_register(event.tick)
  check_refresh_gui()
end

local suicide = function(event)
  local player = game.get_player(event.player_index)
  if not is_hive_player(player) then return end
  local group = get_selected_units(event.player_index)
  if not group then return end
  local unit_number, entity = next(group)
  if entity then entity.die() end
end

local suicide_all = function(event)
  local player = game.get_player(event.player_index)
  if not is_hive_player(player) then return end
  local group = get_selected_units(event.player_index)
  if not group then return end
  for unit_number, entity in pairs (group) do if entity and entity.valid then entity.die() end end
end

local on_entity_settings_pasted = function(event)
  local source = event.source
  local destination = event.destination
  if not (source and source.valid and destination and destination.valid) then return end
  deregister_unit(destination)
  local unit_data = script_data.units[source.unit_number]
  if not unit_data then return end
  local copy = util.copy(unit_data)
  copy.entity = destination
  copy.player = nil
  script_data.units[destination.unit_number] = copy
end

local on_player_removed = function(event)
  local frame = script_data.open_frames[event.player_index]
  if (frame and frame.valid) then util.deregister_gui(frame, script_data.button_actions); frame.destroy() end
  script_data.open_frames[event.player_index] = nil
  clear_player_group(event.player_index)
end

local on_unit_added_to_group = function(event)
  local unit = event.unit
  if not (unit and unit.valid) then return end
  local group = event.group
  if not (group and group.valid) then return end
  local unit_data = script_data.units[unit.unit_number]
  if not unit_data then return end
  group.destroy()
  process_command_queue(unit_data)
end

local validate_some_stuff = function()
  local units = script_data.units
  for unit_number, unit_data in pairs (units) do
    local entity = unit_data.entity
    if not (entity and entity.valid) then units[unit_number] = nil end
  end
end

local set_map_settings = function()
  if game then
    local settings = game.map_settings
    settings.path_finder.max_steps_worked_per_tick = 400
    settings.path_finder.max_clients_to_accept_any_new_request = 1000
    settings.path_finder.use_path_cache = false
    settings.steering.moving.force_unit_fuzzy_goto_behavior = true
    settings.steering.default.force_unit_fuzzy_goto_behavior = false
    settings.max_failed_behavior_count = 5
  end
end

local on_entity_spawned = function(event)
  local source = event.spawner
  local unit = event.entity
  if not (source and source.valid and unit and unit.valid) then return end
  if not is_unit_type(unit) then return end
  local source_data = script_data.units[source.unit_number]
  if not source_data then
    unit.commandable.set_command({type = defines.command.wander, radius = source.get_radius()})
    return
  end
  local queue = source_data.command_queue
  local unit_data = {entity = unit, command_queue = util.copy(queue), idle = false, is_unit = is_unit_type(unit)}
  script_data.units[unit.unit_number] = unit_data
  unit.release_from_spawner()
  return process_command_queue(unit_data)
end

local stop_hotkey = function(event)
  local player = game.get_player(event.player_index)
  if not is_hive_player(player) then return end
  stop_group(player)
end

local queue_stop_hotkey = function(event)
  local player = game.get_player(event.player_index)
  if not is_hive_player(player) then return end
  stop_group(player, true)
end

local hold_position_hotkey = function(event)
  local player = game.get_player(event.player_index)
  if not is_hive_player(player) then return end
  hold_position_group(player)
end

local queue_hold_position_hotkey = function(event)
  local player = game.get_player(event.player_index)
  if not is_hive_player(player) then return end
  hold_position_group(player, true)
end

local unit_names
local get_unit_names = function()
  if unit_names then return unit_names end
  unit_names = {
    "small-biter", "medium-biter", "big-biter", "behemoth-biter",
    "small-spitter", "medium-spitter", "big-spitter", "behemoth-spitter",
    "small-wriggler-pentapod", "medium-wriggler-pentapod", "big-wriggler-pentapod",
    "hm-small-biter", "hm-medium-biter", "hm-big-biter", "hm-behemoth-biter",
    "hm-small-spitter", "hm-medium-spitter", "hm-big-spitter", "hm-behemoth-spitter",
    "hm-wriggler", "hm-strafer", "hm-stomper",
  }
  return unit_names
end

local select_all_units_hotkey = function(event)
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end
  if not is_hive_player(player) then return end
  clear_selected_units(event.player_index)
  local names = get_unit_names()
  if not next(names) then return end
  local entities = player.surface.find_entities_filtered{position = event.cursor_position or {0,0}, force = player.force, name = names, radius = 200}
  process_unit_selection(entities, player)
end

remote.add_interface("unit_control", {
  register_unit_unselectable = function(entity_name) script_data.unit_unselectable[entity_name] = true end,
  get_events = function() return script_events end,
  set_debug = function(bool) script_data.debug = bool end,
  set_map_settings = function() set_map_settings() end,
  register_unit = function(entity)
    if not (entity and entity.valid) then return end
    if not is_unit_type(entity) then return end
    local un = entity.unit_number
    if not un then return end
    if script_data.units[un] then return end
    script_data.units[un] = {
      entity = entity,
      command_queue = {},
      idle = true,
      is_unit = is_unit_type(entity)
    }
  end,
  get_selected_units = function(player_index)
    local group = get_selected_units(player_index)
    return group or {}
  end,
})

local right_click = function(event, shift)
  local group = get_selected_units(event.player_index)
  if not group then return end
  local player = game.get_player(event.player_index)
  if not player then return end
  if not is_hive_player(player) then return end
  if player.opened and player.opened ~= get_frame(player.index) then return end
  local entities = player.surface.find_entities_filtered{position = event.cursor_position}
  local player_force = player.force
  local attack_entities = {}
  local follow_entity
  for k, entity in pairs(entities) do
    local force = entity.force
    if force == player_force then follow_entity = entity
    elseif not player_force.get_cease_fire(entity.force) then
      if entity.get_health_ratio() then attack_entities[k] = entity end
    end
  end
  if next(attack_entities) then
    make_attack_command(group, attack_entities, shift)
    player.play_sound({path = tool_names.unit_move_sound})
    return
  end
  if follow_entity then
    make_follow_command(group, follow_entity, shift)
    player.play_sound({path = tool_names.unit_move_sound})
    return
  end
  if not shift and is_double_right_click(event) then
    move_units_to_position(player, event.cursor_position)
  else
    attack_move_units_to_position(player, event.cursor_position, shift)
  end
end

local shift_right_click = function(event) right_click(event, true) end

local on_gui_closed = function(event)
  local player = game.get_player(event.player_index)
  if not player then return end
  if event.element == get_frame(event.player_index) then
    clear_player_group(event.player_index)
  end
end

local unit_control = {}

unit_control.events =
{
  [defines.events.on_tick] = on_tick,
  [defines.events.on_entity_settings_pasted] = on_entity_settings_pasted,
  [defines.events.on_player_selected_area] = on_player_selected_area,
  [defines.events.on_player_alt_selected_area] = on_player_alt_selected_area,
  [defines.events.on_gui_click] = on_gui_click,
  [defines.events.on_gui_closed] = on_gui_closed,
  [defines.events.on_entity_died] = on_entity_removed,
  [defines.events.on_robot_mined_entity] = on_entity_removed,
  [defines.events.on_player_mined_entity] = on_entity_removed,
  [defines.events.script_raised_destroy] = on_entity_removed,
  [defines.events.on_ai_command_completed] = on_ai_command_completed,
  [defines.events.on_unit_added_to_group] = on_unit_added_to_group,
  [names.hotkeys.suicide] = suicide,
  [names.hotkeys.suicide_all] = suicide_all,
  [names.hotkeys.stop] = stop_hotkey,
  [names.hotkeys.queue_stop] = queue_stop_hotkey,
  [names.hotkeys.hold_position] = hold_position_hotkey,
  [names.hotkeys.queue_hold_position] = queue_hold_position_hotkey,
  [defines.events.on_player_died] = on_player_removed,
  [defines.events.on_player_left_game] = on_player_removed,
  [defines.events.on_player_changed_force] = on_player_removed,
  [defines.events.on_player_changed_surface] = on_player_removed,
  [defines.events.on_surface_deleted] = validate_some_stuff,
  [defines.events.on_surface_cleared] = validate_some_stuff,
  [defines.events.on_entity_spawned] = on_entity_spawned,
  [script_events.on_unit_spawned] = on_entity_spawned,
  ["right-click"] = right_click,
  ["shift-right-click"] = shift_right_click,
  [names.hotkeys.select_all_units] = select_all_units_hotkey,
}

-- ============================================
-- Группы юнитов: Alt+1..9 назначить, 1..9 выбрать.
-- ============================================
local function assign_unit_group(player_index, n)
  local player = game.get_player(player_index)
  if not (player and player.valid) then return end
  local group = get_selected_units(player_index) or {}
  local new_set = {}
  local count = 0
  for unit_number in pairs(group) do
    new_set[unit_number] = true
    count = count + 1
  end
  script_data.unit_groups[player_index] = script_data.unit_groups[player_index] or {}
  script_data.unit_groups[player_index][n] = new_set
  player.print({"", "Группа ", tostring(n), ": назначено ", tostring(count), " юнитов"})
end

local function select_unit_group(player_index, n)
  local player = game.get_player(player_index)
  if not (player and player.valid) then return end
  local gset = script_data.unit_groups[player_index]
                 and script_data.unit_groups[player_index][n]
  if not gset then
    player.print({"", "Группа ", tostring(n), " пуста"})
    return
  end
  local entities = {}
  for unit_number in pairs(gset) do
    local u = script_data.units[unit_number]
    if u and u.entity and u.entity.valid then
      entities[#entities + 1] = u.entity
    end
  end
  if #entities == 0 then
    player.print({"", "Группа ", tostring(n), " пуста (все юниты погибли)"})
    return
  end
  clear_selected_units(player_index)
  process_unit_selection(entities, player)
  pcall(function() player.clear_cursor() end)
  player.print({"", "Группа ", tostring(n), ": ", tostring(#entities), " юнитов"})
end

for i = 1, 9 do
  local ii = i
  unit_control.events["hm-group-assign-" .. ii] =
    function(event)
      local player = game.get_player(event.player_index)
      if not is_hive_player(player) then return end
      assign_unit_group(event.player_index, ii)
    end
  unit_control.events["hm-group-select-" .. ii] =
    function(event)
      local player = game.get_player(event.player_index)
      if not is_hive_player(player) then return end
      select_unit_group(event.player_index, ii)
    end
end

unit_control.on_init = function()
  global = global or {}
  global.unit_control = global.unit_control or script_data
  set_map_settings()
end

unit_control.on_configuration_changed = function(configuration_changed_data)
  set_map_settings()
  reset_rendering()
  script_data.last_location = script_data.last_location or {}
  script_data.clear_on_stack_change = script_data.clear_on_stack_change or {}
end

unit_control.on_load = function()
  global = global or {}
  set_map_settings()
  script_data = global.unit_control or script_data
end

return unit_control
