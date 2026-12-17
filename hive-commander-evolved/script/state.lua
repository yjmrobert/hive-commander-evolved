-- Persistent storage shape for the mod.

local M = {}

function M.get()
  local s = storage or global
  if not s.hive_reboot then
    s.hive_reboot =
    {
      joined_players       = {},
      rejected_players     = {},
      worker_jobs          = {},
      pending_spawns       = {},
      hives_by_player      = {},
      hive_nodes           = {},
      hive_storage         = {},
      hive_labs            = {},
      hm_paused            = {},
      pollution_generators = {},
      hive_roles           = {}
    }
  end
  local state = s.hive_reboot
  if not state.pollution_generators then state.pollution_generators = {} end
  if not state.hive_roles            then state.hive_roles            = {} end
  if not state.rejected_players      then state.rejected_players      = {} end
  if not state.worker_jobs           then state.worker_jobs           = {} end
  if not state.pending_spawns        then state.pending_spawns        = {} end
  if not state.hives_by_player       then state.hives_by_player       = {} end
  if not state.hive_nodes            then state.hive_nodes            = {} end
  if not state.hive_storage          then state.hive_storage          = {} end
  if not state.hive_labs             then state.hive_labs             = {} end
  if state.scan_cursor               == nil then state.scan_cursor      = 0  end
  if state.reconcile_cursor          == nil then state.reconcile_cursor = 0  end
  if not state.supremacy_candidates  then state.supremacy_candidates  = {} end
  if not state.recruit_buckets       then state.recruit_buckets       = {} end
  if not state.pheromone_vents       then state.pheromone_vents       = {} end
  if state.vent_cursor               == nil then state.vent_cursor    = 0  end
  if not state.pending_anchor_constructions then state.pending_anchor_constructions = {} end
  if not state.guidance              then state.guidance              = { seen = {} } end
  if not state.guidance.seen         then state.guidance.seen         = {} end
  if not state.recede_queue          then state.recede_queue          = {} end
  if not state.active_pheromones     then state.active_pheromones     = {} end
  if state.active_pheromone ~= nil then state.active_pheromone = nil end
  if state.pheromones_unlocked == nil then state.pheromones_unlocked = false end
  if not state.forbidden_zone        then state.forbidden_zone        = { last_safe = {} } end
  if not state.forbidden_zone.last_safe then state.forbidden_zone.last_safe = {} end
  if not state.production_queues then state.production_queues = {} end
  if not state.production_speeds then state.production_speeds = {} end
  if not state.demolish_jobs then state.demolish_jobs = {} end
  if not state.hm_rallies             then state.hm_rallies             = {} end
  if not state.hm_rally_open_building then state.hm_rally_open_building = {} end
  return state
end

return M
