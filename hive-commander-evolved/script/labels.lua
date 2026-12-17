local shared  = require("shared")
local State   = require("script.state")
local Safe    = require("script.safe")
local Hive    = require("script.hive")

local M = {}
local FLOW_NAME    = "hm-pollution-flow"
local LABEL_NAME   = "hm-pollution-readout"
local SCIENCE_NAME = "hm-science-readout"
local CREATURE_NAME = "hm-creature-readout"

local CREATURE_ITEM = "hm-creature-small-biter"

local THRESHOLD_LOW = 100
local COLOR_HEALTHY = {r = 0.65, g = 1.00, b = 0.40, a = 1}
local COLOR_LOW     = {r = 1.00, g = 0.65, b = 0.20, a = 1}
local COLOR_EMPTY   = {r = 1.00, g = 0.35, b = 0.35, a = 1}

local function count_in_chests_creatures()
  local total = 0
  for _, surface in pairs(game.surfaces) do
    local chests = surface.find_entities_filtered{name = shared.entities.hive_storage}
    for _, chest in pairs(chests) do
      if chest and chest.valid then
        local inv = chest.get_inventory(defines.inventory.chest)
        if inv then total = total + inv.get_item_count(CREATURE_ITEM) end
      end
    end
  end
  return total
end

local function count_in_chests_pollution()
  local total = 0
  for _, surface in pairs(game.surfaces) do
    local chests = surface.find_entities_filtered{name = shared.entities.hive_storage}
    for _, chest in pairs(chests) do
      if chest and chest.valid then
        local inv = chest.get_inventory(defines.inventory.chest)
        if inv then total = total + inv.get_item_count(shared.items.pollution) end
      end
    end
  end
  return total
end

local function count_in_chests_science()
  local total = 0
  for _, surface in pairs(game.surfaces) do
    local chests = surface.find_entities_filtered{name = shared.entities.hive_storage}
    for _, chest in pairs(chests) do
      if chest and chest.valid then
        local inv = chest.get_inventory(defines.inventory.chest)
        if inv then total = total + inv.get_item_count(shared.items.pollution_science_pack) end
      end
    end
  end
  return total
end

local function count_in_players_creatures()
  local total = 0
  local s = State.get()
  for player_index in pairs(s.joined_players) do
    local player = game.get_player(player_index)
    if player and player.valid then
      local inv = player.get_main_inventory()
      if inv then total = total + inv.get_item_count(CREATURE_ITEM) end
      local cursor = player.cursor_stack
      if cursor and cursor.valid_for_read and cursor.name == CREATURE_ITEM then
        total = total + cursor.count
      end
    end
  end
  return total
end

local function count_in_players_pollution()
  local total = 0
  local s = State.get()
  for player_index in pairs(s.joined_players) do
    local player = game.get_player(player_index)
    if player and player.valid then
      local inv = player.get_main_inventory()
      if inv then total = total + inv.get_item_count(shared.items.pollution) end
      local cursor = player.cursor_stack
      if cursor and cursor.valid_for_read and cursor.name == shared.items.pollution then
        total = total + cursor.count
      end
    end
  end
  return total
end

local function count_in_players_science()
  local total = 0
  local s = State.get()
  for player_index in pairs(s.joined_players) do
    local player = game.get_player(player_index)
    if player and player.valid then
      local inv = player.get_main_inventory()
      if inv then total = total + inv.get_item_count(shared.items.pollution_science_pack) end
      local cursor = player.cursor_stack
      if cursor and cursor.valid_for_read and cursor.name == shared.items.pollution_science_pack then
        total = total + cursor.count
      end
    end
  end
  return total
end

local function count_all_pollution()
  return count_in_chests_pollution() + count_in_players_pollution()
end

local function count_all_science()
  return count_in_chests_science() + count_in_players_science()
end

local function count_all_creatures()
  return count_in_chests_creatures() + count_in_players_creatures()
end

local function count_all_nests()
  local total = 0
  for _, hive in pairs(Hive.all()) do
    if hive and hive.valid then
      local r = shared.ranges.hive
      local pos = hive.position
      total = total + hive.surface.count_entities_filtered{
        area = {{pos.x - r, pos.y - r}, {pos.x + r, pos.y + r}},
        type = "unit-spawner"
      }
    end
  end
  return total
end

local function count_chemical_hives()
  local total = 0
  for _, surface in pairs(game.surfaces) do
    total = total + #surface.find_entities_filtered{name = shared.entities.chemical_hive, force = shared.force_name}
  end
  return total
end

local function color_band(cap)
  if cap <= 0 then return "empty", COLOR_EMPTY
  elseif cap < THRESHOLD_LOW then return "low", COLOR_LOW end
  return "healthy", COLOR_HEALTHY
end

local function fmt_pollution(c) return "[item=" .. shared.items.pollution .. "] " .. tostring(c) end
local function fmt_science(c) return "[item=" .. shared.items.pollution_science_pack .. "] " .. tostring(c) end
local function fmt_creature(c) return "[item=" .. CREATURE_ITEM .. "] " .. tostring(c) end

local function get_flow(player)
  if not (player and player.valid and player.gui and player.gui.top) then return nil end
  return player.gui.top[FLOW_NAME]
end

local function ensure_labels(player)
  local flow = get_flow(player)
  if not flow then flow = player.gui.top.add{type = "flow", name = FLOW_NAME, direction = "horizontal"} end
  local pollution = flow[LABEL_NAME]
  if not pollution or not pollution.valid then
    pollution = flow.add{type = "label", name = LABEL_NAME, caption = ""}
    Safe.call("labels.heading_font", function() pollution.style.font = "heading-1-label" end)
  end
  local science = flow[SCIENCE_NAME]
  if not science or not science.valid then
    science = flow.add{type = "label", name = SCIENCE_NAME, caption = ""}
    Safe.call("labels.heading_font", function() science.style.font = "heading-1-label" end)
    science.style.left_margin = 10
  end
  local creatures = flow[CREATURE_NAME]
  if not creatures or not creatures.valid then
    creatures = flow.add{type = "label", name = CREATURE_NAME, caption = ""}
    Safe.call("labels.heading_font", function() creatures.style.font = "heading-1-label" end)
    creatures.style.left_margin = 10
  end
  return pollution, science, creatures
end

local function tick_player(player)
  if not (player and player.valid and player.connected) then return end
  if not State.get().joined_players[player.index] then return end

  local cap = count_all_pollution()
  local sci = count_all_science()
  local creatures = count_all_creatures()

  local nests = count_all_nests()
  local per_min = nests * shared.recruit.per_spawner_per_second * 60
  local chem_hives = count_chemical_hives()
  local packs_per_min = chem_hives * 12

  local band, color = color_band(cap)
  local p_label, s_label, c_label = ensure_labels(player)
  if not (p_label and p_label.valid and s_label and s_label.valid and c_label and c_label.valid) then return end

  p_label.caption = fmt_pollution(cap)
  p_label.style.font_color = color

  local conv_income = 0
  local world_pollution = 0
  pcall(function()
    conv_income = remote.call("hive_reboot", "get_pollution_income") or 0
    world_pollution = remote.call("hive_reboot", "get_world_pollution") or 0
  end)

  local growth_stats = { count = 0, world_per_min = 0, hive_per_min = 0 }
  pcall(function()
    local TG = require("script.toxic_growth")
    growth_stats = TG.get_stats()
  end)

  -- Тултип загрязнения — один блок, весь на ключах.
  p_label.tooltip = {"",
    {"gui.hm-poll-tip",
      tostring(cap),
      tostring(nests),
      string.format("%.1f", per_min)},
    {"gui.hm-poll-conv",
      string.format("%.0f", world_pollution),
      string.format("%.1f", conv_income)},
    {"gui.hm-poll-growth",
      tostring(growth_stats.count),
      tostring(growth_stats.world_per_min),
      tostring(growth_stats.hive_per_min)},
    {"gui.hm-poll-foot"}
  }

  s_label.caption = fmt_science(sci)
  s_label.tooltip = {"gui.hm-sci-tip",
    tostring(sci),
    tostring(chem_hives),
    tostring(packs_per_min)
  }

  c_label.caption = fmt_creature(creatures)
  c_label.tooltip = {"gui.hm-crea-tip",
    tostring(creatures),
    tostring(nests),
    string.format("%.1f", per_min)
  }
end

function M.tick()
  for _, player in pairs(game.connected_players) do
    tick_player(player)
  end
end

function M.cleanup_legacy_labels() end
return M
