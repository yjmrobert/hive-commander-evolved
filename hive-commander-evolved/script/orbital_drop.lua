-- Orbital drop: the engineers' answer to the swarm. An engineer picks the
-- shortcut, clicks a free spot within build reach, and four loaded gun turrets
-- land inside a ring of walls. Each player has their own cooldown.
local shared = require("shared")
local State  = require("script.state")

local D = shared.orbital_drop
local M = {}

local function drops()
  local s = State.get()
  s.orbital_drops = s.orbital_drops or {}   -- player index -> tick when ready again
  return s.orbital_drops
end

local function cooldown_ticks()
  return settings.global[D.cooldown_setting].value * 3600
end

local function is_hive(player)
  return player.force.name == shared.force_name
end

-- The hive director gets no drops; everyone else has the shortcut unless it is cooling down.
function M.refresh_shortcut(player)
  if not (player and player.valid) then return end
  local ready = drops()[player.index]
  player.set_shortcut_available(D.shortcut, not is_hive(player) and not (ready and game.tick < ready))
end

local function best_ammo(force)
  for _, name in ipairs(D.ammo) do
    local recipe = force.recipes[name]
    if prototypes.item[name] and recipe and recipe.enabled then return name end
  end
  return D.ammo[#D.ammo]
end

local function land(surface, center, force)
  local x, y = center.x, center.y
  -- Whatever of the hive stands underneath is hit by the pod.
  for _, e in pairs(surface.find_entities_filtered{area = {{x - 3, y - 3}, {x + 3, y + 3}}, force = shared.force_name}) do
    if e.valid and e.is_entity_with_health then e.damage(D.impact_damage, force, "impact") end
  end
  surface.create_entity{name = "big-explosion", position = center}
  local ammo, built = best_ammo(force), 0
  for _, off in pairs({{-1, -1}, {1, -1}, {-1, 1}, {1, 1}}) do
    local turret = surface.create_entity{name = D.turret, position = {x + off[1], y + off[2]}, force = force, raise_built = true}
    if turret then
      turret.insert{name = ammo, count = D.magazines}
      built = built + 1
    end
  end
  for i = -3, 2 do
    for j = -3, 2 do
      if i == -3 or i == 2 or j == -3 or j == 2 then
        surface.create_entity{name = D.wall, position = {x + i + 0.5, y + j + 0.5}, force = force, raise_built = true}
      end
    end
  end
  return built
end

-- The shortcut button: put the drop marker in the engineer's hand.
function M.on_shortcut(event)
  if event.prototype_name ~= D.shortcut then return end
  local player = game.get_player(event.player_index)
  if not (player and player.valid) or is_hive(player) then return end
  local ready = drops()[player.index]
  if ready and game.tick < ready then
    player.print({"message.hm-orbital-drop-cooling", tostring(math.ceil((ready - game.tick) / 60))})
    return
  end
  if player.clear_cursor() then player.cursor_stack.set_stack{name = D.item, count = 1} end
end

function M.on_built(event)
  local entity = event.entity
  if not (entity and entity.valid and entity.name == D.marker) then return end
  local surface, center, force = entity.surface, entity.position, entity.force
  entity.destroy()
  local player = event.player_index and game.get_player(event.player_index)
  if not (player and player.valid) or is_hive(player) then return end
  local ready = drops()[player.index]
  if ready and game.tick < ready then
    player.print({"message.hm-orbital-drop-cooling", tostring(math.ceil((ready - game.tick) / 60))})
    return
  end
  if land(surface, center, force) == 0 then return end
  drops()[player.index] = game.tick + cooldown_ticks()
  player.clear_cursor()
  M.refresh_shortcut(player)
  player.print({"message.hm-orbital-drop-landed", tostring(settings.global[D.cooldown_setting].value)})
end

-- Once a second: hand the shortcut back to players whose cooldown ran out.
function M.tick(tick)
  if tick % 60 ~= 0 then return end
  local d = drops()
  for index, ready in pairs(d) do
    if tick >= ready then
      d[index] = nil
      local player = game.get_player(index)
      if player and player.valid then
        M.refresh_shortcut(player)
        if not is_hive(player) then player.print({"message.hm-orbital-drop-ready"}) end
      end
    end
  end
end

return M
