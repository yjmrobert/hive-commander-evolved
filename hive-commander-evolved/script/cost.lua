-- Pollution arithmetic, build cost, and the consume / charge / refund flow.
local shared  = require("shared")
local State   = require("script.state")
local Find = require("script.find")

local M = {}

-- Все сундуки во всех поверхностях
local function find_all_storage_chests()
  local result = {}
  for _, surface in pairs(game.surfaces) do
    local chests = Find.by_name(surface, shared.entities.hive_storage)
    for _, chest in pairs(chests) do
      if chest and chest.valid then result[#result + 1] = chest end
    end
  end
  return result
end

-- СУММАРНОЕ загрязнение: сундуки + инвентари всех игроков улья
local function total_pollution()
  local total = 0
  for _, chest in pairs(find_all_storage_chests()) do
    local inv = chest.get_inventory(defines.inventory.chest)
    if inv then total = total + inv.get_item_count(shared.items.pollution) end
  end
  local s = State.get()
  for player_index in pairs(s.joined_players) do
    local player = game.get_player(player_index)
    if player and player.valid then
      local inv = player.get_main_inventory()
      if inv then total = total + inv.get_item_count(shared.items.pollution) end
    end
  end
  return total
end

-- СПИСЫВАЕМ: сначала из сундуков, потом из инвентарей
local function spend_pollution(amount)
  if amount <= 0 then return true end
  local remaining = amount

  for _, chest in pairs(find_all_storage_chests()) do
    if remaining <= 0 then break end
    local inv = chest.get_inventory(defines.inventory.chest)
    if inv then
      local have = inv.get_item_count(shared.items.pollution)
      local take = math.min(have, remaining)
      if take > 0 then
        inv.remove{name = shared.items.pollution, count = take}
        remaining = remaining - take
      end
    end
  end

  if remaining > 0 then
    local s = State.get()
    for player_index in pairs(s.joined_players) do
      if remaining <= 0 then break end
      local player = game.get_player(player_index)
      if player and player.valid then
        local inv = player.get_main_inventory()
        if inv then
          local have = inv.get_item_count(shared.items.pollution)
          local take = math.min(have, remaining)
          if take > 0 then
            inv.remove{name = shared.items.pollution, count = take}
            remaining = remaining - take
          end
        end
      end
    end
  end
  return remaining <= 0
end

function M.unit_pollution_value(unit_name) return 1 end

function M.build_cost(entity_name)
  local override = shared.build_costs[entity_name]
  if override then return override end
  return shared.fallback_build_cost
end

-- Списываем загрязнение (с любой поверхности/позиции — берём из общего пула)
function M.consume(surface, position, amount, reach)
  if amount <= 0 then return true end
  local need = math.ceil(amount)
  local have = total_pollution()
  if have < need then
    return false, "insufficient", {need = need, have = have}
  end
  spend_pollution(need)
  return true
end

function M.charge_build(surface, position, entity_name)
  return M.consume(surface, position, M.build_cost(entity_name), 0)
end

function M.refund_player_item(player_index, item_name, count)
  if not (player_index and item_name) then return end
  count = count or 1
  local player = game.get_player(player_index)
  if not (player and player.valid) then return end
  local inv = player.get_main_inventory()
  if inv then inv.insert{name = item_name, count = count} end
end

function M.print_charge_failure(player_index, reason, info)
  if not player_index then return end
  local p = game.get_player(player_index)
  if not (p and p.valid) then return end
  if reason == "no_hive" then
    p.print({"message.hm-no-hive-in-range"})
  elseif info and info.need and info.have then
    p.print({"message.hm-insufficient-resources", tostring(info.have), tostring(info.need)})
  else
    p.print({"message.hm-insufficient-resources-generic"})
  end
end

function M.total_pollution()
  local total = 0
  for _, surface in pairs(game.surfaces) do
    local chests = Find.by_name(surface, shared.entities.hive_storage)
    for _, chest in pairs(chests) do
      if chest and chest.valid then
        local inv = chest.get_inventory(defines.inventory.chest)
        if inv then total = total + inv.get_item_count(shared.items.pollution) end
      end
    end
  end
  return total
end

return M
