local M = {}

local SUMMON_COOLDOWN = 300 * 60  -- 5 минут перезарядка
local SUMMON_DURATION = 120 * 60  -- 2 минуты жизни
local GUI_NAME = "hm-summon-flow"
local BTN_NAME = "hm-summon-btn"
local TECH_NAME = "hm-destroyer"

local function get_storage()
  storage.his_summon = storage.his_summon or { cooldowns = {}, active_entities = {} }
  return storage.his_summon
end

local function get_cooldown_left(player_index)
  local st = get_storage()
  local last_use = st.cooldowns[player_index] or 0
  local diff = (last_use + SUMMON_COOLDOWN) - game.tick
  if diff < 0 then return 0 end
  return diff
end

local function update_gui(player)
  local st = get_storage()
  if not (player and player.valid) then return end
  if player.force.name ~= "hivemind" then return end

  -- Удаляем старые фреймы, если они остались от прошлых версий
  local old_screen = player.gui.screen[GUI_NAME]
  if old_screen then old_screen.destroy() end
  local old_flow = player.gui.top[GUI_NAME]
  if old_flow then old_flow.destroy() end

  -- Ищем тот самый флоу, где находятся лейблы (загрязнение, наука, кусаки)
  local flow = player.gui.top["hm-pollution-flow"]
  if not flow then
    return -- Ждём, пока labels.lua создаст лейблы
  end

  local btn = flow[BTN_NAME]
  if not btn then
    btn = flow.add{
      type    = "sprite-button",
      name    = BTN_NAME,
      sprite  = "hm-demolisher-icon",
      style   = "slot_button",
      tooltip = {"gui.hm-summon-tooltip"},
    }
    -- Добавляем отступ слева, чтобы кнопка не прилипала к числу кусак
    btn.style.left_margin = 15
  end

  -- Проверка технологии
  local has_tech = player.force.technologies[TECH_NAME] and player.force.technologies[TECH_NAME].researched
  
  if not has_tech then
    btn.enabled = false
    btn.number  = nil
    btn.tooltip = {"gui.hm-summon-need-tech"}
    return
  end

  local left = get_cooldown_left(player.index)
  local is_active = false
  for _, data in pairs(st.active_entities) do
    if data.entity and data.entity.valid and data.player_index == player.index then
      is_active = true
      break
    end
  end

  if left > 0 then
    btn.enabled = false
    btn.number  = math.ceil(left / 60)
    btn.tooltip = {"gui.hm-summon-cooldown"}
  elseif is_active then
    btn.enabled = false
    btn.number  = nil
    btn.tooltip = {"gui.hm-summon-active"}
  else
    btn.enabled = true
    btn.number  = nil
    btn.tooltip = {"gui.hm-summon-tooltip"}
  end
end

function M.tick()
  if game.tick % 10 ~= 0 then return end
  
  for _, player in pairs(game.connected_players) do
    update_gui(player)
  end

  local st = get_storage()
  if not next(st.active_entities) then return end

  local to_remove
  for unit_number, data in pairs(st.active_entities) do
    local entity  = data.entity
    local surface = data.surface
    
    if not (entity and entity.valid) then
      to_remove = to_remove or {}
      to_remove[#to_remove + 1] = unit_number
    elseif game.tick >= data.expire_tick then
      for _ = 1, 40 do
        surface.create_trivial_smoke{
          name     = "smoke-fast",
          position = { entity.position.x + math.random(-5, 5), entity.position.y + math.random(-5, 5) }
        }
      end
      
      pcall(function()
        surface.play_sound{
          path     = "__space-age__/sound/enemies/demolisher/demolisher-death-1.ogg",
          position = entity.position,
        }
      end)
      
      entity.destroy({raise_destroy = false})
      to_remove = to_remove or {}
      to_remove[#to_remove + 1] = unit_number
    end
  end

  if to_remove then
    for _, k in ipairs(to_remove) do
      st.active_entities[k] = nil
    end
  end
end

function M.on_hotkey(event)
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end
  M.try_summon(player, event.cursor_position)
end

function M.on_gui_click(event)
  if event.element and event.element.valid and event.element.name == BTN_NAME then
    local player = game.get_player(event.player_index)
    if player and player.valid then
      M.try_summon(player, player.position)
    end
  end
end

function M.try_summon(player, pos)
  if not pos then return end
  local surface = player.surface
  local st      = get_storage()
  
  local has_tech = player.force.technologies[TECH_NAME] and player.force.technologies[TECH_NAME].researched
  if not has_tech then
    player.print({"gui.hm-summon-need-tech"})
    return
  end

  if get_cooldown_left(player.index) > 0 then
    player.print({"gui.hm-summon-cooldown"})
    return
  end

  for _, data in pairs(st.active_entities) do
    if data.entity and data.entity.valid and data.player_index == player.index then
      player.print({"gui.hm-summon-active"})
      return
    end
  end

  for _ = 1, 50 do
    surface.create_trivial_smoke{
      name     = "smoke-fast",
      position = { pos.x + math.random(-8, 8), pos.y + math.random(-8, 8) }
    }
  end
  
  pcall(function()
    player.play_sound{
      path     = "__space-age__/sound/enemies/demolisher/demolisher-roar-1.ogg",
      position = pos,
    }
  end)

  local spawn_pos = surface.find_non_colliding_position("small-demolisher", pos, 10, 1.0) or pos
  local demolisher = surface.create_entity{
    name        = "small-demolisher",
    position    = spawn_pos,
    force       = player.force,
    raise_built = true,
  }
  
  if demolisher and demolisher.valid then
    st.cooldowns[player.index] = game.tick
    st.active_entities[demolisher.unit_number] = {
      entity       = demolisher,
      player_index = player.index,
      expire_tick  = game.tick + SUMMON_DURATION,
      surface      = surface,
    }
    player.print({"gui.hm-summon-success"})
  end
end

function M.on_init()
  storage.his_summon = { cooldowns = {}, active_entities = {} }
end

function M.on_configuration_changed()
  M.on_init()
end

return M
