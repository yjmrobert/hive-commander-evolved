
-- Test-only: no players here, so build the hive by script.
script.on_nth_tick(61, function(e)
  local t = storage.hm_srv or 0
  storage.hm_srv = t + 1
  local s = game.surfaces[1]
  if t == 1 then
    s.request_to_generate_chunks({0, 0}, 3); s.force_generate_chunk_requests()
    local h = s.create_entity{name = "hm-hive", position = {0, 0}, force = "hivemind"}
    remote.call("hive_reboot", "register_hive", 0, h)
    local u = s.create_entity{name = "hm-small-biter", position = s.find_non_colliding_position("hm-small-biter", {20, 20}, 30, 1), force = "hivemind"}
    remote.call("unit_control", "register_unit", u)
    local c = s.create_entity{name = "iron-chest", position = s.find_non_colliding_position("iron-chest", {30, 0}, 30, 1), force = "player", raise_built = true}
    log("[hm-srv] engineer chest alive " .. tostring(c.valid))
  elseif t == 8 or t == 14 then
    local n = 0
    for _ in pairs(storage.unit_control and storage.unit_control.units or {}) do n = n + 1 end
    log("[hm-srv] cycle " .. t .. " saved units " .. n .. " hives " .. s.count_entities_filtered{name = "hm-hive"})
    log("[hm-srv] done")
    if t == 8 then storage.hm_srv = 9 end
  end
end)
