-- A hive player who mines their first Hatchery while it is still being built
-- must get it back, with nothing left on the map, and be able to place it again.
return function(steps, check)
  local function count(p, name) return p.surface.count_entities_filtered{name = name} end
  local function held(p)
    local n = p.get_main_inventory().get_item_count("hm-hive")
    local c = p.cursor_stack
    if c and c.valid_for_read and c.name == "hm-hive" then n = n + c.count end
    return n
  end
  local function build(p, pos)
    p.clear_cursor()
    local inv = p.get_main_inventory()
    local stack = inv.find_item_stack("hm-hive")
    if stack then p.cursor_stack.swap_stack(stack) end
    p.build_from_cursor{position = pos}
  end
  steps[10] = function(p)
    remote.call("hive_reboot", "join_hive", 1)
    check(held(p) == 1, "got a hive to place")
  end
  steps[20] = function(p)
    p.teleport{0, 5}
    build(p, {0, 0})
    check(count(p, "hm-hive") == 1 and count(p, "hm-hive-storage") == 1, "hive placed with its storage")
  end
  steps[40] = function(p)
    local hive = p.surface.find_entities_filtered{name = "hm-hive"}[1]
    log("[hm-test] before mining: minable=" .. tostring(hive.minable_flag) .. " group=" .. p.permission_group.name)
    local ok = p.mine_entity(hive, true)
    log("[hm-test] mine_entity returned " .. tostring(ok))
  end
  for t = 40, 44 do
    local f = steps[t]
    steps[t] = function(p)
      if f then f(p) end
      log("[hm-test] DEBUG tick " .. game.tick .. " hives=" .. count(p, "hm-hive") .. " storage=" .. count(p, "hm-hive-storage") .. " held=" .. held(p))
    end
  end
  script.on_event(defines.events.on_player_mined_entity, function(e) log("[hm-test] DEBUG mined_entity " .. e.entity.name .. " buffer=" .. e.buffer.get_item_count()) end)
  script.on_event(defines.events.on_player_mined_item, function(e) log("[hm-test] DEBUG mined_item " .. e.item_stack.name) end)
  steps[45] = function(p)
    check(count(p, "hm-hive") == 0, "the mined hive is gone (" .. count(p, "hm-hive") .. ")")
    check(count(p, "hm-hive-storage") == 0, "its storage went with it (" .. count(p, "hm-hive-storage") .. " left)")
    check(held(p) == 1, "the player holds one hive again (" .. held(p) .. ")")
  end
  steps[200] = function(p)
    check(held(p) == 1, "still exactly one hive two seconds later (" .. held(p) .. ")")
    build(p, {6, 0})
    check(count(p, "hm-hive") == 1 and count(p, "hm-hive-storage") == 1, "the hive can be placed a second time")
    check(held(p) == 0, "placing it used the item (" .. held(p) .. ")")
  end
  -- Whatever went wrong, a hive player with no Hatchery and no item gets a new item.
  steps[300] = function(p)
    for _, e in pairs(p.surface.find_entities_filtered{name = "hm-hive"}) do e.destroy() end
    p.clear_cursor(); p.get_main_inventory().clear()
    check(held(p) == 0 and count(p, "hm-hive") == 0, "the player has lost every hive")
  end
  steps[500] = function(p)
    check(held(p) == 1, "a player with no hive is handed a new one (" .. held(p) .. ")")
    check(count(p, "hm-hive-storage") == 0, "no storage is left without a hive (" .. count(p, "hm-hive-storage") .. ")")
    build(p, {-6, 0})
    check(count(p, "hm-hive") == 1, "and can place it")
  end
  steps[700] = function(p)
    check(held(p) == 0, "a player with a hive on the map is not handed another (" .. held(p) .. ")")
    script.finish_test(steps.ok())
  end
end
