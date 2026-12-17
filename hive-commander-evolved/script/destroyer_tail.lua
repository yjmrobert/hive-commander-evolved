-- Змейка + skin-частицы между сегментами + разрушение ландшафта + звуки.

local M = {}

local TICK_INTERVAL      = 1
local HEAD_TRAIL_LEN     = 800
local SMOOTH_HEAD_RATE   = 0.012
local PACIFY_INTERVAL    = 15
local TRAIL_STEP_INITIAL = 0.1
local TRAIL_MIN_MOVE_SQ  = 0.00000025
local SEG_MOVE_MIN_SQ    = 0.00000025
local SEG_SMOOTH_ALPHA   = 0.55

local LAYOUT = {
  small  = { gap = 2.0, segments = 5, tails = 1 },
  medium = { gap = 2.6, segments = 7, tails = 1 },
  big    = { gap = 3.2, segments = 9, tails = 2 },
}

local TIER_NAME = {
  small  = "hm-destroyer-small",
  medium = "hm-destroyer-medium",
  big    = "hm-destroyer-big",
}

local BREAK_INTERVAL = 6
local HEAD_RADIUS    = 4.5

local STOP_COMMAND = { type = defines.command.stop, ticks_to_wait = 60 * 60 * 60 * 24 }

local function get_state()
  storage.destroyer_tails = storage.destroyer_tails or {}
  return storage.destroyer_tails
end

local function wrap_diff(target, current)
  local d = target - current
  while d >  0.5 do d = d - 1 end
  while d < -0.5 do d = d + 1 end
  return d
end

local function orientation_towards(from, to)
  local dx = to.x - from.x
  local dy = to.y - from.y
  if dx == 0 and dy == 0 then return nil end
  local angle = math.atan2(dy, dx) + math.pi * 0.5
  local norm  = angle / (math.pi * 2)
  if norm < 0 then norm = norm + 1 end
  return norm
end

local function smooth_towards(current, target, rate)
  if target == nil then return current end
  local d = wrap_diff(target, current)
  if math.abs(d) < rate then return target end
  return (current + (d > 0 and rate or -rate)) % 1
end

local function safe_create(surface, name, target_pos, force)
  local pos = surface.find_non_colliding_position(name, target_pos, 5, 0.5)
    or surface.find_non_colliding_position(name, target_pos, 15, 1.0)
  if not pos then return nil end
  return surface.create_entity{ name = name, position = pos, force = force, raise_built = false }
end

local function is_hive_building(name)
  return name == "hm-hive" or name == "hm-hive-node" or name == "hm-hive-lab"
      or name == "hm-chemical-hive" or name == "hm-hive-barracks"
      or name == "hm-mutation-altar" or name == "hm-toxic-growth"
      or name == "hm-hive-storage" or name == "hm-hive-worker"
      or name == "his-space-hive"
end

local function is_own_segment(name)
  return name:find("hm%-destroyer") ~= nil
end

local function hard_stop(entity)
  if not (entity and entity.valid) then return end
  pcall(function()
    if entity.commandable then entity.commandable.set_command(STOP_COMMAND) end
    entity.speed = 0
  end)
end

local function pacify_head(head)
  if not (head and head.valid) then return end
  local cmd = head.commandable and head.commandable.command
  if not cmd or cmd.type == defines.command.wander then
    pcall(function()
      head.commandable.set_command{ type = defines.command.stop, ticks_to_wait = 60 * 60 * 60 }
    end)
  end
end

local function smooth_head_orientation(head)
  if not (head and head.valid) then return end
  local cmd = head.commandable and head.commandable.command
  local target
  if cmd and cmd.destination then
    target = orientation_towards(head.position, cmd.destination)
  elseif cmd and cmd.target and cmd.target.valid then
    target = orientation_towards(head.position, cmd.target.position)
  else
    return
  end
  head.orientation = smooth_towards(head.orientation or target, target, SMOOTH_HEAD_RATE)
end

local function ema(prev, raw, alpha)
  if not prev then return {x = raw.x, y = raw.y} end
  return { x = prev.x * (1 - alpha) + raw.x * alpha,
           y = prev.y * (1 - alpha) + raw.y * alpha }
end

local function push_trail(rec, pos)
  local last = rec.trail[1]
  if last then
    local dx, dy = pos.x - last.x, pos.y - last.y
    if dx * dx + dy * dy < TRAIL_MIN_MOVE_SQ then return end
  end
  table.insert(rec.trail, 1, {x = pos.x, y = pos.y})
  while #rec.trail > HEAD_TRAIL_LEN do table.remove(rec.trail) end
end

local function point_on_trail(trail, dist)
  if #trail < 2 then return trail[1] or {x = 0, y = 0} end
  local acc = 0
  for i = 2, #trail do
    local p = trail[i]
    local q = trail[i - 1]
    local dx, dy = p.x - q.x, p.y - q.y
    local d = math.sqrt(dx * dx + dy * dy)
    if d > 0.0001 then
      if acc + d >= dist then
        local t = (dist - acc) / d
        return {x = q.x + dx * t, y = q.y + dy * t}
      end
      acc = acc + d
    end
  end
  local last = trail[#trail]
  local prev = trail[#trail - 1] or last
  local dx, dy = last.x - prev.x, last.y - prev.y
  local d = math.sqrt(dx * dx + dy * dy)
  if d < 0.0001 then return last end
  local remain = dist - acc
  return {x = last.x + dx / d * remain, y = last.y + dy / d * remain}
end

-- Skin-заплатки: рисуем несколько кадров между соседними звеньями.
-- Чёрные линии между сегментами.
local function draw_connectors(rec)
  local head = rec.head
  if not (head and head.valid) then return end
  local surface = head.surface
  local prev_pos = head.position

  for _, item in ipairs(rec.list or {}) do
    local seg = item.entity
    if seg and seg.valid then
      local cur = seg.position
      rendering.draw_line{
        color          = {r = 0.04, g = 0.02, b = 0.04, a = 1.0},
        width          = 54,
        from           = prev_pos,
        to             = cur,
        surface        = surface,
        render_layer   = "object-under",
        time_to_live   = 3,
        draw_on_ground = true,
      }
      prev_pos = cur
    end
  end
end

-- ============================================
-- Публичное API
-- ============================================

function M.spawn_tail(head)
  if not (head and head.valid) then return end

  local tier
  for k, name in pairs(TIER_NAME) do
    if head.name == name then tier = k; break end
  end
  if not tier then return end

  local layout = LAYOUT[tier]
  local suffix = "-" .. tier
  local surface = head.surface
  local force   = head.force
  local px, py  = head.position.x, head.position.y
  local list = {}

  local ori = head.orientation or 0
  local a   = ori * math.pi * 2
  local fx  = math.sin(a)
  local fy  = -math.cos(a)

  for i = 1, layout.segments do
    local target = {x = px - fx * i * layout.gap, y = py - fy * i * layout.gap}
    local name = "hm-destroyer-segment" .. suffix .. "-" .. i
    local e = safe_create(surface, name, target, force)
    if e and e.valid then
      hard_stop(e)
      e.orientation = ori
      list[#list + 1] = {entity = e, orientation = ori, pos = {x = target.x, y = target.y},
                         smooth_pos = {x = target.x, y = target.y}}
    end
  end

  for i = 1, layout.tails do
    local abs_i = layout.segments + i
    local target = {x = px - fx * abs_i * layout.gap, y = py - fy * abs_i * layout.gap}
    local name = "hm-destroyer-tail" .. suffix .. "-" .. i
    local e = safe_create(surface, name, target, force)
    if e and e.valid then
      hard_stop(e)
      e.orientation = ori
      list[#list + 1] = {entity = e, orientation = ori, pos = {x = target.x, y = target.y},
                         smooth_pos = {x = target.x, y = target.y}}
    end
  end

  local trail = {}
  local needed = (layout.segments + layout.tails + 2) * layout.gap + 4
  local count  = math.max(HEAD_TRAIL_LEN, math.ceil(needed / TRAIL_STEP_INITIAL) + 4)
  for i = 0, count - 1 do
    trail[#trail + 1] = { x = px - fx * i * TRAIL_STEP_INITIAL,
                          y = py - fy * i * TRAIL_STEP_INITIAL }
  end

  get_state()[head] = {
    head = head, list = list, gap = layout.gap, trail = trail,
    last_head_pos = {x = px, y = py},
  }
  log("[DT] spawned " .. #list .. " for " .. head.name)
end

function M.cleanup(head)
  local state = get_state()
  local rec = state[head]
  if not rec then
    for k, v in pairs(state) do
      if v.head and v.head.valid and v.head == head then
        rec = v; state[k] = nil; break
      end
    end
  else
    state[head] = nil
  end
  if rec then
    for _, item in ipairs(rec.list or {}) do
      local e = item.entity
      if e and e.valid then e.destroy({raise_destroy = false}) end
    end
  end
end

-- Разрушение ландшафта + частицы при разрушении.
function M.break_terrain()
  if game.tick % BREAK_INTERVAL ~= 0 then return end
  local state = get_state()
  if not next(state) then return end

  for _, rec in pairs(state) do
    local head = rec.head
    if head and head.valid then
      local surface = head.surface
      local pos = head.position
      
      -- Радиус 6: достаточно для скалы, но не слишком далеко
      local area = {{pos.x - 2, pos.y - 2}, {pos.x + 2, pos.y + 2}}

      -- 1. Ломаем скалы (только через destroy и с эффектом пыли)
      local cliffs = surface.find_entities_filtered{ area = area, type = "cliff" }
      for _, c in pairs(cliffs) do
        if c.valid then
          surface.create_trivial_smoke{ name = "smoke-fast", position = c.position }
          c.destroy({raise_destroy = true})
        end
      end

      -- 2. Ломаем деревья и камни
      local naturals = surface.find_entities_filtered{
        area = area, type = {"tree", "simple-entity"},
      }
      for _, e in pairs(naturals) do
        if e.valid and e ~= head
           and not is_own_segment(e.name)
           and not is_hive_building(e.name) then
          surface.create_trivial_smoke{ name = "smoke-fast", position = e.position }
          e.die(head.force)
        end
      end

      -- 3. Давим юнитов под собой
      local units = surface.find_entities_filtered{
        area = area, type = {"unit", "spider-unit"},
      }
      for _, u in pairs(units) do
        if u.valid and u ~= head and not is_own_segment(u.name) then
          u.die(head.force)
        end
      end
    end
  end
end

function M.tick()
  if game.tick % TICK_INTERVAL ~= 0 then return end
  local state = get_state()
  if not next(state) then return end

  local pacify = (game.tick % PACIFY_INTERVAL == 0)

  local to_remove
  for key, rec in pairs(state) do
    local head = rec.head
    if not (head and head.valid) then
      for _, item in ipairs(rec.list or {}) do
        local e = item.entity
        if e and e.valid then e.destroy({raise_destroy = false}) end
      end
      to_remove = to_remove or {}
      to_remove[#to_remove + 1] = key
    else
      if pacify then pacify_head(head) end
      smooth_head_orientation(head)

      for _, item in ipairs(rec.list or {}) do
        local seg = item.entity
        if seg and seg.valid then hard_stop(seg) end
      end

      local hp = head.position
      push_trail(rec, hp)

      local gap = rec.gap or 2.0
      for i, item in ipairs(rec.list or {}) do
        local seg = item.entity
        if seg and seg.valid then
          local dist = i * gap
          local target_pos = point_on_trail(rec.trail, dist)
          if target_pos then
            item.smooth_pos = ema(item.smooth_pos, target_pos, SEG_SMOOTH_ALPHA)
            local pos = item.smooth_pos
            local old_pos = item.pos or {x = 0, y = 0}
            local pdx, pdy = pos.x - old_pos.x, pos.y - old_pos.y
            if (pdx * pdx + pdy * pdy) > SEG_MOVE_MIN_SQ then
              seg.teleport(pos)
              item.pos = {x = pos.x, y = pos.y}

              local ahead_pos
              if i == 1 then ahead_pos = hp
              else
                local prev_item = rec.list[i - 1]
                local prev_seg = prev_item and prev_item.entity
                if prev_seg and prev_seg.valid then ahead_pos = prev_seg.position end
              end

              if ahead_pos then
                local target_ori = orientation_towards(pos, ahead_pos)
                if target_ori then
                  item.orientation = target_ori
                  seg.orientation = target_ori
                end
              end
            end
          end
        end
      end
    end
  end

  if to_remove then
    for _, k in ipairs(to_remove) do state[k] = nil end
  end

  -- Skin-заплатки поверх чёрного.
  for _, rec in pairs(get_state()) do
    if rec.head and rec.head.valid then draw_connectors(rec) end
  end
end

-- Регистрируем ВСЕ сегменты и хвосты как невыделяемые в Unit Control.
function M.register_unselectable()
  pcall(function()
    for name, proto in pairs(prototypes.entity) do
      if name:find("^hm%-destroyer%-segment") or name:find("^hm%-destroyer%-tail") then
        remote.call("unit_control", "register_unit_unselectable", name)
      end
    end
  end)
end

function M.on_init()
  storage.destroyer_tails = {}
  M.register_unselectable()
end

function M.on_configuration_changed()
  M.on_init()
end

return M
