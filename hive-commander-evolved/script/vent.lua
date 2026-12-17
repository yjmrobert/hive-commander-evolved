-- Pheromone Vent полностью удалён.
-- Этот файл остаётся как заглушка, чтобы require("script.vent") не падал
-- в других модулях (scan.lua, creatures.lua, pheromone.lua).

local M = {}

function M.tick(tick) end
function M.on_built(entity, player_index) end
function M.placer_hive(player_index) return nil end
function M.closest_non_full_for_unit(unit, network) return nil end
function M.on_mode_crafted(event) end

-- Используется pheromone.lua для Release Pheromones (игрок).
-- Остаётся живой — ищет ближайшего врага.
function M.find_dispatch_target(surface, position, hive_force)
  if not (surface and surface.valid) then return nil end
  local enemy = surface.find_nearest_enemy{
    position     = position,
    max_distance = 2000,
    force        = hive_force
  }
  if enemy and enemy.valid then return enemy.position end
  local player_force = game.forces.player
  if not player_force then return nil end
  local found = surface.find_entities_filtered{
    force = player_force, is_military_target = true, limit = 1
  }
  if found and found[1] and found[1].valid then return found[1].position end
  found = surface.find_entities_filtered{force = player_force, limit = 1}
  if found and found[1] and found[1].valid then return found[1].position end
  return nil
end

return M
