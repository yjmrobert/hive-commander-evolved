-- Учёт активных поверхностей. Поверхность считается активной, если
-- на ней есть хотя бы один подключённый игрок (директор или инженер).
-- Тяжёлые сканы мода обрабатывают только активные поверхности.

local M = {}

local active = {}
local last_tick = -1

-- Пересобирает список активных поверхностей.
function M.recompute()
  active = {}
  for _, player in pairs(game.connected_players) do
    if player.valid and player.surface and player.surface.valid then
      active[player.surface.index] = true
    end
  end
end

-- Проверяет, активна ли поверхность сейчас.
function M.is_active(surface)
  if not (surface and surface.valid) then return false end
  return active[surface.index] == true
end

-- Ленивая проверка — пересчитывает не чаще одного раза в 30 тиков.
function M.check_now()
  if game.tick - last_tick >= 30 then
    last_tick = game.tick
    M.recompute()
  end
end

return M
