-- Конвертация world pollution в hive pollution.
-- Два источника дохода:
--   1. 20% от прироста загрязнения (когда инженер строится).
--   2. 0.1% от текущего общего загрязнения (медленный, но постоянный).

local shared = require("shared")
local Find = require("script.find")

local M = {}

local INTERVAL_TICKS = 60
local FACTOR_DELTA   = 0.2
local FACTOR_TOTAL   = 0.001

-- Кэш для отображения в тултипе: последняя посчитанная ставка.
-- Хранится в storage, чтобы labels.lua мог её прочитать.
local function get_snapshot()
  local s = storage or global
  if not s.his_pollution_snapshot then s.his_pollution_snapshot = {} end
  return s.his_pollution_snapshot
end

local function get_stats()
  local s = storage or global
  s.his_pollution_stats = s.his_pollution_stats or { delta_income = 0, total_income = 0, current_total = 0 }
  return s.his_pollution_stats
end

-- Публичная функция для labels.lua.
function M.get_income_per_minute()
  local stats = get_stats()
  return (stats.delta_income or 0) + (stats.total_income or 0)
end

function M.get_last_total_world_pollution()
  local stats = get_stats()
  return stats.current_total or 0
end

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

local function add_pollution(amount)
  if amount <= 0 then return 0 end
  local chests = find_all_storage_chests()
  if #chests == 0 then return 0 end
  local inv = chests[1].get_inventory(defines.inventory.chest)
  if not inv then return 0 end
  local added = 0
  pcall(function()
    added = inv.insert{name = shared.items.pollution, count = amount}
  end)
  return added or 0
end

function M.tick()
  if game.tick % INTERVAL_TICKS ~= 0 then return end

  local snapshot = get_snapshot()
  local stats = get_stats()

  local total_gained = 0
  local total_current = 0

  for _, surface in pairs(game.surfaces) do
    local ok, current = pcall(function() return surface.get_total_pollution() end)
    if ok and type(current) == "number" then
      total_current = total_current + current
      local previous = snapshot[surface.index]
      snapshot[surface.index] = current
      if previous and current > previous then
        total_gained = total_gained + (current - previous)
      end
    end
  end

  local delta_income = total_gained * FACTOR_DELTA
  local total_income = total_current * FACTOR_TOTAL
  local income = math.floor(delta_income + total_income)

  -- Сохраняем ставку для отображения (в минуту = ×60).
  stats.delta_income = delta_income * 60
  stats.total_income = total_income * 60
  stats.current_total = total_current

  if income > 0 then
    add_pollution(income)
  end
end

function M.on_init()
  local s = storage or global
  s.his_pollution_snapshot = {}
  s.his_pollution_stats = { delta_income = 0, total_income = 0, current_total = 0 }
end

return M
