-- Places real buildings from a real player's cursor and checks they survive.
-- script.test_arg selects the role: "ignored" (never answered the prompt),
-- "rejected" (clicked Reject), or "hive" (joined).
local role = script.test_arg or "ignored"
local fails, checks = {}, 0
local function check(ok, msg)
  checks = checks + 1
  log("[hm-test] " .. (ok and "PASS " or "FAIL ") .. role .. ": " .. msg)
  if not ok then fails[#fails + 1] = msg end
end

local POS = {
  ["stone-furnace"] = {10, 0}, ["transport-belt"] = {14, 0}, ["inserter"] = {16, 0},
  ["assembling-machine-1"] = {20, 0}, ["small-electric-pole"] = {24, 0},
  ["gun-turret"] = {28, 0}, ["iron-chest"] = {32, 0}, ["burner-mining-drill"] = {36, 0},
}

local function place(p, item, pos)
  p.cursor_stack.set_stack{name = item, count = 5}
  p.build_from_cursor{position = pos}
end

local function setup(p)
  local s = p.surface
  s.request_to_generate_chunks({0, 0}, 4); s.force_generate_chunk_requests()
  local tiles = {}
  for x = -64, 64 do for y = -64, 64 do tiles[#tiles+1] = {name = "grass-1", position = {x, y}} end end
  s.set_tiles(tiles)
  for _, e in pairs(s.find_entities_filtered{area = {{-64,-64},{64,64}}}) do
    if e.type ~= "character" then e.destroy() end
  end
end

local steps = {}
if role ~= "hive" and role ~= "mined" then
  steps[10] = function(p)
    for x = 33, 39 do for y = -3, 3 do p.surface.create_entity{name = "iron-ore", position = {x, y}, amount = 100} end end
    for item, pos in pairs(POS) do place(p, item, pos) end end
  steps[40] = function(p)
    for item, pos in pairs(POS) do
      check(p.surface.count_entities_filtered{name = item, position = pos, radius = 2} == 1, item .. " stays after placing")
    end
    p.cursor_stack.set_stack{name = "iron-chest", count = 5}
    p.build_from_cursor{position = {10, 10}, build_mode = defines.build_mode.forced}
    p.surface.create_entity{name = "entity-ghost", inner_name = "lab", position = {20, 12}, force = p.force, raise_built = true}
  end
  steps[60] = function(p)
    check(p.surface.count_entities_filtered{ghost_name = "iron-chest", position = {10, 10}, radius = 2} == 1, "shift-click ghost stays")
    check(p.surface.count_entities_filtered{ghost_name = "lab"} == 1, "ghost stays")
    -- Opening non-entity things must not trip the per-tick GUI check.
    p.opened = game.create_inventory(10)
    log("[hm-test] opened " .. tostring(p.opened and p.opened.object_name))
    check(p.force.name == "player", "on the engineer force")
    check(p.is_shortcut_available("hm-orbital-drop"), "engineer has the orbital drop")
    local timer = p.gui.top["hm-orbital-drop-flow"] and p.gui.top["hm-orbital-drop-flow"]["hm-orbital-drop-timer"]
    check(timer and timer.caption[1] == "gui.hm-orbital-drop-ready", "engineer sees that the drop is ready")
    remote.call("hm_test", "event", "on_lua_shortcut", {player_index = 1, prototype_name = "hm-orbital-drop"})
    check(p.cursor_stack.valid_for_read and p.cursor_stack.name == "hm-orbital-drop", "the shortcut hands over the drop marker")
    p.build_from_cursor{position = {-20, -20}}
  end
  steps[70] = function(p)
    local area = {{-23, -23}, {-17, -17}}
    local turrets = p.surface.find_entities_filtered{name = "gun-turret", area = area}
    check(#turrets == 4 and p.surface.count_entities_filtered{name = "stone-wall", area = area} == 20, "orbital drop lands four turrets in a ring of walls")
    check(turrets[1] and turrets[1].get_inventory(defines.inventory.turret_ammo).get_item_count() == 25 and turrets[1].force == p.force, "dropped turrets are loaded and belong to the engineer")
    check(not p.is_shortcut_available("hm-orbital-drop"), "orbital drop is on cooldown")
    local flow = p.gui.top["hm-orbital-drop-flow"]
    local timer = flow and flow["hm-orbital-drop-timer"]
    log("[hm-test] drop timer " .. serpent.line(timer and timer.caption))
    check(timer and timer.caption[1] == "gui.hm-orbital-drop-wait" and timer.caption[2]:find("^[45]:%d%d$") and flow["hm-orbital-drop-bar"].value < 0.05, "engineer sees the cooldown counting down")
    place(p, "hm-orbital-drop", {-40, -20})
  end
  steps[80] = function(p)
    check(p.surface.count_entities_filtered{name = "gun-turret", area = {{-44, -24}, {-36, -16}}} == 0, "no second drop during the cooldown")
    check(p.surface.count_entities_filtered{name = "hm-orbital-drop-marker"} == 0, "the drop marker never stays on the map")
  end
  steps[100] = function(p) script.finish_test(#fails == 0 and checks > 0) end
end

if role == "mined" then
  steps.ok = function() return #fails == 0 and checks > 0 end
  require("mined")(steps, check)
end

if role == "hive" then
  steps.seen = {}
  steps.ok = function() return #fails == 0 and checks > 0 end
  require("hive")(steps, check, place)
end

script.on_event(defines.events.on_tick, function(e)
  local p = game.players[1]
  if not p then return end
  if game.tick == 5 then
    setup(p)
    p.force.character_build_distance_bonus = 100
    log("[hm-test] player controller=" .. p.controller_type .. " character=" .. tostring(p.character ~= nil))
    if role == "rejected" then remote.call("hm_test", "call", "director", "reject", p) end
  end
  local f = steps[game.tick]
  if f then f(p) end
end)

if role == "hive" then
  local watch = {"biter-spawner", "spitter-spawner", "small-worm-turret", "hm-small-biter", "hm-small-spitter", "hm-wriggler"}
  local last = {}
  script.on_nth_tick(5, function()
    for _, n in pairs(watch) do
      local c = game.surfaces[1].count_entities_filtered{name = n}
      if c ~= (last[n] or 0) then log("[hm-test] tick " .. game.tick .. " " .. n .. " " .. (last[n] or 0) .. " -> " .. c) end
      last[n] = c
      if c > 0 then steps.seen[n] = true end
    end
  end)
  script.on_event(defines.events.on_entity_died, function(e)
    log("[hm-test] died " .. e.entity.name .. " by " .. (e.force and e.force.name or "?") .. " cause " .. (e.cause and e.cause.valid and e.cause.name or "?"))
  end)
end
