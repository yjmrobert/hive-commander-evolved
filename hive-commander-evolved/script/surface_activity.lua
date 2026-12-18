-- Tracks active surfaces. A surface is active when
-- at least one connected player (director or engineer) is on it.
-- The mod's heavy scans only process active surfaces.

local State = require("script.state")

local M = {}

-- Rebuilds the list of active surfaces.
function M.recompute()
  local active = {}
  for _, player in pairs(game.connected_players) do
    if player.valid and player.surface and player.surface.valid then
      active[player.surface.index] = true
    end
  end
  State.get().active_surfaces = active
end

-- Checks whether a surface is active now.
function M.is_active(surface)
  if not (surface and surface.valid) then return false end
  local active = State.get().active_surfaces
  return active ~= nil and active[surface.index] == true
end

-- Lazy check: recomputes at most once every 30 ticks.
function M.check_now()
  if game.tick % 30 == 0 then
    M.recompute()
  end
end

return M
