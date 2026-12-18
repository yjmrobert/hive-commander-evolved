-- Pheromones and the pheromone vent were removed completely in 1.6.0.
-- The file is kept as a stub: main.lua and creatures.lua still call
-- Pheromone.reset / Pheromone.tick / Pheromone.on_crafted / consume_disgorge_flag —
-- they are now no-ops and raise no errors.

local M = {}

function M.reset() end
function M.tick() end
function M.check_unlock() end
function M.check_unlock_silent() end
function M.on_crafted(event) end
function M.consume_disgorge_flag(burst) return false end
function M.for_player(s, player_index) return nil end
function M.all(s) return {} end

return M
