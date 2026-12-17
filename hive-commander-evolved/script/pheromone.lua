-- Феромоны и феромонный вентиль полностью удалены в 1.6.0.
-- Файл оставлен как заглушка: main.lua и creatures.lua всё ещё вызывают
-- Pheromone.reset / Pheromone.tick / Pheromone.on_crafted / consume_disgorge_flag —
-- они теперь no-op, никаких ошибок не вызывают.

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
