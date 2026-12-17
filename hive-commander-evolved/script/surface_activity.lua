-- Учёт активных поверхностей. Поверхность считается активной, если
-- на ней есть хотя бы один подключённый игрок (директор или инженер).
-- Тяжёлые сканы мода обрабатывают только активные поверхности.

local State = require("script.state")

local M = {}

-- Пересобирает список активных поверхностей.
function M.recompute()
  local active = {}
  for _, player in pairs(game.connected_players) do
    if player.valid and player.surface and player.surface.valid then
      active[player.surface.index] = true
    end
  end
  State.get().active_surfaces = active
end

-- Проверяет, активна ли поверхность сейчас.
function M.is_active(surface)
  if not (surface and surface.valid) then return false end
  local active = State.get().active_surfaces
  return active ~= nil and active[surface.index] == true
end

-- Ленивая проверка — пересчитывает не чаще одного раза в 30 тиков.
function M.check_now()
  if game.tick % 30 == 0 then
    M.recompute()
  end
end

return M
