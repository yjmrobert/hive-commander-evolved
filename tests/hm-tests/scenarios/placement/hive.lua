-- The hive side: join, build the hive, then place every hive building.
return function(steps, check, place)
  local H = {x = 0, y = 0}
  local function call(m, f, ...) return remote.call("hm_test", "call", m, f, ...) end
  local function count(p, f) f.force = f.force or "hivemind"; return p.surface.count_entities_filtered(f) end
  local BUILD = {
    {"hm-hive-node", "hm-hive-node", {12, 0}}, {"hm-hive-lab", "hm-hive-lab", {-12, 0}},
    {"hm-hive-barracks", "hm-hive-barracks", {0, -12}},
    {"hm-mutation-altar", "hm-mutation-altar", {10, 10}}, {"hm-toxic-growth", "hm-toxic-growth", {-10, 10}},
  }
  local NESTS = {
    {"hm-small-worm", "small-worm-turret", {18, 8}},
  }
  local VENT, m0 = {-22.5, -20.5}, 0
  local function res() return remote.call("hive_reboot", "get_resources") end
  steps[9] = function(p)  -- an ore patch and a gas vent within reach of the hive
    for x = 20, 26 do for y = -24, -18 do p.surface.create_entity{name = "iron-ore", position = {x, y}, amount = 500} end end
    p.surface.create_entity{name = "crude-oil", position = VENT, amount = 100000}
  end
  steps[10] = function(p)
    p.character.teleport{30, 30}
    remote.call("hive_reboot", "join_hive", 1)
    check(p.force.name == "hivemind", "joined the hive force")
    check(p.controller_type == defines.controllers.god, "lost the character")
    check(p.get_main_inventory().get_item_count("hm-hive") == 1, "got a hive to place")
    check(not p.is_shortcut_available("hm-orbital-drop") and not p.gui.top["hm-orbital-drop-flow"], "the director has no orbital drop")
  end
  steps[20] = function(p)
    p.teleport{0, 5}; p.clear_cursor()
    p.cursor_stack.set_stack{name = "hm-hive", count = 1}
    p.get_main_inventory().remove{name = "hm-hive", count = 10}
    p.build_from_cursor{position = H}
    check(count(p, {name = "hm-hive"}) == 1, "hive placed")
  end
  steps[21] = function(p)
    p.surface.set_tiles({{name = "red-desert-1", position = {20, 20}}})
  end
  steps[30] = function(p)  -- an engineer building that the creep will reach
    p.surface.create_entity{name = "iron-chest", position = {5, 20}, force = "player"}
  end
  steps[2000] = function(p)
    local hive = p.surface.find_entities_filtered{name = "hm-hive"}[1]
    check(hive and not hive.minable_flag, "finished hive cannot be mined")
    check(count(p, {name = "hm-hive-storage"}) == 1, "hive has its storage")
    check(p.force.technologies["hm-hive-labs"].researched, "lab tech unlocked")
    p.force.technologies["hm-hive-spawners"].researched = true
    for name, t in pairs(p.force.technologies) do
      if name:sub(1, 3) == "hm-" and name ~= "hm-hive-supremacy" then t.researched = true end
    end
    call("force", "configure", p.force)
    local r = res(); m0 = r.minerals
    check(count(p, {name = "hm-drone"}) == 4 and r.mineral_drones == 4, "hatchery starts with four drones on minerals")
    check(m0 >= 400 and m0 < 500, "starting minerals granted (" .. m0 .. ")")
    check(p.force.recipes["hm-extractor"].enabled and p.force.recipes["hm-hive-barracks"].enabled, "extractor and spawning pool need no research")
  end
  steps[2700] = function(p)
    local r = res()
    check(r.minerals >= m0 + 15 and r.minerals_per_minute == 120, "drones bring minerals (" .. m0 .. " to " .. r.minerals .. ", " .. r.minerals_per_minute .. " a minute)")
    check(p.surface.count_entities_filtered{name = "iron-ore", area = {{19, -25}, {27, -17}}} == 49
      and p.surface.find_entities_filtered{name = "iron-ore", position = {23, -21}, radius = 1, limit = 1}[1].amount == 500, "gathering does not use the ore up")
    local hive = p.surface.find_entities_filtered{name = "hm-hive"}[1]
    check(call("economy", "reassign", hive, "gas") == false, "no gas drones without an extractor")
    check(call("economy", "buy_drone", hive, "minerals") == true and count(p, {name = "hm-drone"}) == 5, "bought a fifth drone")
    check(res().minerals == r.minerals - 75, "the drone cost 75 minerals")
    m0 = res().minerals
    place(p, "hm-extractor", {30, 30}); p.clear_cursor()
    check(count(p, {name = "hm-extractor"}) + count(p, {ghost_name = "hm-extractor"}) == 0, "extractor refused off a gas vent")
    check(res().minerals == m0, "a refused extractor costs nothing")
    place(p, "hm-extractor", VENT); p.clear_cursor()
  end
  steps[2710] = function(p)
    check(res().minerals <= m0 - 75 + 5, "extractor charged 75 minerals (" .. m0 .. " to " .. res().minerals .. ")")
  end
  steps[4400] = function(p)
    local hive = p.surface.find_entities_filtered{name = "hm-hive"}[1]
    check(count(p, {name = "hm-extractor"}) == 1, "extractor built on the vent by a worker")
    for i = 1, 3 do check(call("economy", "reassign", hive, "gas") == true, "drone " .. i .. " moved to gas") end
    check(call("economy", "reassign", hive, "gas") == false, "an extractor takes only three drones")
    call("economy", "add", "minerals", 50000)
    for i = 1, 14 do call("economy", "buy_drone", hive, "minerals") end
    local r = res()
    check(r.mineral_drones == 16 and r.gas_drones == 3, "hatchery saturates at 16 mineral drones (" .. r.mineral_drones .. ")")
  end
  steps[4490] = function(p)
    local r = res()
    check(r.gas > 0 and r.gas_per_minute == 75, "drones bring gas (" .. r.gas .. ", " .. r.gas_per_minute .. " a minute)")
    check(r.minerals_per_minute == 480, "saturated mineral income is 480 a minute (" .. r.minerals_per_minute .. ")")
    call("economy", "add", "gas", 50000)
  end
  steps[4500] = function(p)
    check(p.surface.count_tiles_filtered{name = "hm-creep"} > 1000, "creep grew")
    local s1 = p.get_quick_bar_slot(1, 1); local s2 = p.get_quick_bar_slot(2, 1)
    log("[hm-test] quick bar 1/1=" .. serpent.line(s1) .. " 2/1=" .. serpent.line(s2))
    check(s1 ~= nil and s2 ~= nil, "quick bar filled on both pages")
    place(p, "hm-hive-barracks", {60, 60})
  end
  steps[4510] = function(p)
    check(count(p, {name = "hm-hive-barracks"}) + count(p, {ghost_name = "hm-hive-barracks"}) == 0, "barracks refused off creep")
    p.clear_cursor()
    for _, b in pairs(BUILD) do place(p, b[1], b[3]); p.clear_cursor() end
    for _, b in pairs(NESTS) do place(p, b[1], b[3]); p.clear_cursor() end
  end
  steps[6500] = function(p)
    for _, b in pairs(BUILD) do check(count(p, {name = b[2]}) == 1, b[2] .. " built by a worker") end
    local lab = p.surface.find_entities_filtered{name = "hm-hive-lab"}[1]
    check(lab.get_inventory(defines.inventory.lab_input).get_item_count("hm-pollution-science-pack") == 0, "lab buys no packs while idle")
    local evo = game.map_settings.enemy_evolution
    evo.time_factor, evo.pollution_factor, evo.destroy_factor = 0, 0, 0
    steps.evo0 = game.forces.enemy.get_evolution_factor(p.surface)
    steps.gas0, steps.fury0 = res().gas, p.force.technologies["hm-unit-fury"].level
    p.force.add_research("hm-unit-fury")
    for _, b in pairs(NESTS) do check(count(p, {name = b[2], force = "enemy", position = b[3], radius = 1}) == 1, b[2] .. " built by a worker") end
    for name, n in pairs({["hm-hive-node"] = 4, ["hm-hive-barracks"] = 4}) do
      local have = p.get_main_inventory().get_item_count(name)
      log("[hm-test] item count " .. name .. "=" .. have)
    end
    local b = p.surface.find_entities_filtered{name = "hm-hive-barracks"}[1]
    p.opened = b
    local before = res().minerals
    local clicked = remote.call("hm_test", "click", 1, "hm-recruit-spitter-small")
    check(clicked and res().minerals == before, "spitters are locked below 10% evolution (clicked " .. tostring(clicked) .. ", " .. before .. " to " .. res().minerals .. ", evolution " .. game.forces.enemy.get_evolution_factor(p.surface) .. ")")
    p.opened = nil
    for i, u in pairs({"hm-small-biter", "hm-small-spitter", "hm-wriggler", "hm-destroyer-small"}) do
      call("production_queue", "add_task", p, {kind = "recruit", unit_name = u, count = 1, interval = 1, base_cost = 10,
        entity = b, pos = b.position, surface_index = b.surface.index})
    end
  end
  steps[7500] = function(p)
    for _, u in pairs({"hm-small-biter", "hm-small-spitter", "hm-wriggler", "hm-destroyer-small"}) do
      -- seen at any point: the destroyer may crush its own side
      check(steps.seen[u] or count(p, {name = u}) >= 1, u .. " recruited")
    end
    check(count(p, {type = "unit-spawner", force = "enemy", position = {0, 0}, radius = 25}) == 0, "no spawners appear in the hive")
    local fury = p.force.technologies["hm-unit-fury"]
    check(fury.level > steps.fury0 or p.force.research_progress > 0, "lab researches on packs bought with gas")
    check(res().gas - steps.gas0 <= 10, "research spent gas, against 21 of income (" .. steps.gas0 .. " to " .. res().gas .. ")")
    local e1 = game.forces.enemy.get_evolution_factor(p.surface)
    check(e1 > steps.evo0, "spore bloom pushes evolution (" .. steps.evo0 .. " to " .. e1 .. ")")
    for i = 1, 5 do p.surface.create_entity{name = "hm-small-biter", position = {12 + i, 14}, force = p.force} end
    local a = p.surface.find_entities_filtered{name = "hm-mutation-altar"}[1]
    call("production_queue", "add_task", p, {kind = "upgrade", unit_name = "hm-medium-biter", from_name = "hm-small-biter", count = 1, interval = 1,
      base_cost = 10, upgrade_consume = 5, upgrade_create = 5, entity = a, pos = a.position, surface_index = a.surface.index})
    local units = p.surface.find_entities_filtered{force = "hivemind", type = {"unit", "spider-unit"}}
    check(#units > 0, "has units")
    p.force.technologies["hm-hive-supremacy"].researched = true
    call("promote", "on_built", {player_index = 1, entity = p.surface.create_entity{name = "hm-promote-node-marker", position = {12, 0}, force = p.force}})
    call("summon_demolisher", "on_hotkey", {player_index = 1, cursor_position = {0, 40}})
  end
  steps[7650] = function(p)
    check(count(p, {name = "hm-hive"}) == 2, "node promoted to a hive")
    check(count(p, {name = "hm-medium-biter"}) >= 1, "altar upgraded biters")
    local n = 0
    for _, h in pairs(p.surface.find_entities_filtered{name = "hm-hive"}) do if h.minable_flag then n = n + 1 end end
    check(n == 0, "promoted hive cannot be mined")
    game.server_save("hmtest")
  end
  steps[7700] = function(p)  -- press every button the mod shows
    for _, n in pairs({"hm-hive-barracks", "hm-mutation-altar", "hm-toxic-growth", "hm-extractor", "hm-hive-lab", "hm-hive", "hm-hive-node", "hm-hive-storage"}) do
      p.opened = p.surface.find_entities_filtered{name = n}[1]
      log("[hm-test] " .. n .. " clicked " .. remote.call("hm_test", "click_all", 1, {["hm-demolish-button"] = true, ["hm-extractor-demolish"] = true}))
    end
    p.opened = nil
    p.opened = defines.gui_type.controller
    call("bonuses_panel", "toggle", 1); call("cheats", "toggle_menu", 1)
    log("[hm-test] panels clicked " .. remote.call("hm_test", "click_all", 1, {}))
  end
  steps[11700] = function(p)
    local flow = p.gui.top["hm-pollution-flow"]
    local bar = flow and flow["hm-evolution-bar"]
    check(bar and math.abs(bar.value - game.forces.enemy.get_evolution_factor(p.surface)) < 0.001, "evolution bar shows the evolution")
    p.surface.create_entity{name = "wooden-chest", position = {400, 405}, force = "player"}
    p.teleport{400, 400}
  end
  steps[11790] = function(p)
    check(math.abs(p.position.x - 400) < 1 and math.abs(p.position.y - 400) < 1, "the camera stays far from the hive and next to an engineer building")
  end
  steps[11800] = function(p)
    check(p.surface.count_entities_filtered{name = "iron-chest", force = "player"} == 0, "supremacy withers engineer buildings on creep")
    for _, h in pairs(p.surface.find_entities_filtered{name = "hm-hive"}) do h.die() end
  end
  steps[12500] = function(p)
    check(p.surface.count_tiles_filtered{name = "hm-creep"} == 0, "creep receded")
    check(p.surface.get_tile(20, 20).name == "red-desert-1", "ground under the creep came back")
    check(p.get_main_inventory().get_item_count("hm-hive") >= 1, "new hive granted after losing the last one")
    script.finish_test(steps.ok())
  end
end
