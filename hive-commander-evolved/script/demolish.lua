-- Demolishing buildings with units (Alt+Right Click).
--
-- Player: points the cursor at an hm-* building, then Alt+Right Click.
-- Mod: finds the nearest selected biter (or the nearest at all), then
-- sends it to the building; when the biter is within 5 tiles it demolishes
-- the building and refunds 50% of the cost.
--
-- Works only for the buildings that can be demolished from the GUI (shared.demolish).
-- The hive (anchor) cannot be demolished: it is protected.

local shared = require("shared")
local State  = require("script.state")
local Cost   = require("script.cost")

local M = {}

local ARRIVAL_RADIUS_TILES = 5
local JOB_TIMEOUT_TICKS = 60 * 60   -- 60 seconds

local function dbg(msg)
  if not shared.feature_enabled("hm-debug-telemetry") then return end
  log("[hm-demolish] tick=" .. tostring(game.tick) .. " " .. msg)
end

local function get_jobs()
  local s = State.get()
  s.demolish_jobs = s.demolish_jobs or {}
  return s.demolish_jobs
end

local function is_demolishable(name)
  return shared.demolish and shared.demolish.costs and shared.demolish.costs[name] ~= nil
end

-- Finds a hive building under the cursor within a small radius.
local function find_target_under_cursor(surface, pos)
  if not (surface and pos) then return nil end
  local found = surface.find_entities_filtered{position = pos, radius = 2}
  for _, e in pairs(found) do
    if e and e.valid and is_demolishable(e.name) then return e end
  end
  return nil
end

-- Finds the nearest suitable biter to `target`. Priority: the player's
-- selected units. If none are selected, take any biter within
-- 100 tiles, except workers.
local function find_best_unit(player, target)
  local candidates = {}
  -- 1. Selected
  local ok, selected = pcall(function()
    return remote.call("unit_control", "get_selected_units", player.index)
  end)
  if ok and selected then
    for _, ent in pairs(selected) do
      if ent and ent.valid and ent.name ~= shared.entities.hive_worker and ent.name ~= shared.entities.drone then
        candidates[#candidates + 1] = ent
      end
    end
  end

  -- 2. If none are selected, search near the target
  if #candidates == 0 then
    local surface = player.surface
    local nearby = surface.find_entities_filtered{
      force    = player.force,
      type     = "unit",
      position = target.position,
      radius   = 100,
    }
    for _, u in pairs(nearby) do
      if u and u.valid and u.name ~= shared.entities.hive_worker and u.name ~= shared.entities.drone then
        candidates[#candidates + 1] = u
      end
    end
  end

  if #candidates == 0 then return nil end

  -- Pick the one nearest to the target
  local best, best_d2
  for _, u in pairs(candidates) do
    local dx = u.position.x - target.position.x
    local dy = u.position.y - target.position.y
    local d2 = dx*dx + dy*dy
    if not best_d2 or d2 < best_d2 then
      best_d2 = d2
      best    = u
    end
  end
  return best
end

-- Orders the unit to walk to the target and registers the job.
local function issue_order(player, unit, target)
  local commandable = unit.commandable
  if not commandable then return false end
  commandable.set_command{
    type        = defines.command.go_to_location,
    destination = {x = target.position.x, y = target.position.y},
    radius      = ARRIVAL_RADIUS_TILES - 1,
    distraction = defines.distraction.none,
  }

  local jobs = get_jobs()
  jobs[unit.unit_number] = {
    unit          = unit,
    entity        = target,
    player_index  = player.index,
    deadline      = game.tick + JOB_TIMEOUT_TICKS,
  }
  return true
end

-- Alt+Right Click handler.
function M.on_alt_right_click(event)
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end
  if player.force.name ~= shared.force_name then return end

  local pos = event.cursor_position
  if not pos then return end
  local surface = player.surface
  if not (surface and surface.valid) then return end

  local target = find_target_under_cursor(surface, pos)
  if not target then return end

  local unit = find_best_unit(player, target)
  if not unit then
    player.print("No biters to demolish with. Select some units and try again.")
    return
  end

  -- If this target already has a job, do not duplicate it.
  local jobs = get_jobs()
  for _, j in pairs(jobs) do
    if j.entity == target then
      player.print("This building is already being demolished.")
      return
    end
  end

  if issue_order(player, unit, target) then
    player.print({"", "A biter is on its way to demolish ",
                  {"entity-name." .. target.name}})
    dbg(("order player=%d unit=%d target=%s")
        :format(player.index, unit.unit_number, target.name))
  end
end

-- Tick: check who has reached the target.
function M.tick()
  local jobs = get_jobs()
  if not next(jobs) then return end
  local now = game.tick

  for unit_number, job in pairs(jobs) do
    local unit   = job.unit
    local entity = job.entity

    -- Unit died or was lost
    if not (unit and unit.valid) then
      jobs[unit_number] = nil
      dbg(("cancel unit=%d reason=unit_lost"):format(unit_number))
    -- Building is gone (already demolished)
    elseif not (entity and entity.valid) then
      jobs[unit_number] = nil
      dbg(("cancel unit=%d reason=entity_lost"):format(unit_number))
    -- Timeout
    elseif now > (job.deadline or 0) then
      jobs[unit_number] = nil
      dbg(("cancel unit=%d reason=timeout"):format(unit_number))
    else
      -- Check the distance
      local dx = unit.position.x - entity.position.x
      local dy = unit.position.y - entity.position.y
      if dx*dx + dy*dy <= ARRIVAL_RADIUS_TILES * ARRIVAL_RADIUS_TILES then
        -- Demolish!
        local refund = Cost.refund(shared.demolish.costs[entity.name], shared.demolish.pct or 0.5)
        local player = game.get_player(job.player_index)
        local name = entity.name
        entity.destroy({raise_destroy = true})

        if player and player.valid then
          player.print({"gui.hm-msg-demolished", {"entity-name." .. name}, Cost.format(refund)})
        end
        dbg(("done unit=%d target=%s"):format(unit_number, name))

        jobs[unit_number] = nil
      end
    end
  end
end

return M
