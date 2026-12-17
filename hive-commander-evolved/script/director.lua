-- Player ↔ hive director state.
local shared    = require("shared")
local State     = require("script.state")
local Force     = require("script.force")
local Hive      = require("script.hive")
local Creatures = require("script.creatures")
local Anchor    = require("script.anchor")
local Network   = require("script.network")
local Safe      = require("script.safe")
local Guidance  = require("script.guidance")
local Cost      = require("script.cost")
local ProductionQueue = require("script.production_queue")
local Rally     = require("script.rally")
local ToxicGrowthGUI = require("script.toxic_growth_gui")

local M = {}

local DEBUG_GUI = false

local function dbg(msg)
  if DEBUG_GUI then game.print("[GUI] " .. tostring(msg)) end
end

local DEMOLISHABLE = shared.demolish.costs
local DEMOLISH_PCT = shared.demolish.pct or 0.5

M.demolish_targets = {}
M.frame_entities = {}

function M.is_player(player)
  if not (player and player.valid) then return false end
  return State.get().joined_players[player.index] == true
end

function M.is_rejected(player)
  if not (player and player.valid) then return false end
  return State.get().rejected_players[player.index] == true
end

local FLOW_NAME = "hm-button-flow"

local function get_flow(player, create)
  local existing = player.gui.top[FLOW_NAME]
  if existing then return existing end
  if not create then return nil end
  return player.gui.top.add{type = "flow", name = FLOW_NAME, direction = "horizontal"}
end

local function purge_legacy_buttons(element)
  if not (element and element.valid) then return end
  if element.name == shared.gui.join_button or element.name == shared.gui.reject_button then
    element.destroy()
    return
  end
  if element.children then
    for _, child in pairs(element.children) do purge_legacy_buttons(child) end
  end
end

function M.update_hive_buttons(player)
  if not (player and player.valid) then return end
  for _, root_name in pairs({"top", "left", "screen"}) do
    local root = player.gui[root_name]
    if root and root.valid then
      for _, child in pairs(root.children) do
        if child.name ~= FLOW_NAME then purge_legacy_buttons(child) end
      end
    end
  end
  if M.is_player(player) or M.is_rejected(player) then
    local existing = get_flow(player, false)
    if existing then existing.destroy() end
    return
  end
  local flow = get_flow(player, true)
  if not flow[shared.gui.join_button] then
    flow.add{type = "button", name = shared.gui.join_button, caption = {"gui.hm-join-hive"}, tooltip = {"gui.hm-join-hive-tooltip"}}
  end
  if not flow[shared.gui.reject_button] then
    flow.add{type = "button", name = shared.gui.reject_button, caption = {"gui.hm-reject-hive"}, tooltip = {"gui.hm-reject-hive-tooltip"}}
  end
end

function M.update_all_hive_buttons()
  for _, player in pairs(game.players) do M.update_hive_buttons(player) end
end

function M.apply(player)
  local force = Force.get_hive()
  Force.configure(force)
  player.force = force
  player.permission_group = Force.get_permission_group()
  local body = player.character
  if player.controller_type ~= defines.controllers.god then
    player.set_controller({type = defines.controllers.god})
  end
  if body and body.valid then body.destroy() end
  local inv = player.get_main_inventory()
  if inv then inv.clear() end
  player.clear_cursor()
end

-- Здания на первой странице quickbar.
local main_buildings =
{
  {item = shared.items.hive,                 recipe = shared.recipes.hive},
  {item = shared.items.hive_node,            recipe = shared.recipes.hive_node},
  {item = shared.items.promote_node,         recipe = shared.recipes.promote_node},
  {item = shared.items.hive_lab,             recipe = shared.recipes.hive_lab},
  {item = shared.items.chemical_hive,        recipe = shared.recipes.chemical_hive},
  {item = shared.items.hive_spawner,         recipe = shared.recipes.hive_spawner},
  {item = shared.items.hive_spitter_spawner, recipe = shared.recipes.hive_spitter_spawner},
  {item = shared.items.hive_barracks,        recipe = shared.recipes.hive_barracks},
  {item = shared.items.mutation_altar,       recipe = shared.recipes.mutation_altar},
  {item = shared.items.pollution_generator,  recipe = shared.recipes.pollution_generator},
}

-- Здания для второй страницы quickbar (перед червями).
local page2_buildings =
{
  {item = "hm-toxic-growth", recipe = "hm-toxic-growth"},
}

-- Hive In Space: Споро-Ракета и Космический улей.
local space_buildings = {}
if prototypes.item["his-spore-rocket"] then
  space_buildings[#space_buildings + 1] = {
    item   = "his-spore-rocket",
    recipe = "his-spore-rocket",
    tech   = "his-spore-interface",
  }
end
if prototypes.item["his-space-hive"] then
  space_buildings[#space_buildings + 1] = {
    item   = "his-space-hive",
    recipe = "his-space-hive",
    tech   = "his-space-hive",
  }
end

local worms_list = {}
for _, tier in pairs(shared.worm_tiers) do
  worms_list[#worms_list + 1] = {item = shared.worm[tier].item, recipe = shared.worm[tier].recipe}
end

local function holding_count(player, item_name)
  local count = 0
  local cursor = player.cursor_stack
  if cursor and cursor.valid_for_read and cursor.name == item_name then
    count = count + cursor.count
  end
  local inv = player.get_main_inventory()
  if inv then count = count + inv.get_item_count(item_name) end
  return count
end

-- 2.1: quick bar slots are addressed by page and slot, and a slot can hold
-- things other than an item filter.
local function set_quick_bar_item(player, page, slot, item_name)
  local current = player.get_quick_bar_slot(page, slot)
  local name = current and current.filter and current.filter.name
  if name ~= item_name then
    player.set_quick_bar_slot(page, slot, item_name)
  end
end

local function refill_loadout(player)
  if not (player and player.valid and M.is_player(player)) then return end
  local inv = player.get_main_inventory()
  if not inv then return end
  local force = player.force

  local page1 = {}
  local page2 = {}

  local function process_list(list, target)
    for _, entry in ipairs(list) do
      local available
      if entry.tech then
        local t = force.technologies[entry.tech]
        available = (t and t.researched == true)
      else
        local recipe = force.recipes[entry.recipe]
        available = (recipe and recipe.enabled == true)
      end

      if available then
        if holding_count(player, entry.item) < 1 then
          inv.insert{name = entry.item, count = 1}
        end
        target[#target + 1] = entry.item
      else
        local externally_managed = entry.item == shared.items.hive
        if not externally_managed then
          local held = holding_count(player, entry.item)
          if held > 0 then
            local cursor = player.cursor_stack
            if cursor and cursor.valid_for_read and cursor.name == entry.item then cursor.clear() end
            inv.remove{name = entry.item, count = held}
          end
        else
          if holding_count(player, entry.item) > 0 then
            target[#target + 1] = entry.item
          end
        end
      end
    end
  end

  process_list(main_buildings,  page1)
  process_list(page2_buildings, page2)
  process_list(space_buildings, page2)
  process_list(worms_list,      page2)

  for slot, item_name in ipairs(page1) do
    if slot <= 10 then
      set_quick_bar_item(player, 1, slot, item_name)
    end
  end
  for slot, item_name in ipairs(page2) do
    if slot <= 10 then
      set_quick_bar_item(player, 2, slot, item_name)
    end
  end
end

function M.refill_all_loadouts()
  for _, player in pairs(game.players) do refill_loadout(player) end
end

function M.join(player)
  if M.is_player(player) then return end
  State.get().joined_players[player.index] = true
  M.apply(player)
  refill_loadout(player)
  M.update_hive_buttons(player)
  Anchor.ensure_hive_available(player)
  local start_pol = shared.starting_pollution or 1000
  player.insert{name = shared.items.pollution, count = start_pol}
  player.print({"gui.hm-msg-received-pollution", tostring(start_pol)})
  player.print({"gui.hm-hive-joined"})
  Guidance.on_join(player)
end

function M.reject(player)
  if not (player and player.valid) then return end
  if M.is_player(player) or M.is_rejected(player) then return end
  
  -- Ставим флаг, что игрок отказался
  State.get().rejected_players[player.index] = true
  
  -- СТРАХОВКА: принудительно возвращаем игрока в стандартную силу инженеров
  player.force = game.forces.player
  -- Сбрасываем группу прав на стандартную (если вдруг он был в улье)
  pcall(function()
    player.permission_group = game.permissions.get_group("Default")
  end)
  -- Если у него вдруг пропал персонаж — создаём его заново
  if not player.character then
    pcall(function() player.create_character() end)
  end

  M.update_hive_buttons(player)
  player.print({"gui.hm-hive-rejected"})
end

function M.clear_forbidden_inventory(player, inventory_id)
  if not M.is_player(player) then return end
  local inv = player.get_inventory(inventory_id)
  if inv then inv.clear() end
end

local queued_restorations = {}
local anchor_cancel_pending = {}

function M.on_player_mined_entity(event)
  local player = game.get_player(event.player_index)
  if not M.is_player(player) then return end
  local entity = event.entity
  if entity and entity.valid and entity.name == shared.entities.hive then
    local s = State.get()
    local pending = s.pending_anchor_constructions[entity.unit_number]
    if pending and pending.deadline_tick and game.tick < pending.deadline_tick then
      Anchor.cancel(entity.unit_number)
      local chest = Hive.get_chest(entity)
      if chest and chest.valid then chest.destroy() end
      Hive.untrack(entity)
      anchor_cancel_pending[event.player_index] = game.tick
      player.print({"message.hm-anchor-construction-cancelled"})
      return
    end
  end
  if event.buffer then event.buffer.clear() end
  if entity and entity.valid then
    queued_restorations[#queued_restorations + 1] = {
      name = entity.name,
      position = {x = entity.position.x, y = entity.position.y},
      direction = entity.direction,
      surface_index = entity.surface.index,
      force_name = entity.force and entity.force.name
    }
  end
  player.print({"message.hm-no-mining"})
end

function M.on_player_mined_item(event)
  local player = game.get_player(event.player_index)
  if not M.is_player(player) then return end
  if anchor_cancel_pending[event.player_index] == game.tick then
    anchor_cancel_pending[event.player_index] = nil
    return
  end
  local inv = player.get_main_inventory()
  if inv and event.item_stack then
    inv.remove{name = event.item_stack.name, count = event.item_stack.count}
  end
end

function M.restore_mined_entities()
  if #queued_restorations == 0 then return end
  local pending = queued_restorations
  queued_restorations = {}
  for _, r in pairs(pending) do
    local surface = game.surfaces[r.surface_index]
    if surface then
      Safe.call("director.restore_mined", function()
        surface.create_entity{
          name = r.name, position = r.position, direction = r.direction,
          force = r.force_name, raise_built = true
        }
      end)
    end
  end
end

function M.on_player_created(event)
  local player = game.get_player(event.player_index)
  if player then M.update_hive_buttons(player) end
end

function M.on_player_respawned(event)
  local player = game.get_player(event.player_index)
  if not M.is_player(player) then return end
  M.apply(player)
  Anchor.reconcile_permission_groups()
  refill_loadout(player)
end

local function set_armed(element, confirm_caption)
  if not (element and element.valid) then return end
  element.caption = {confirm_caption}
  element.tags = {armed = true}
  Safe.call("director.button_style", function() element.style = "red_button" end)
end

local function reset_armed(element, caption)
  if not (element and element.valid) then return end
  if element.tags and element.tags.armed then
    element.caption = {caption}
    element.tags = {}
    Safe.call("director.button_style", function() element.style = "button" end)
  end
end

function M.show_demolish_button(player, entity, anchor_type)
  if not (player and player.valid and entity and entity.valid) then return end
  if not DEMOLISHABLE[entity.name] then return end
  if not anchor_type then return end

  local old = player.gui.relative["hm-demolish-gui"]
  if old and old.valid then old.destroy() end

  local refund = math.floor((DEMOLISHABLE[entity.name] or 0) * DEMOLISH_PCT)

  local frame = player.gui.relative.add{
    type = "frame",
    name = "hm-demolish-gui",
    caption = {"gui.hm-demolish-caption"},
    anchor = {gui = anchor_type, position = defines.relative_gui_position.right}
  }

  local btn = frame.add{
    type = "button",
    name = "hm-demolish-button",
    caption = {"gui.hm-demolish-button", tostring(refund)}
  }
  btn.style.minimal_width = 200
  M.demolish_targets[player.index] = entity
end

function M.on_gui_click(event)
  local element = event.element
  if not (element and element.valid) then return end
  local name = element.name
  if not name then return end
  local player = game.get_player(event.player_index)
  if not player then return end

  if name == "hm-demolish-button" then
    local entity = M.demolish_targets[event.player_index]
    if entity and entity.valid then
      local cost = DEMOLISHABLE[entity.name] or 0
      local refund = math.floor(cost * DEMOLISH_PCT)
      if refund > 0 then
        pcall(function()
          player.insert{name = shared.items.pollution, count = refund}
        end)
      end
      local display_name = entity.name
      entity.destroy({raise_destroy = true})
      player.print({"gui.hm-msg-demolished", {"entity-name." .. display_name}, tostring(refund)})
    end
    M.demolish_targets[event.player_index] = nil
    M.frame_entities[event.player_index] = nil
    local f = player.gui.relative["hm-demolish-gui"]
    if f and f.valid then f.destroy() end
    local f2 = player.gui.screen["hm-barracks-gui"]
    if f2 and f2.valid then f2.destroy() end
    local f3 = player.gui.screen["hm-altar-gui"]
    if f3 and f3.valid then f3.destroy() end
    pcall(function() player.opened = nil end)
    return
  end

  if name == "hm-prod-pause-all" then
    ProductionQueue.pause_all(event.player_index); return
  end
  if name == "hm-prod-clear" then
    ProductionQueue.cancel_all(event.player_index); return
  end
  if name == "hm-prod-speed" then
    ProductionQueue.cycle_speed(event.player_index); return
  end
  do
    local idx = name:match("^hm%-prod%-task%-pause%-(%d+)$")
    if idx then ProductionQueue.pause_task(event.player_index, tonumber(idx)); return end
    idx = name:match("^hm%-prod%-task%-cancel%-(%d+)$")
    if idx then ProductionQueue.cancel_task(event.player_index, tonumber(idx)); return end
  end

  if name == "hm-close-barracks" then
    local f = player.gui.screen["hm-barracks-gui"]
    if f and f.valid then f.destroy() end
    return
  end
  if name == "hm-close-altar" then
    local f = player.gui.screen["hm-altar-gui"]
    if f and f.valid then f.destroy() end
    return
  end
  if name == "hm-close-spawner" then
    local f = player.gui.screen["hm-spawner-gui"]
    if f and f.valid then f.destroy() end
    return
  end

  if name == "hm-tg-close" then
    ToxicGrowthGUI.on_gui_click(event)
    return
  end

  if name:find("^hm%-recruit%-") then
    local tier = element.tags and element.tags.tier
    local kind = element.tags and element.tags.kind
    local info = tier and kind and shared.units[kind] and shared.units[kind][tier]
    if not info then return end
    local building = M.frame_entities[event.player_index]
    if not (building and building.valid) then
      player.print({"gui.hm-msg-barracks-not-found"}); return
    end
    local mult = ProductionQueue.get_speed(player.index)
    local total = info.cost * info.pack * mult
    local ok = Cost.consume(player.surface, player.position, total, 0)
    if ok then
      local interval = ProductionQueue.recruit_interval(kind, tier)
      ProductionQueue.add_task(player, {
        kind          = "recruit",
        unit_name     = info.name,
        count         = info.pack,
        interval      = interval,
        base_cost     = info.cost,
        entity        = building,
        pos           = {x = building.position.x, y = building.position.y},
        surface_index = building.surface.index,
      })
      player.print({"gui.hm-msg-queued-recruit", tostring(info.pack), {"entity-name." .. info.name}})
    else
      player.print({"gui.hm-msg-not-enough-pollution", tostring(total)})
    end
    return
  end

  if name:sub(1, 11) == "hm-upgrade-" then
    local tier = element.tags and element.tags.tier
    local kind = element.tags and element.tags.kind
    local info = tier and kind and shared.units[kind] and shared.units[kind][tier]
    if not (info and info.upgrade_to) then return end
    local altar = M.frame_entities[event.player_index]
    if not (altar and altar.valid) then player.print({"gui.hm-msg-altar-not-found"}); return end
    local consume = info.upgrade_consume or info.pack
    local create  = info.upgrade_create  or info.pack
    local found_check = altar.surface.find_entities_filtered{
      position = altar.position, radius = 30,
      force = shared.force_name, name = info.name
    }
    if #found_check < consume then
      player.print({"gui.hm-msg-not-enough-units", tostring(consume), tostring(#found_check)})
      return
    end
    local mult = ProductionQueue.get_speed(player.index)
    local total = info.upgrade_cost * create * mult
    local ok = Cost.consume(altar.surface, altar.position, total, 0)
    if not ok then
      player.print({"gui.hm-msg-not-enough-pollution", tostring(total)}); return
    end
    local interval = ProductionQueue.upgrade_interval(kind, tier)
    ProductionQueue.add_task(player, {
      kind             = "upgrade",
      unit_name        = info.upgrade_to,
      from_name        = info.name,
      count            = 1,
      interval         = interval,
      base_cost        = info.upgrade_cost * create,
      upgrade_consume  = consume,
      upgrade_create   = create,
      entity           = altar,
      pos              = {x = altar.position.x, y = altar.position.y},
      surface_index    = altar.surface.index,
    })
    player.print({"gui.hm-msg-queued-upgrade",
                  tostring(consume), {"entity-name." .. info.name},
                  tostring(create),  {"entity-name." .. info.upgrade_to}})
    return
  end

  if name == "hm-toggle-pause" then
    local e = player.opened
    if not (e and e.valid and (e.name == shared.entities.chemical_hive or e.name == shared.entities.hive_lab)) then
      local id = element.tags and element.tags.entity
      if id then e = game.get_entity_by_unit_number(id) end
    end
    if e and e.valid then
      if e.name == shared.entities.hive_lab then
        local s = State.get()
        s.hm_paused = s.hm_paused or {}
        s.hm_paused[e.unit_number] = not (s.hm_paused[e.unit_number] or false)
        if s.hm_paused[e.unit_number] then
          player.print({"message.hm-production-paused"}); element.caption = {"gui.hm-resume-btn"}
        else
          player.print({"message.hm-production-resumed"}); element.caption = {"gui.hm-pause-btn"}
        end
      else
        if not prototypes.recipe["hm-chemical-pause"] then
          return
        end
        local rec = e.get_recipe()
        if rec and rec.name == "hm-chemical-pause" then
          e.set_recipe("hm-chemical-conversion")
          player.print({"message.hm-production-resumed"}); element.caption = {"gui.hm-pause-btn"}
        else
          e.set_recipe("hm-chemical-pause")
          player.print({"message.hm-production-paused"}); element.caption = {"gui.hm-resume-btn"}
        end
      end
    end
    return
  end

  if name ~= shared.gui.join_button and name ~= shared.gui.reject_button
   and name ~= "hm-craft-biter" and name ~= "hm-craft-spitter"
   and name ~= "hm-toggle-pause"
   and not name:find("^hm%-recruit%-") and not name:find("^hm%-upgrade%-") then return end

  if name == "hm-craft-biter" or name == "hm-craft-spitter" then
    local cost = (name == "hm-craft-biter" and 10 or 15)
    local unit_name = (name == "hm-craft-biter" and "small-biter" or "small-spitter")
    local spawner_id = element.tags and element.tags.entity
    local spawner = spawner_id and game.get_entity_by_unit_number(spawner_id)
    if spawner and spawner.valid then
      local ok = Cost.consume(spawner.surface, spawner.position, cost, 0)
      if ok then
        local s = State.get()
        s.pending_spawns = s.pending_spawns or {}
        s.pending_spawns[#s.pending_spawns + 1] = {
          unit_name = unit_name, tick = game.tick + 300,
          surface = spawner.surface, position = spawner.position, force = spawner.force,
          building = spawner,
        }
        player.print({"gui.hm-msg-production-started"})
      else
        player.print({"gui.hm-msg-not-enough-pollution", tostring(cost)})
      end
    end
    return
  end

  local armed = element.tags and element.tags.armed
  if not armed then
    local flow = get_flow(player, false)
    if name == shared.gui.join_button then
      set_armed(element, "gui.hm-join-hive-confirm")
      reset_armed(flow and flow[shared.gui.reject_button], "gui.hm-reject-hive")
    else
      set_armed(element, "gui.hm-reject-hive-confirm")
      reset_armed(flow and flow[shared.gui.join_button], "gui.hm-join-hive")
    end
    return
  end
  if name == shared.gui.join_button then M.join(player) else M.reject(player) end
end

local function add_section_header(parent, text)
  local lbl = parent.add{type = "label", caption = text}
  Safe.call("director.section_header_style", function()
    lbl.style.font = "default-bold"
    lbl.style.top_margin = 6
  end)
  return lbl
end

local function add_recruit_section(parent, title, kind, tiers, barracks_entity)
  local info_any = shared.units[kind]
  if not info_any then return end
  local any_exists = false
  for _, tier in ipairs(tiers) do
    local info = info_any[tier]
    if info and prototypes.entity[info.name] then any_exists = true; break end
  end
  if not any_exists then return end

  add_section_header(parent, title)
  local col = parent.add{type = "table", name = "hm-barracks-" .. kind, column_count = 1}
  for _, tier in ipairs(tiers) do
    local info = info_any[tier]
    if info and prototypes.entity[info.name] then
      local total = info.cost * info.pack
      local interval_per_unit = ProductionQueue.recruit_interval(kind, tier)
      local total_time = interval_per_unit * info.pack
      local caption = {"", {"entity-name." .. info.name},
                        "  x", tostring(info.pack),
                        "  —  ", tostring(total),
                        "  (", tostring(total_time), "с)"}
      local btn = col.add{type = "button", name = "hm-recruit-" .. kind .. "-" .. tier, caption = caption}
      Safe.call("director.recruit_btn_style", function()
        btn.style.minimal_width = 320
        btn.style.horizontal_align = "left"
      end)
      btn.tags = {tier = tier, kind = kind, entity = barracks_entity.unit_number}
    end
  end
end

local function add_upgrade_section(parent, title, kind, tiers, altar_entity)
  local info_any = shared.units[kind]
  if not info_any then return end
  local any_exists = false
  for _, tier in ipairs(tiers) do
    local info = info_any[tier]
    if info and info.upgrade_to and prototypes.entity[info.name] and prototypes.entity[info.upgrade_to] then
      any_exists = true; break
    end
  end
  if not any_exists then return end

  add_section_header(parent, title)
  local col = parent.add{type = "table", name = "hm-altar-" .. kind, column_count = 1}
  for _, tier in ipairs(tiers) do
    local info = info_any[tier]
    if info and info.upgrade_to and prototypes.entity[info.name] and prototypes.entity[info.upgrade_to] then
      local consume = info.upgrade_consume or info.pack
      local create  = info.upgrade_create  or info.pack
      local total = info.upgrade_cost * create
      local interval_per_unit = ProductionQueue.upgrade_interval(kind, tier)
      local total_time = interval_per_unit

      local caption = {"",
        tostring(consume), "× ", {"entity-name." .. info.name},
        "  →  ",
        tostring(create), "× ", {"entity-name." .. info.upgrade_to},
        "  —  ", tostring(total),
        "  (", tostring(total_time), "с)"}

      local btn = col.add{type = "button", name = "hm-upgrade-" .. kind .. "-" .. tier, caption = caption}
      Safe.call("director.upgrade_btn_style", function()
        btn.style.minimal_width = 400
        btn.style.horizontal_align = "left"
      end)
      btn.tags = {tier = tier, kind = kind, entity = altar_entity.unit_number}
    end
  end
end

local function build_barracks_frame(player, entity)
  M.frame_entities[player.index] = entity
  M.demolish_targets[player.index] = entity

  local old = player.gui.screen["hm-barracks-gui"]
  if old and old.valid then old.destroy() end

  local frame = player.gui.screen.add{
    type = "frame",
    name = "hm-barracks-gui",
    caption = {"gui.hm-barracks-caption"},
  }
  frame.force_auto_center()
  frame.style.minimal_width = 340
  frame.tags = {
    rally_surface_index = entity.surface.index,
    rally_x             = entity.position.x,
    rally_y             = entity.position.y,
    rally_name          = entity.name,
  }

  local body = frame.add{type = "flow", name = "hm-barracks-body", direction = "vertical"}
  body.style.vertical_spacing = 2

  body.add{type = "label", caption = {"gui.hm-barracks-recruit-label"}}

  add_recruit_section(body, {"gui.hm-barracks-biters"},    "biter",    {"small"},    entity)
  add_recruit_section(body, {"gui.hm-barracks-spitters"},  "spitter",  {"small"},    entity)
  add_recruit_section(body, {"gui.hm-barracks-pentapods"}, "pentapod", {"wriggler"}, entity)
  add_recruit_section(body, {"gui.hm-barracks-destroyers"}, "destroyer", {"small"}, entity)

  local hint = body.add{type = "label", caption = {"gui.hm-barracks-hint"}}
  hint.style.font_color = {r = 0.8, g = 0.8, b = 0.6}

  local close_flow = body.add{type = "flow", direction = "horizontal"}
  close_flow.style.top_margin = 8
  close_flow.style.horizontal_align = "right"
  local demo_cost = DEMOLISHABLE[entity.name] or 0
  close_flow.add{
    type = "button",
    name = "hm-demolish-button",
    caption = {"gui.hm-demolish-button", tostring(math.floor(demo_cost * DEMOLISH_PCT))},
  }
  close_flow.add{
    type = "button",
    name = "hm-close-barracks",
    caption = {"gui.hm-close-button-simple"},
  }

  return frame
end

local function build_altar_frame(player, entity)
  M.frame_entities[player.index] = entity
  M.demolish_targets[player.index] = entity

  local old = player.gui.screen["hm-altar-gui"]
  if old and old.valid then old.destroy() end

  local frame = player.gui.screen.add{
    type = "frame",
    name = "hm-altar-gui",
    caption = {"gui.hm-altar-caption"},
  }
  frame.force_auto_center()
  frame.style.minimal_width = 400
  frame.tags = {
    rally_surface_index = entity.surface.index,
    rally_x             = entity.position.x,
    rally_y             = entity.position.y,
    rally_name          = entity.name,
  }

  local body = frame.add{type = "flow", name = "hm-altar-body", direction = "vertical"}
  body.style.vertical_spacing = 2

  body.add{type = "label", caption = {"gui.hm-altar-label"}}

  add_upgrade_section(body, {"gui.hm-barracks-biters"},    "biter",    shared.unit_tiers,     entity)
  add_upgrade_section(body, {"gui.hm-barracks-spitters"},  "spitter",  shared.unit_tiers,     entity)
  add_upgrade_section(body, {"gui.hm-barracks-pentapods"}, "pentapod", shared.pentapod_tiers, entity)
  add_upgrade_section(body, {"gui.hm-barracks-destroyers"}, "destroyer", shared.destroyer_tiers, entity)

  local close_flow = body.add{type = "flow", direction = "horizontal"}
  close_flow.style.top_margin = 8
  close_flow.style.horizontal_align = "right"
  local demo_cost = DEMOLISHABLE[entity.name] or 0
  close_flow.add{
    type = "button",
    name = "hm-demolish-button",
    caption = {"gui.hm-demolish-button", tostring(math.floor(demo_cost * DEMOLISH_PCT))},
  }
  close_flow.add{
    type = "button",
    name = "hm-close-altar",
    caption = {"gui.hm-close-button-simple"},
  }

  return frame
end

function M.process_pending_gui_opens() end

local allowed_entity_gui =
{
  [shared.entities.hive]         = true,
  [shared.entities.hive_node]    = true,
  [shared.entities.hive_lab]     = true,
  [shared.entities.hive_storage] = true,
  ["hm-hive-barracks"]           = true,
  ["hm-mutation-altar"]          = true,
  ["hm-toxic-growth"]            = true,
}

function M.on_gui_opened(event)
  dbg("on_gui_opened fired: player=" .. tostring(event.player_index)
      .. " entity=" .. tostring(event.entity and event.entity.name)
      .. " gui_type=" .. tostring(event.gui_type))

  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end
  if not M.is_player(player) then return end

  if event.entity and event.entity.valid then
    local name = event.entity.name

    if name == shared.entities.hive or name == shared.entities.hive_node then
      local chest
      if name == shared.entities.hive then
        chest = Network.primary_chest(event.entity)
      else
        local hive = Creatures.cached_nearest_hive(event.entity, Hive.all())
        if hive and hive.valid then chest = Network.primary_chest(hive) end
      end
      if chest and chest.valid then
        player.opened = chest
        if name == shared.entities.hive_node then
          M.show_demolish_button(player, event.entity,
                                  defines.relative_gui_type.container_gui)
        end
        return
      end
    end

    if name == "hm-spawner-ghost" or name == "hm-spitter-spawner-ghost" then
      local frame = player.gui.screen.add{
        type    = "frame",
        name    = "hm-spawner-gui",
        caption = {"gui.hm-spawner-caption"},
      }
      frame.force_auto_center()
      frame.add{type = "label", caption = {"gui.hm-spawner-label"}}
      frame.add{
        type    = "button",
        name    = "hm-craft-biter",
        caption = {"gui.hm-spawner-craft-biter"},
        tags    = {entity = event.entity.unit_number},
      }
      frame.add{
        type    = "button",
        name    = "hm-craft-spitter",
        caption = {"gui.hm-spawner-craft-spitter"},
        tags    = {entity = event.entity.unit_number},
      }
      local hint = frame.add{type = "label", caption = {"gui.hm-spawner-hint"}}
      hint.style.font_color = {r = 0.8, g = 0.8, b = 0.6}
      frame.add{
        type    = "button",
        name    = "hm-close-spawner",
        caption = {"gui.hm-spawner-close"},
      }
      player.opened = nil
      return
    end

    if name == "hm-hive-barracks" then
      player.opened = nil
      build_barracks_frame(player, event.entity)
      dbg("  -> barracks frame built")
      return
    end

    if name == "hm-mutation-altar" then
      player.opened = nil
      build_altar_frame(player, event.entity)
      dbg("  -> altar frame built")
      return
    end

    if name == "hm-toxic-growth" then
      player.opened = nil
      ToxicGrowthGUI.build(player, event.entity)
      return
    end

    if name == shared.entities.chemical_hive or name == shared.entities.hive_lab then
      player.opened = event.entity
      local anchor = (name == shared.entities.hive_lab)
                        and defines.relative_gui_type.lab_gui
                        or  defines.relative_gui_type.assembling_machine_gui
      M.show_demolish_button(player, event.entity, anchor)
      return
    end
  end

  if event.gui_type == defines.gui_type.entity then
    if not (event.entity and event.entity.valid and allowed_entity_gui[event.entity.name]) then
      player.opened = nil
    end
  end
end

function M.on_gui_closed(event)
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end
  local f = player.gui.relative["hm-demolish-gui"]
  if f and f.valid then f.destroy() end
  M.demolish_targets[event.player_index] = nil
  M.frame_entities[event.player_index] = nil
end

return M
