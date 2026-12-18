-- Prices and the charge / refund flow. Everything is paid from the hive's
-- shared pool of minerals and gas (see economy.lua).
local shared  = require("shared")
local Economy = require("script.economy")

local M = {}

-- A plain number is a price in minerals.
function M.price(amount)
  if type(amount) == "table" then return amount end
  return shared.price(amount or 0, 0)
end

function M.unit_pollution_value(unit_name) return 1 end

function M.build_cost(entity_name)
  return shared.build_costs[entity_name] or shared.fallback_build_cost
end

-- Charge `amount` (a price table, or a number of minerals) to the pool.
-- surface, position and reach are kept for callers from before the shared pool.
function M.consume(surface, position, amount, reach)
  local price = M.price(amount)
  local ok, short = Economy.spend(price)
  if ok then return true end
  return false, "insufficient", short
end

function M.charge_build(surface, position, entity_name)
  return M.consume(surface, position, M.build_cost(entity_name), 0)
end

function M.refund(amount, fraction)
  return Economy.refund(M.price(amount), fraction)
end

M.format = Economy.format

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
  elseif info and info.need and info.have and info.resource then
    p.print({"message.hm-not-enough-" .. info.resource, tostring(info.have), tostring(info.need)})
  else
    p.print({"message.hm-insufficient-resources-generic"})
  end
end

-- Kept under its old name for the remote interface: the minerals in the pool.
function M.total_pollution()
  return Economy.get("minerals")
end

return M
