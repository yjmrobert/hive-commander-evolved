local shared    = require("shared")
local State     = require("script.state")
local Force     = require("script.force")
local Hive      = require("script.hive")
local Cost      = require("script.cost")
local Workers   = require("script.workers")
local Anchor    = require("script.anchor")
local Network   = require("script.network")
local Guidance  = require("script.guidance")
local Economy   = require("script.economy")

local M = {}

-- ============================================
-- Правило: hm-здания только на слизи улья.
-- Исключения: улей, узлы улья.
-- ============================================
local CREEP_EXCEPTIONS =
{
  [shared.entities.hive]           = true,
  [shared.entities.hive_node]      = true,
  [shared.entities.extractor]      = true,
}

-- Hive In Space: какой his-* подчиняется правилу слизи.
local HIS_CREEP_GATED = {
  ["his-spore-rocket"] = true,
}

local function is_on_creep(entity)
  if not (entity and entity.valid) then return false end
  local pos = entity.position
  local tile = entity.surface.get_tile(math.floor(pos.x), math.floor(pos.y))
  return tile and tile.valid and tile.name == shared.creep_tile
end

local function creep_rule_enabled()
  if not settings or not settings.startup then return false end
  local s = settings.startup["hm-require-creep-for-builds"]
  return s and s.value == true
end

local OBSTRUCTION_TYPES = {"tree", "cliff", "simple-entity"}

local function placement_obstructed(entity)
  if not (entity and entity.valid) then return false end
  local found = entity.surface.find_entities_filtered{area = entity.bounding_box, type = OBSTRUCTION_TYPES}
  local obstructed = false
  local hive_force = Force.get_hive()
  for _, e in pairs(found) do
    if e ~= entity and e.valid then
      obstructed = true
      if e.to_be_deconstructed() then
        if hive_force then e.cancel_deconstruction(hive_force) end
        e.cancel_deconstruction(e.force)
      end
    end
  end
  return obstructed
end

local function placed_entity_item(entity_name)
  if shared.ghost_items[entity_name] then return shared.ghost_items[entity_name] end
  if entity_name == shared.entities.hive                then return shared.items.hive                end
  if entity_name == shared.entities.hive_node           then return shared.items.hive_node           end
  if entity_name == shared.entities.hive_lab            then return shared.items.hive_lab            end
  if entity_name == shared.entities.extractor           then return shared.items.extractor           end
  if entity_name == shared.entities.toxic_growth        then return shared.items.toxic_growth        end
  if entity_name == shared.entities.pollution_generator then return shared.items.pollution_generator end
  if entity_name == shared.entities.hive_barracks       then return shared.items.hive_barracks       end
  if entity_name == shared.entities.mutation_altar      then return shared.items.mutation_altar      end
  return nil
end

local function tech_for_ghost(ghost_name)
  if ghost_name == shared.entities.hive_node             then return shared.technologies.hive_spawners end
  if ghost_name == shared.entities.hive_lab              then return shared.technologies.hive_labs end
  if ghost_name == shared.entities.extractor             then return shared.technologies.hive_labs end
  return nil
end

local function price_of(entity_name)
  return Cost.build_cost(entity_name)
end

local function is_free(price)
  return (price.minerals or 0) <= 0 and (price.gas or 0) <= 0
end

local function proxy_info(entity_name)
  for _, tier in pairs(shared.worm_tiers) do
    if entity_name == shared.worm[tier].ghost then
      return shared.worm[tier].real, price_of(entity_name)
    end
  end
  return nil, nil
end

local function swap_proxy_for_real(entity, real_name, real_force)
  if not (entity and entity.valid) then return end
  local pos = {x = entity.position.x, y = entity.position.y}
  local surface = entity.surface
  entity.destroy()
  if not prototypes.entity[real_name] then return end
  surface.create_entity{name = real_name, position = pos, force = real_force, raise_built = true}
end

-- Возврат предмета игроку (используется при отказе).
local function refund(player_index, item_name)
  if not (player_index and item_name) then return end
  Cost.refund_player_item(player_index, item_name)
end

local function notify(player_index, msg)
  if not player_index then return end
  local p = game.get_player(player_index)
  if p and p.valid then p.print(msg) end
end

local function charge_and_ghostify(entity, player_index)
  local entity_name = entity.name
  local position    = {x = entity.position.x, y = entity.position.y}
  local surface     = entity.surface
  local force       = entity.force
  entity.destroy()
  local ghost = surface.create_entity{
    name        = "entity-ghost",
    inner_name  = entity_name,
    position    = position,
    force       = force,
    raise_built = false
  }
  if ghost and ghost.valid then
    Workers.queue(ghost, player_index)
  end
end

-- ============================================================
-- ОБРАБОТКА GHOST-ПОСТАНОВКИ (Shift+LMB / drag)
-- Списывает pollution + проверяет правило слизи.
-- ============================================================
-- Placing a ghost uses up no item, so a refused ghost refunds none.
local function fulfill_ghost(ghost, player_index)
  if not (ghost and ghost.valid) then return end
  local ghost_name = ghost.ghost_name
  if not ghost_name then return end

  local is_his = ghost_name:sub(1, 4) == "his-"
  local is_his_creep_gated = HIS_CREEP_GATED[ghost_name] == true

  -- 1. Проверка технологии.
  local rt = tech_for_ghost(ghost_name)
  if rt then
    local tech = ghost.force.technologies[rt]
    if not (tech and tech.researched) then
      notify(player_index, {"message.hm-tech-required"})
      ghost.destroy()
      return
    end
  end

  -- 2. Проверка слизи (та же логика, что и для прямой постановки).
  if creep_rule_enabled()
     and not CREEP_EXCEPTIONS[ghost_name]
     and (not is_his or is_his_creep_gated)
     and not is_on_creep(ghost) then
    notify(player_index, {"message.hm-build-needs-creep"})
    ghost.destroy()
    return
  end

  -- 3. his-* без правил слизи (Космо-улей) — Hive In Space сам справится.
  if is_his and not is_his_creep_gated then
    Workers.queue(ghost, player_index)
    return
  end

  -- 4. Проверка препятствий.
  if placement_obstructed(ghost) then
    notify(player_index, {"message.hm-placement-obstructed"})
    ghost.destroy()
    return
  end

  -- An Extractor only works on a gas vent.
  if ghost_name == shared.entities.extractor and not Economy.on_vent(ghost) then
    notify(player_index, {"message.hm-extractor-needs-vent"})
    ghost.destroy()
    return
  end

  -- 5. Charge minerals and gas.
  local cost = price_of(ghost_name)
  if not is_free(cost) then
    local ok, reason, info = Cost.consume(ghost.surface, ghost.position, cost, 0)
    if not ok then
      Cost.print_charge_failure(player_index, reason, info)
      ghost.destroy()
      return
    end
  end

  -- 6. Всё ок — очередь воркера.
  Workers.queue(ghost, player_index)
end

local function on_anchor_placed(entity, player_index)
  Hive.track(player_index, entity)
  Network.ensure_chest_at_primary(entity)
  Hive.chart(entity, shared.ranges.hive)
  Anchor.start_construction(entity, player_index, Hive.get_storage(entity))
end

function M.on_built(event)
  local entity = event.entity or event.created_entity
  if not (entity and entity.valid) then return end

  -- Every rule below (creep, pollution cost, workers) is for the hive only.
  -- Without this check anything an engineer placed was destroyed on the spot.
  if entity.force.name ~= shared.force_name then return end
  local player_index = event.player_index

  -- hm-promote-node-marker: не ghost-ифицируем, обрабатывает promote.lua.
  if entity.name == "hm-promote-node-marker" then return end
  log("[hm-build] tick=" .. tostring(game.tick)
    .. " name=" .. tostring(entity.name)
    .. " type=" .. tostring(entity.type)
    .. " pidx=" .. tostring(event.player_index)
    .. " consumed=" .. tostring(event.consumed_items and event.consumed_items.valid or false))

  -- ============================================================
  -- 1. GHOST (Shift+LMB / drag): списываем pollution + проверяем слизь.
  -- ============================================================
  if entity.type == "entity-ghost" then
    fulfill_ghost(entity, player_index)
    return
  end

  -- ============================================================
  -- 2. РЕАЛЬНАЯ СУЩНОСТЬ
  -- ============================================================
  local is_his = entity.name:sub(1, 4) == "his-"
  local is_his_creep_gated = HIS_CREEP_GATED[entity.name] == true

  -- Определяем источник: игрок vs воркер.
  -- Воркер материализует с raise_built=true и player_index=nil,
  -- НО у воркер-материализации НЕ бывает event.consumed_items.
  local placed_by_player = player_index ~= nil
  if not placed_by_player and event.consumed_items and event.consumed_items.valid then
    placed_by_player = true
  end

  -- his-* (кроме тех, что под правилом слизи) — Hive In Space сам.
  if is_his and not is_his_creep_gated then return end

  -- ============================================================
  -- 2а. ВОРКЕР-МАТЕРИАЛИЗАЦИЯ: только трекаем.
  -- ============================================================
  if not placed_by_player then
    local real_name, _ = proxy_info(entity.name)
    if real_name then
      if placement_obstructed(entity) then entity.destroy()
      else swap_proxy_for_real(entity, real_name, Force.get_enemy()) end
      return
    end
    if entity.name == shared.entities.hive_node then
      Hive.track_node(entity); Hive.chart(entity, shared.ranges.hive_node)
    elseif entity.name == shared.entities.hive_lab then
      Hive.track_lab(entity); Guidance.on_lab_built(entity, nil)
    elseif entity.name == shared.entities.extractor then
      Economy.track_extractor(entity)
    elseif entity.name == shared.entities.pollution_generator then
      State.get().pollution_generators[entity.unit_number] = entity
    end
    return
  end

  -- ============================================================
  -- 2б. ПОСТАНОВКА ИГРОКОМ (LMB): правило слизи + списание.
  -- ============================================================

  -- Улей — особый случай.
  if entity.name == shared.entities.hive then
    on_anchor_placed(entity, player_index)
    return
  end

  -- Правило слизи.
  if creep_rule_enabled()
     and not CREEP_EXCEPTIONS[entity.name]
     and (not is_his or is_his_creep_gated)
     and not is_on_creep(entity) then
    refund(player_index, placed_entity_item(entity.name))
    notify(player_index, {"message.hm-build-needs-creep"})
    entity.destroy()
    return
  end

  -- Препятствия.
  if placement_obstructed(entity) then
    refund(player_index, placed_entity_item(entity.name))
    notify(player_index, {"message.hm-placement-obstructed"})
    entity.destroy()
    return
  end

  -- An Extractor only works on a gas vent.
  if entity.name == shared.entities.extractor and not Economy.on_vent(entity) then
    refund(player_index, placed_entity_item(entity.name))
    notify(player_index, {"message.hm-extractor-needs-vent"})
    entity.destroy()
    return
  end

  -- Charge minerals and gas.
  local cost = price_of(entity.name)
  if not is_free(cost) then
    local ok, reason, info = Cost.consume(entity.surface, entity.position, cost, 0)
    if not ok then
      refund(player_index, placed_entity_item(entity.name))
      Cost.print_charge_failure(player_index, reason, info)
      entity.destroy()
      return
    end
  end

  -- Возврат предмета в инвентарь (auto-refund-on-place).
  refund(player_index, placed_entity_item(entity.name))

  -- Превращаем в ghost и очередь воркера.
  charge_and_ghostify(entity, player_index)
end

return M
