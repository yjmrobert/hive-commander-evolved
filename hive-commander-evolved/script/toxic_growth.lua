-- Spore Bloom: pollutes the air around it and pushes evolution up.

local shared    = require("shared")
local State     = require("script.state")
local Force     = require("script.force")
local Find = require("script.find")

local M = {}

local EMIT_INTERVAL_TICKS = 60
local EMIT_AMOUNT         = 10
local EVOLUTION_PER_MINUTE = shared.economy.bloom_evolution_per_minute
local GROWTH_NAME         = "hm-toxic-growth"

M.EMIT_INTERVAL_TICKS = EMIT_INTERVAL_TICKS
M.EMIT_AMOUNT         = EMIT_AMOUNT
M.EVOLUTION_PER_MINUTE = EVOLUTION_PER_MINUTE

-- Public API for labels.lua.
-- IMPORTANT: find_entities_filtered does not filter the container type by force
-- in Factorio 2.0, so search by name only.
function M.get_stats()
  local count = 0
  for _, surface in pairs(game.surfaces) do
    if surface and surface.valid then
      count = count + #Find.by_name(surface, GROWTH_NAME)
    end
  end

  return {
    count         = count,
    world_per_min = count * EMIT_AMOUNT * 60,
    hive_per_min  = 0,
    evolution_per_hour = count * EVOLUTION_PER_MINUTE * 60 * 100,
    per_growth_world_per_min = EMIT_AMOUNT * 60,
    per_growth_hive_per_min  = 0,
    per_growth_per_sec       = EMIT_AMOUNT,
  }
end

function M.tick()
  if game.tick % EMIT_INTERVAL_TICKS ~= 0 then return end

  for _, surface in pairs(game.surfaces) do
    if surface and surface.valid then
      local growths = Find.by_name(surface, GROWTH_NAME)
      local blooms = 0
      for _, growth in pairs(growths) do
        if growth and growth.valid then
          surface.pollute(growth.position, EMIT_AMOUNT)
          blooms = blooms + 1
        end
      end
      -- Each bloom adds evolution the way time does in the base game: less
      -- the higher it already is.
      if blooms > 0 then
        local enemy = Force.get_enemy()
        local evo = enemy.get_evolution_factor(surface)
        local gain = blooms * EVOLUTION_PER_MINUTE * (EMIT_INTERVAL_TICKS / 3600) * (1 - evo) * (1 - evo)
        if gain > 0 then enemy.set_evolution_factor(math.min(1, evo + gain), surface) end
      end
    end
  end
end

return M
