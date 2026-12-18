-- Anchor placement: starter hive lifecycle.
local shared   = require("shared")
local State    = require("script.state")
local Hive     = require("script.hive")
local Safe     = require("script.safe")
local Force    = require("script.force")
local Guidance = require("script.guidance")
local Find     = require("script.find")

local M = {}

local function log_anchor(msg)
  if not shared.feature_enabled("hm-debug-telemetry") then return end
  log("[hm-anchor] tick=" .. tostring(game.tick) .. " " .. msg)
end

local function player_has_pending(player_index)
  if not player_index then return false end
  local s = State.get()
  for _, record in pairs(s.pending_anchor_constructions or {}) do
    if record.owner_player_index == player_index
       and record.entity and record.entity.valid then
      return true
    end
  end
  return false
end

local function update_permission_group(player_index)
  if not player_index then return end
  local player = game.get_player(player_index)
  if not (player and player.valid) then return end
  Safe.call("anchor.permission_group", function()
    if player_has_pending(player_index) then
      player.permission_group = Force.get_permission_group_unlocked()
      log_anchor("group=unlocked player=" .. tostring(player_index))
    else
      player.permission_group = Force.get_permission_group()
      log_anchor("group=default player=" .. tostring(player_index))
    end
  end)
end

function M.reconcile_permission_groups()
  local s = State.get()
  for player_index in pairs(s.joined_players or {}) do
    update_permission_group(player_index)
  end
end

-- ── Item handout ───────────────────────────────────────────────────────────

local function player_has_hive_path(s, player)
  if not (player and player.valid) then return false end

  local inv = player.get_main_inventory()
  if inv and inv.get_item_count(shared.items.hive) > 0 then return true end
  local cursor = player.cursor_stack
  if cursor and cursor.valid_for_read and cursor.name == shared.items.hive then return true end

  local bucket = s.hives_by_player[player.index]
  if bucket then
    for _, hd in pairs(bucket) do
      if hd.entity and hd.entity.valid then return true end
    end
  end

  for _, record in pairs(s.pending_anchor_constructions) do
    if record.owner_player_index == player.index
       and record.entity and record.entity.valid then
      return true
    end
  end

  return false
end

function M.ensure_hive_available(player)
  if not (player and player.valid) then return false end
  local s = State.get()
  if player_has_hive_path(s, player) then return false end

  local inv = player.get_main_inventory()
  if inv then
    inv.insert({name = shared.items.hive, count = 1})
    return true
  end
  return false
end

-- ── Construction lifecycle ─────────────────────────────────────────────────

function M.start_construction(entity, player_index, hive_record)
  if not (entity and entity.valid and hive_record) then return end

  local deadline = game.tick + (shared.anchor.construction_ticks or (30 * 60))
  hive_record.building_until_tick = deadline

  local s = State.get()
  s.pending_anchor_constructions[entity.unit_number] =
  {
    entity              = entity,
    owner_player_index  = player_index,
    deadline_tick       = deadline
  }

  update_permission_group(player_index)
  log_anchor("start unit=" .. tostring(entity.unit_number)
             .. " player=" .. tostring(player_index)
             .. " deadline=" .. tostring(deadline))

  if player_index then
    local player = game.get_player(player_index)
    if player and player.valid then
      player.print({"message.hm-anchor-construction-started"})
    end
  end
end

function M.cancel(entity_or_unit_number)
  local s = State.get()
  local key = entity_or_unit_number
  if type(key) == "table" and key.unit_number then key = key.unit_number end
  if not key then return end
  local record = s.pending_anchor_constructions[key]
  s.pending_anchor_constructions[key] = nil
  if record then
    log_anchor("cancel unit=" .. tostring(key)
               .. " player=" .. tostring(record.owner_player_index))
    update_permission_group(record.owner_player_index)
  end
end

-- Uses <= instead of <.
function M.is_building(hive_record)
  if not hive_record then return false end
  local until_tick = hive_record.building_until_tick
  if not until_tick then return false end
  return game.tick <= until_tick
end

-- ── Completion ─────────────────────────────────────────────────────────────

-- A finished Hatchery opens the buildings that need no research: the
-- Evolution Chamber, the Extractor and the Spawning Pool.
function M.unlock_basics(force)
  for _, tname in pairs({shared.technologies.hive_labs, shared.technologies.hive_barracks}) do
    local tech = force.technologies[tname]
    if tech and not tech.researched then tech.researched = true end
  end
  for _, rname in pairs({shared.recipes.hive_lab, shared.recipes.extractor, shared.recipes.hive_barracks}) do
    local recipe = force.recipes[rname]
    if recipe then recipe.enabled = true end
  end
end

local function complete(entity, hive_record)
  if not (entity and entity.valid) then return end
  if hive_record then hive_record.building_until_tick = nil end
  Safe.call("anchor.minable_lock", function() entity.minable_flag = false end)

  M.unlock_basics(entity.force)
end

local function warn_if_silent_land(record)
  local entity = record and record.entity
  if not (entity and entity.valid and record.owner_player_index) then return end
  local ore = entity.surface.count_entities_filtered{
    position = entity.position, radius = shared.economy.field_range, type = "resource", limit = 1
  }
  if ore > 0 then return end
  local player = game.get_player(record.owner_player_index)
  if player and player.valid then
    player.print({"message.hm-hive-silent-land"})
  end
end

-- A storage chest belongs to a Hatchery. One whose Hatchery is gone is removed, and
-- what it held moves to a storage that is still in use.
local function remove_orphan_storage(s)
  local kept, any
  for id, record in pairs(s.hive_storage) do
    if not (record.entity and record.entity.valid) then
      s.hive_storage[id] = nil
    elseif record.chest and record.chest.valid then
      kept = kept or {}
      kept[record.chest.unit_number] = true
      any = record.chest
    end
  end
  for _, surface in pairs(game.surfaces) do
    local orphans
    for _, chest in pairs(Find.by_name(surface, shared.entities.hive_storage)) do
      if chest.valid and not (kept and kept[chest.unit_number]) then
        orphans = orphans or {}
        orphans[#orphans + 1] = chest
      end
    end
    for _, chest in pairs(orphans or {}) do
      local inv = chest.get_inventory(defines.inventory.chest)
      local to = any and any.valid and any.get_inventory(defines.inventory.chest)
      if inv and to then
        for i = 1, #inv do
          if inv[i].valid_for_read then to.insert(inv[i]) end
        end
      end
      log_anchor("orphan storage removed at " .. serpent.line(chest.position))
      chest.destroy()
    end
  end
end

-- Whatever went wrong before, a hive player always has a Hatchery: one on the map,
-- one rooting, or the item to place one.
local function hand_out_missing_hives(s)
  for player_index in pairs(s.joined_players or {}) do
    local player = game.get_player(player_index)
    if player and player.valid and player.connected and M.ensure_hive_available(player) then
      player.print({"message.hm-hive-regranted"})
    end
  end
end

function M.tick()
  local s = State.get()
  Safe.call("anchor.orphan_storage", function() remove_orphan_storage(s) end)
  Safe.call("anchor.missing_hives", function() hand_out_missing_hives(s) end)
  if not s.pending_anchor_constructions then return end

  local now = game.tick
  local to_finish
  for unit_number, record in pairs(s.pending_anchor_constructions) do
    if not (record.entity and record.entity.valid) then
      s.pending_anchor_constructions[unit_number] = nil
    elseif now >= (record.deadline_tick or 0) then
      to_finish = to_finish or {}
      to_finish[#to_finish + 1] = unit_number
    end
  end

  if not to_finish then return end
  for _, unit_number in ipairs(to_finish) do
    local record = s.pending_anchor_constructions[unit_number]
    if record then
      complete(record.entity, Hive.get_storage(record.entity))
      s.pending_anchor_constructions[unit_number] = nil
      log_anchor("complete unit=" .. tostring(unit_number)
                 .. " player=" .. tostring(record.owner_player_index))
      update_permission_group(record.owner_player_index)
      Guidance.on_hive_built(record.entity, record.owner_player_index)
      warn_if_silent_land(record)
    end
  end
end

return M
