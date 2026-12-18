
-- Test-only code, appended to a throwaway copy of the mod's control.lua.
local test_modules = {}
for _, m in pairs({"director", "force", "production_queue", "bonuses_panel", "cheats", "promote", "summon_demolisher", "toxic_growth_gui", "economy", "hatchery_gui"}) do
  test_modules[m] = require("script." .. m)
end
local function buttons(el, out)
  for _, c in pairs(el.children) do
    if c.type:find("button") then out[#out + 1] = c end
    buttons(c, out)
  end
  return out
end
remote.add_interface("hm_test", {
  call = function(module, fn, ...)
    local r = test_modules[module][fn](...)
    if type(r) ~= "table" and type(r) ~= "function" then return r end
  end,
  -- Send the mod one event, as the game would.
  event = function(name, data)
    data.tick = game.tick
    script.get_event_handler(defines.events[name])(data)
  end,
  -- Click one button by name; false if it is not on screen.
  click = function(player_index, name)
    local p = game.get_player(player_index)
    for _, root in pairs({"top", "left", "center", "screen", "relative"}) do
      for _, b in pairs(buttons(p.gui[root], {})) do
        if b.valid and b.name == name then
          script.get_event_handler(defines.events.on_gui_click)({player_index = player_index, element = b, button = defines.mouse_button_type.left, tick = game.tick})
          return true
        end
      end
    end
    return false
  end,
  -- Click every button of this mod that is on screen, except `skip`.
  click_all = function(player_index, skip)
    local p, n = game.get_player(player_index), 0
    for _, root in pairs({"top", "left", "center", "screen", "relative"}) do
      for _, b in pairs(buttons(p.gui[root], {})) do
        if b.valid and not skip[b.name] then
          n = n + 1
          script.get_event_handler(defines.events.on_gui_click)({player_index = player_index, element = b, button = defines.mouse_button_type.left, tick = game.tick})
        end
      end
    end
    return n
  end,
})

-- The cached finder must always agree with a fresh search of the map.
do
  local Find, shared = require("script.find"), require("shared")
  local passed, unit_lag = false, {}
  local function ids(list) local t, n = {}, 0 for _, e in pairs(list) do if e.valid then t[e.unit_number or tostring(e.position.x) .. "," .. tostring(e.position.y)] = true; n = n + 1 end end return t, n end
  local function same(what, cachedl, fresh)
    local a, na = ids(cachedl); local b, nb = ids(fresh)
    local ok = na == nb
    for k in pairs(a) do if not b[k] then ok = false end end
    if not ok then log("[hm-test] FAIL find cache for " .. what .. ": cached " .. na .. ", on the map " .. nb) end
    return ok, nb
  end
  script.on_nth_tick(7, function()
    local all_ok, seen = true, 0
    for _, surface in pairs(game.surfaces) do
      for _, name in pairs{shared.entities.hive_storage, shared.entities.hive, shared.entities.hive_node, shared.entities.hive_lab, shared.entities.extractor, "hm-toxic-growth"} do
        if prototypes.entity[name] then
          local ok, n = same(name, Find.by_name(surface, name), surface.find_entities_filtered{name = name})
          all_ok = all_ok and ok; seen = seen + n
        end
      end
      -- Units may lag by half a second, but never hold something dead or foreign.
      local fresh = ids(surface.find_entities_filtered{type = {"spider-unit", "unit"}, force = shared.force_name})
      local diff, i = 0, surface.index
      for _, e in pairs(Find.by_type(surface, {"spider-unit", "unit"}, shared.force_name)) do
        diff = diff + 1
        if not (e.valid and fresh[e.unit_number]) then all_ok = false; log("[hm-test] FAIL find cache holds a unit that is not on the map") end
      end
      for _ in pairs(fresh) do diff = diff - 1 end
      if diff == 0 or not unit_lag[i] then unit_lag[i] = game.tick end
      if game.tick - unit_lag[i] > 45 then all_ok = false; log("[hm-test] FAIL find cache for units is stale for " .. (game.tick - unit_lag[i]) .. " ticks") end
    end
    if all_ok and seen >= 3 and not passed then passed = true; log("[hm-test] PASS find cache agrees with the map (" .. seen .. " entities)") end
  end)
end
