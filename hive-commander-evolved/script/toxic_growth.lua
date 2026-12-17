-- Токсичный нарост: раз в секунду выбрасывает загрязнение в мир.

local shared    = require("shared")
local State     = require("script.state")
local Force     = require("script.force")

local M = {}

local EMIT_INTERVAL_TICKS = 60
local EMIT_AMOUNT         = 10
local CONVERSION_FACTOR   = 0.20
local GROWTH_NAME         = "hm-toxic-growth"

M.EMIT_INTERVAL_TICKS = EMIT_INTERVAL_TICKS
M.EMIT_AMOUNT         = EMIT_AMOUNT
M.CONVERSION_FACTOR   = CONVERSION_FACTOR

-- Публичный API для labels.lua.
-- ВАЖНО: container-тип не фильтруется по force в find_entities_filtered
-- в Factorio 2.0, поэтому ищем только по имени.
function M.get_stats()
  local count = 0
  for _, surface in pairs(game.surfaces) do
    if surface and surface.valid then
      count = count + #surface.find_entities_filtered{
        name = GROWTH_NAME,
      }
    end
  end

  return {
    count         = count,
    world_per_min = count * EMIT_AMOUNT * 60,
    hive_per_min  = math.floor(count * EMIT_AMOUNT * CONVERSION_FACTOR * 60),
    per_growth_world_per_min = EMIT_AMOUNT * 60,
    per_growth_hive_per_min  = math.floor(EMIT_AMOUNT * CONVERSION_FACTOR * 60),
    per_growth_per_sec       = EMIT_AMOUNT,
  }
end

function M.tick()
  if game.tick % EMIT_INTERVAL_TICKS ~= 0 then return end

  for _, surface in pairs(game.surfaces) do
    if surface and surface.valid then
      local growths = surface.find_entities_filtered{
        name = GROWTH_NAME,
      }
      for _, growth in pairs(growths) do
        if growth and growth.valid then
          surface.pollute(growth.position, EMIT_AMOUNT)
        end
      end
    end
  end
end

return M
