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
  M.update_gui(player)
end

-- The readout at the top of an engineer's screen: a button that works like the
-- shortcut, the time left on the cooldown, and a bar that fills as it runs out.
local FLOW, BUTTON, LABEL, BAR = "hm-orbital-drop-flow", "hm-orbital-drop-button", "hm-orbital-drop-timer", "hm-orbital-drop-bar"

function M.update_gui(player)
  if not (player and player.valid and player.connected) then return end
  local flow = player.gui.top[FLOW]
  if is_hive(player) then
    if flow then flow.destroy() end
    return
  end
  if not flow then
    flow = player.gui.top.add{type = "flow", name = FLOW, direction = "horizontal"}
    flow.style.vertical_align = "center"
    flow.add{type = "sprite-button", name = BUTTON, sprite = "item/" .. D.turret, tooltip = {"shortcut-description." .. D.shortcut}}
    local label = flow.add{type = "label", name = LABEL}
    label.style.font = "heading-2"
    label.style.left_margin = 4
    local bar = flow.add{type = "progressbar", name = BAR, value = 1}
    bar.style.width = 100
    bar.style.height = 12
    bar.style.left_margin = 6
  end
  local ready = drops()[player.index]
  local left = ready and ready - game.tick or 0
  local label, bar = flow[LABEL], flow[BAR]
  if left <= 0 then
    label.caption = {"gui.hm-orbital-drop-ready"}
    label.style.font_color = {r = 0.55, g = 1, b = 0.45}
    bar.value = 1
    bar.style.color = {r = 0.35, g = 0.85, b = 0.30}
  else
    local seconds = math.ceil(left / 60)
    label.caption = {"gui.hm-orbital-drop-wait", string.format("%d:%02d", math.floor(seconds / 60), seconds % 60)}
    label.style.font_color = {r = 1, g = 0.70, b = 0.25}
    bar.value = math.max(0, math.min(1, 1 - left / cooldown_ticks()))
    bar.style.color = {r = 1, g = 0.60, b = 0.15}
  end
  local tip = {"gui.hm-orbital-drop-tip", tostring(settings.global[D.cooldown_setting].value)}
  label.tooltip, bar.tooltip = tip, tip
end

function M.on_gui_click(event)
  local element = event.element
  if not (element and element.valid and element.name == BUTTON) then return false end
  M.on_shortcut({player_index = event.player_index, prototype_name = D.shortcut})
  return true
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
  for _, player in pairs(game.connected_players) do M.update_gui(player) end
end

return M
