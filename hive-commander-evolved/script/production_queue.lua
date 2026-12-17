-- Очередь производства юнитов улья.

local shared    = require("shared")
local State     = require("script.state")
local Force     = require("script.force")
local Cost      = require("script.cost")
local Rally     = require("script.rally") -- ВАЖНО: добавлен для точек сбора
local DestroyerTail = require("script.destroyer_tail")

local M = {}

local GUI_NAME = "hm-production-queue"
local GUI_REFRESH_INTERVAL = 6
local MAX_SPEED = 5

local function dbg(msg)
  if not shared.feature_enabled("hm-debug-telemetry") then return end
  log("[hm-prod] tick=" .. tostring(game.tick) .. " " .. msg)
end

local function get_queues()
  local s = State.get()
  s.production_queues = s.production_queues or {}
  return s.production_queues
end

local function get_queue(player_index)
  local q = get_queues()
  if not q[player_index] then
    q[player_index] = { tasks = {} }
  end
  return q[player_index]
end

local function get_speeds()
  local s = State.get()
  s.production_speeds = s.production_speeds or {}
  return s.production_speeds
end

function M.get_speed(player_index)
  return get_speeds()[player_index] or 1
end

local function planet_upgrade_mult(surface_index)
  if not surface_index then return 1.0 end
  local s = storage or global
  if not (s and s.his_planet_upgrade) then return 1.0 end
  local m = s.his_planet_upgrade[surface_index]
  if type(m) == "number" and m > 0 then return m end
  return 1.0
end

local function interval_ticks(task, mult)
  if not task.base_interval or task.base_interval <= 0 then return 1 end
  local planet_mult = planet_upgrade_mult(task.surface_index)
  return math.max(1, math.floor((task.base_interval / mult / planet_mult) * 60))
end

function M.recruit_interval(kind, tier)
  local tbl = shared.production.recruit_interval_seconds[kind]
  if tbl and tbl[tier] then return tbl[tier] end
  return 5
end

function M.upgrade_interval(kind, tier)
  local tbl = shared.production.upgrade_interval_seconds[kind]
  if tbl and tbl[tier] then return tbl[tier] end
  return 5
end

function M.add_task(player, opts)
  if not (player and player.valid) then return false end
  local q = get_queue(player.index)
  if #q.tasks >= shared.production.max_queue then
    player.print({"", "Очередь переполнена (макс ", tostring(shared.production.max_queue), ")"})
    return false
  end
  local mult = M.get_speed(player.index)
  local task = {
    kind             = opts.kind,
    unit_name        = opts.unit_name,
    from_name        = opts.from_name,
    count_total      = opts.count,
    count_remaining  = opts.count,
    base_interval    = opts.interval,
    base_cost        = opts.base_cost,
    upgrade_consume  = opts.upgrade_consume,
    upgrade_create   = opts.upgrade_create,
    entity           = opts.entity,
    pos              = {x = opts.pos.x, y = opts.pos.y},
    surface_index    = opts.surface_index,
    next_tick        = nil,
    paused           = false,
  }
  local was_empty = (#q.tasks == 0)
  table.insert(q.tasks, task)
  if was_empty then
    task.next_tick = game.tick + interval_ticks(task, mult)
  end
  M.rebuild_gui(player)
  return true
end

local function refund_task(player, task)
  if not (player and player.valid) then return end
  local mult = M.get_speed(player.index)
  local refund = (task.base_cost or 0) * (task.count_remaining or 0) * mult
  if refund > 0 then
    pcall(function()
      player.insert{name = shared.items.pollution, count = refund}
    end)
  end
end

function M.cancel_task(player_index, idx)
  local player = game.get_player(player_index)
  if not (player and player.valid) then return end
  local q = get_queue(player_index)
  local task = q.tasks[idx]
  if not task then return end
  refund_task(player, task)
  table.remove(q.tasks, idx)
  local new_head = q.tasks[1]
  if new_head and not new_head.next_tick then
    local mult = M.get_speed(player_index)
    new_head.next_tick = game.tick + interval_ticks(new_head, mult)
  end
  M.rebuild_gui(player)
end

function M.cancel_all(player_index)
  local player = game.get_player(player_index)
  if not (player and player.valid) then return end
  local q = get_queue(player_index)
  for _, task in ipairs(q.tasks) do
    refund_task(player, task)
  end
  q.tasks = {}
  M.rebuild_gui(player)
end

function M.pause_task(player_index, idx)
  local q = get_queue(player_index)
  local task = q.tasks[idx]
  if not task then return end
  task.paused = not task.paused
  M.rebuild_gui(game.get_player(player_index))
end

function M.pause_all(player_index)
  local q = get_queue(player_index)
  if #q.tasks == 0 then return end
  local all_paused = true
  for _, task in ipairs(q.tasks) do
    if not task.paused then all_paused = false; break end
  end
  local new_state = not all_paused
  for _, task in ipairs(q.tasks) do
    task.paused = new_state
  end
  M.rebuild_gui(game.get_player(player_index))
end

function M.cycle_speed(player_index)
  local player = game.get_player(player_index)
  if not (player and player.valid) then return end
  local speeds = get_speeds()
  local old_M = speeds[player_index] or 1
  local new_M = old_M + 1
  if new_M > MAX_SPEED then new_M = 1 end

  local q = get_queue(player_index)
  local total_base_remaining = 0
  for _, t in ipairs(q.tasks) do
    total_base_remaining = total_base_remaining + (t.base_cost or 0) * (t.count_remaining or 0)
  end
  local diff = total_base_remaining * (new_M - old_M)

  if diff > 0 then
    local ok = Cost.consume(player.surface, player.position, diff, 0)
    if not ok then
      player.print({"", "Недостаточно загрязнения для скорости ×", tostring(new_M),
                    ". Нужно ещё ", tostring(diff)})
      return
    end
  elseif diff < 0 then
    pcall(function()
      player.insert{name = shared.items.pollution, count = -diff}
    end)
  end

  speeds[player_index] = new_M

  local head = q.tasks[1]
  if head and not head.paused then
    if not head.next_tick then
      head.next_tick = game.tick + interval_ticks(head, new_M)
    else
      local now = game.tick
      local remaining = head.next_tick - now
      if remaining > 0 then
        local old_iv = interval_ticks(head, old_M)
        local new_iv = interval_ticks(head, new_M)
        local scaled = math.max(1, math.floor(remaining * new_iv / old_iv))
        head.next_tick = now + scaled
      else
        head.next_tick = now
      end
    end
  end

  player.print({"", "Скорость производства: ×", tostring(new_M)})
  M.rebuild_gui(player)
end

local function spawn_unit(task)
  local surface = game.surfaces[task.surface_index]
  if not (surface and surface.valid) then return false end
  
  local pos = surface.find_non_colliding_position(task.unit_name, task.pos, 10, 0.5)
  if not pos then
    pos = surface.find_non_colliding_position(task.unit_name, task.pos, 50, 1.0)
  end
  if not pos then
    pos = { x = task.pos.x + math.random(-10, 10), y = task.pos.y + math.random(-10, 10) }
  end

  local unit
  local ok, err = pcall(function()
    unit = surface.create_entity{
      name = task.unit_name,
      position = pos,
      force = Force.get_hive(),
      raise_built = false
    }
  end)
  
  if not (unit and unit.valid) then
    log("[PQ] Failed to spawn " .. tostring(task.unit_name) .. " at " .. tostring(pos.x) .. "," .. tostring(pos.y) .. ". Error: " .. tostring(err))
    return false
  end

  pcall(function()
    remote.call("unit_control", "register_unit", unit)
  end)

  local rally = Rally.get_rally_for_building(task.entity)
  if rally and rally.surface_index == task.surface_index then
    local cmd = unit.commandable
    if cmd then
      pcall(function()
        cmd.set_command{
          type        = defines.command.go_to_location,
          destination = {x = rally.x, y = rally.y},
          radius      = 3,
          distraction = defines.distraction.none,
        }
      end)
    end
  end

  if unit.name == "hm-destroyer-small"
     or unit.name == "hm-destroyer-medium"
     or unit.name == "hm-destroyer-big" then
    pcall(function()
      DestroyerTail.spawn_tail(unit)
    end)
  end

  return true
end

local function perform_upgrade(task)
  local surface = game.surfaces[task.surface_index]
  if not (surface and surface.valid) then return false end
  local consume = task.upgrade_consume or 1
  local create  = task.upgrade_create  or 1
  local found = surface.find_entities_filtered{
    position = task.pos, radius = 30,
    force = Force.get_hive(), name = task.from_name
  }
  if not found or #found < consume then return false end

  local victim_positions = {}
  for i = 1, consume do
    local victim = found[i]
    if victim and victim.valid then
      victim_positions[#victim_positions + 1] = victim.position
      victim.destroy()
    end
  end
  if #victim_positions < consume then return false end

  for i = 1, create do
    local pos = victim_positions[((i - 1) % #victim_positions) + 1]
    local new_unit = surface.create_entity{
      name = task.unit_name,
      position = pos,
      force = Force.get_hive(),
      raise_built = false
    }
    if new_unit and new_unit.valid then
      pcall(function()
        remote.call("unit_control", "register_unit", new_unit)
      end)
      if new_unit.name == "hm-destroyer-small"
         or new_unit.name == "hm-destroyer-medium"
         or new_unit.name == "hm-destroyer-big" then
        pcall(function()
          DestroyerTail.spawn_tail(new_unit)
        end)
      end
    end
  end
  return true
end

local gui_tick_counter = 0

function M.tick()
  local q_table = get_queues()
  for player_index, q in pairs(q_table) do
    local player = game.get_player(player_index)
    if player and player.valid then
      local mult = M.get_speed(player_index)
      local task = q.tasks[1]
      if task and not task.paused then
        if not task.next_tick then
          task.next_tick = game.tick + interval_ticks(task, mult)
        end
        if game.tick >= task.next_tick then
          local building = task.entity
          if not (building and building.valid) then
            refund_task(player, task)
            table.remove(q.tasks, 1)
            local new_head = q.tasks[1]
            if new_head then
              new_head.next_tick = game.tick + interval_ticks(new_head, mult)
            end
            M.rebuild_gui(player)
          else
            local ok
            if task.kind == "recruit" then
              ok = spawn_unit(task)
            elseif task.kind == "upgrade" then
              ok = perform_upgrade(task)
            end
            
            if ok then
              task.count_remaining = task.count_remaining - 1
              if task.count_remaining <= 0 then
                table.remove(q.tasks, 1)
                local new_head = q.tasks[1]
                if new_head then
                  new_head.next_tick = game.tick + interval_ticks(new_head, mult)
                end
              else
                task.next_tick = game.tick + interval_ticks(task, mult)
              end
              M.rebuild_gui(player)
            else
              -- Если спавн провалился, отменяем задачу с возвратом
              player.print({"", "Ошибка производства: не удалось создать ", {"entity-name." .. task.unit_name}, ". Задача отменена."})
              refund_task(player, task)
              table.remove(q.tasks, 1)
              local new_head = q.tasks[1]
              if new_head then
                new_head.next_tick = game.tick + interval_ticks(new_head, mult)
              end
              M.rebuild_gui(player)
            end
          end
        end
      end
    end
  end

  gui_tick_counter = gui_tick_counter + 1
  if gui_tick_counter >= GUI_REFRESH_INTERVAL then
    gui_tick_counter = 0
    for player_index, _ in pairs(q_table) do
      local player = game.get_player(player_index)
      if player and player.valid then
        M.refresh_gui_values(player)
      end
    end
  end
end

local function task_sprite(task)
  local proto = prototypes.entity[task.unit_name]
  if not proto then return nil end

  local ok, icons = pcall(function() return proto.icons end)
  if ok and type(icons) == "table" and icons[1] then
    local ok2, entry = pcall(function() return icons[1] end)
    if ok2 and type(entry) == "table" then
      local ok3, icon = pcall(function() return entry.icon end)
      if ok3 and icon then return icon end
    end
  end

  local ok4, ic = pcall(function() return proto.icon end)
  if ok4 and ic then return ic end

  return nil
end

local function format_time(seconds)
  if seconds <= 0 then return "0с" end
  if seconds < 60 then return tostring(seconds) .. "с" end
  local m = math.floor(seconds / 60)
  local s = seconds % 60
  if s == 0 then return tostring(m) .. "м" end
  return tostring(m) .. "м " .. tostring(s) .. "с"
end

local function task_caption(task)
  local done = task.count_total - task.count_remaining
  return {"", {"entity-name." .. task.unit_name}, "  ", tostring(done), "/", tostring(task.count_total)}
end

local function task_progress(task, mult)
  if task.paused then return 0 end
  if not task.next_tick then return 0 end
  local iv = interval_ticks(task, mult)
  local remaining_ticks = task.next_tick - game.tick
  if remaining_ticks < 0 then remaining_ticks = 0 end
  local progress = 1 - (remaining_ticks / iv)
  if progress < 0 then progress = 0 end
  if progress > 1 then progress = 1 end
  return progress
end

local function task_remaining_seconds(task, mult)
  if task.paused then return -1 end
  if not task.next_tick then return 0 end
  local remaining_ticks = task.next_tick - game.tick
  if remaining_ticks < 0 then remaining_ticks = 0 end
  return math.ceil(remaining_ticks / 60)
end

local function queue_all_paused(q)
  if #q.tasks == 0 then return false end
  for _, task in ipairs(q.tasks) do
    if not task.paused then return false end
  end
  return true
end

local function find_child(root, name)
  if not (root and root.valid) then return nil end
  if root.name == name then return root end
  for _, child in pairs(root.children) do
    if child and child.valid then
      local found = find_child(child, name)
      if found then return found end
    end
  end
  return nil
end

function M.rebuild_gui(player)
  if not (player and player.valid) then return end
  if not State.get().joined_players[player.index] then
    local g = player.gui.left[GUI_NAME]
    if g and g.valid then g.destroy() end
    return
  end

  local q = get_queue(player.index)
  local existing = player.gui.left[GUI_NAME]

  if #q.tasks == 0 then
    if existing and existing.valid then existing.destroy() end
    return
  end

  local frame
  if existing and existing.valid then
    frame = existing
    frame.clear()
  else
    frame = player.gui.left.add{
      type = "frame", name = GUI_NAME,
      direction = "vertical", caption = "Производство"
    }
  end
  frame.style.minimal_width = 380

  local mult = M.get_speed(player.index)
  local all_paused = queue_all_paused(q)
  local header_flow = frame.add{type = "flow", direction = "horizontal"}
  local pause_all_btn = header_flow.add{
    type = "button",
    name = "hm-prod-pause-all",
    caption = all_paused and ">> Возобновить" or "|| Пауза всё"
  }
  pause_all_btn.style.minimal_width = 140
  local clear_btn = header_flow.add{
    type = "button",
    name = "hm-prod-clear",
    caption = "X Очистить"
  }
  local spacer = header_flow.add{type = "empty-widget", name = "hm-prod-spacer"}
  spacer.style.horizontally_stretchable = true
  local speed_btn = header_flow.add{
    type = "button",
    name = "hm-prod-speed",
    caption = "×" .. tostring(mult)
  }
  speed_btn.tooltip = "Скорость производства (клик — следующий пресет ×1..×5)"
  speed_btn.style.minimal_width = 50

  frame.add{type = "line"}

  local max_shown = 8
  for i, task in ipairs(q.tasks) do
    if i > max_shown then
      frame.add{type = "label", caption = "… и ещё " .. tostring(#q.tasks - max_shown)}
      break
    end

    local row = frame.add{type = "flow", direction = "horizontal", name = "hm-prod-row-" .. i}
    row.style.vertical_align = "center"

    local sprite = task_sprite(task)
    if sprite then
      local ok, icon_btn = pcall(function()
        return row.add{type = "sprite-button", name = "hm-prod-icon-" .. i,
                       sprite = sprite, number = task.count_remaining}
      end)
      if ok and icon_btn and icon_btn.valid then
        icon_btn.style.width = 36
        icon_btn.style.height = 36
        icon_btn.enabled = false
      else
        local lbl = row.add{type = "label", name = "hm-prod-icon-" .. i,
                            caption = tostring(task.count_remaining)}
        lbl.style.minimal_width = 36
      end
    else
      local lbl = row.add{type = "label", name = "hm-prod-icon-" .. i,
                          caption = tostring(task.count_remaining)}
      lbl.style.minimal_width = 36
    end

    local caption = row.add{type = "label", name = "hm-prod-cap-" .. i, caption = task_caption(task)}
    caption.style.minimal_width = 140

    local secs = task_remaining_seconds(task, mult)
    local time_text = task.paused and "пауза" or format_time(secs)
    local time_lbl = row.add{type = "label", name = "hm-prod-time-" .. i, caption = time_text}
    time_lbl.style.minimal_width = 60

    local pause_btn = row.add{
      type = "button",
      name = "hm-prod-task-pause-" .. i,
      caption = task.paused and ">>" or "||"
    }
    pause_btn.tooltip = task.paused and "Возобновить" or "Пауза"
    pause_btn.style.width = 36
    pause_btn.style.height = 28

    local cancel_btn = row.add{
      type = "button",
      name = "hm-prod-task-cancel-" .. i,
      caption = "X"
    }
    cancel_btn.tooltip = "Отменить (возврат 100%)"
    cancel_btn.style.width = 36
    cancel_btn.style.height = 28

    local bar = frame.add{
      type = "progressbar",
      name = "hm-prod-bar-" .. i,
      value = task_progress(task, mult)
    }
    bar.style.width = 340
    bar.style.height = 8

    if i < #q.tasks and i < max_shown then
      local sep = frame.add{type = "line"}
      sep.style.top_margin = 2
      sep.style.bottom_margin = 2
    end
  end
end

function M.refresh_gui_values(player)
  if not (player and player.valid) then return end
  local q = get_queue(player.index)
  local frame = player.gui.left[GUI_NAME]
  if not (frame and frame.valid) then return end

  local mult = M.get_speed(player.index)

  local all_paused = queue_all_paused(q)
  local pause_all_btn = find_child(frame, "hm-prod-pause-all")
  if pause_all_btn and pause_all_btn.valid then
    local new_cap = all_paused and ">> Возобновить" or "|| Пауза всё"
    pcall(function()
      if pause_all_btn.caption ~= new_cap then pause_all_btn.caption = new_cap end
    end)
  end

  local speed_btn = find_child(frame, "hm-prod-speed")
  if speed_btn and speed_btn.valid then
    local new_cap = "×" .. tostring(mult)
    pcall(function()
      if speed_btn.caption ~= new_cap then speed_btn.caption = new_cap end
    end)
  end

  for i, task in ipairs(q.tasks) do
    local time_lbl = find_child(frame, "hm-prod-time-" .. i)
    if time_lbl and time_lbl.valid then
      local new_text = task.paused and "пауза" or format_time(task_remaining_seconds(task, mult))
      pcall(function()
        if time_lbl.caption ~= new_text then time_lbl.caption = new_text end
      end)
    end

    local icon = find_child(frame, "hm-prod-icon-" .. i)
    if icon and icon.valid then
      if icon.type == "sprite-button" then
        pcall(function()
          if icon.number ~= task.count_remaining then
            icon.number = task.count_remaining
          end
        end)
      elseif icon.type == "label" then
        pcall(function()
          local txt = tostring(task.count_remaining)
          if icon.caption ~= txt then icon.caption = txt end
        end)
      end
    end

    local bar = find_child(frame, "hm-prod-bar-" .. i)
    if bar and bar.valid then
      pcall(function() bar.value = task_progress(task, mult) end)
    end

    local pause_btn = find_child(frame, "hm-prod-task-pause-" .. i)
    if pause_btn and pause_btn.valid then
      local new_cap = task.paused and ">>" or "||"
      pcall(function()
        if pause_btn.caption ~= new_cap then pause_btn.caption = new_cap end
      end)
    end
  end
end

function M.update_gui(player)
  M.rebuild_gui(player)
end

return M
