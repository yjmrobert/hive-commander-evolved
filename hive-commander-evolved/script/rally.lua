-- Rally points for the Spawning Pool and Mutation Altar.
-- Right Click with the building's GUI open sets the rally point.
-- New units walk there and stay (stop command), after which
-- the monitor forgets them: the player is free to select them and send them to fight.
--
-- IMPORTANT: game.get_entity_by_unit_number() does not resolve an assembling-machine
-- in Factorio 2.0 (unit_number does not work through the API for this type).
-- So the tags store the building's name and position, not its unit_number,
-- and it is found with find_entities_filtered{position=..., radius=2}.

local shared = require("shared")
local State  = require("script.state")

local M = {}

local RALLY_BUILDINGS = {
  ["hm-hive-barracks"]  = true,
  ["hm-mutation-altar"] = true,
}

local RALLY_GUI_NAMES = {"hm-barracks-gui", "hm-altar-gui"}

-- Tolerances in tiles.
local ARRIVE_RADIUS_SQ  = 4 * 4       -- at this distance the unit counts as arrived
local FORGET_RADIUS_SQ  = 40 * 40     -- gone very far: forget it
local HOLD_COMMAND = {type = defines.command.stop, speed = 0}

local function get_rallies()
  local s = State.get()
  s.hm_rallies = s.hm_rallies or {}
  return s.hm_rallies
end

local function get_rally_units()
  local s = State.get()
  s.hm_rally_units = s.hm_rally_units or {}
  return s.hm_rally_units
end

-- ── Public API ──

function M.get_rally_for_building(building)
  if not (building and building.valid and building.unit_number) then return nil end
  return get_rallies()[building.unit_number]
end

function M.set_rally(building, position)
  if not (building and building.valid and building.unit_number) then return end
  get_rallies()[building.unit_number] = {
    surface_index = building.surface.index,
    x = position.x, y = position.y,
  }
end

function M.clear_rally(building)
  if not (building and building.valid and building.unit_number) then return end
  get_rallies()[building.unit_number] = nil
end

-- Send a unit to the rally point and register it with the monitor.
function M.send_to_rally(unit, building)
  if not (unit and unit.valid and building and building.valid) then return end
  local rally = M.get_rally_for_building(building)
  if not rally then return end
  if rally.surface_index ~= unit.surface.index then return end

  local cmd = unit.commandable
  if not cmd then return end
  pcall(function()
    cmd.set_command{
      type        = defines.command.go_to_location,
      destination = {x = rally.x, y = rally.y},
      radius      = 3,
      distraction = defines.distraction.none,
    }
  end)

  get_rally_units()[unit.unit_number] = {
    surface_index = rally.surface_index,
    rally_x       = rally.x,
    rally_y       = rally.y,
    arrived       = false,
  }
end

-- ── Hold-position monitor ──
--
-- Runs only while the unit is WALKING to the point. Once it arrives and gets
-- a stop command, forget it. The player decides what to do with it.

function M.tick()
  local list = get_rally_units()
  if not next(list) then return end

  local to_remove
  for uid, rec in pairs(list) do
    local unit = game.get_entity_by_unit_number(uid)
    if not (unit and unit.valid) then
      to_remove = to_remove or {}
      to_remove[#to_remove + 1] = uid
    elseif unit.surface.index ~= rec.surface_index then
      to_remove = to_remove or {}
      to_remove[#to_remove + 1] = uid
    else
      local dx = unit.position.x - rec.rally_x
      local dy = unit.position.y - rec.rally_y
      local d2 = dx*dx + dy*dy
      local cmd = unit.commandable

      if d2 > FORGET_RADIUS_SQ then
        -- The player led the unit away: forget it.
        to_remove = to_remove or {}
        to_remove[#to_remove + 1] = uid
      elseif not rec.arrived then
        if d2 <= ARRIVE_RADIUS_SQ and cmd then
          -- Arrived: set it to hold and forget it.
          pcall(function() cmd.set_command(HOLD_COMMAND) end)
          to_remove = to_remove or {}
          to_remove[#to_remove + 1] = uid
        end
      end
    end
  end

  if to_remove then
    for _, uid in ipairs(to_remove) do list[uid] = nil end
  end
end

-- When the building is demolished or dies, drop the point but leave the units alone.
-- They stay where they are until the player orders otherwise.
function M.on_entity_removed(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  get_rallies()[entity.unit_number] = nil
end

-- ── Finding the open building ──

local function find_open_rally_building(player)
  if not (player and player.valid) then return nil end
  for _, gui_name in ipairs(RALLY_GUI_NAMES) do
    local f = player.gui.screen[gui_name]
    if f and f.valid and f.tags and f.tags.rally_name then
      local surface = game.surfaces[f.tags.rally_surface_index]
      if surface and surface.valid then
        local found = surface.find_entities_filtered{
          position = {f.tags.rally_x, f.tags.rally_y},
          radius   = 2,
          name     = f.tags.rally_name,
        }
        for _, e in pairs(found) do
          if e and e.valid and RALLY_BUILDINGS[e.name] then
            return e
          end
        end
      end
    end
  end
  return nil
end

-- ── Right Click ──

function M.on_right_click(event)
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return false end
  if player.force.name ~= shared.force_name then return false end

  local building = find_open_rally_building(player)
  if not building then return false end

  local pos = event.cursor_position
  if not pos then return false end

  if building.surface.index ~= player.surface.index then
    player.print({"gui.hm-rally-diff-surface"})
    return true
  end

  M.set_rally(building, pos)
  player.print({"gui.hm-rally-set",
    {"entity-name." .. building.name},
    tostring(math.floor(pos.x)),
    tostring(math.floor(pos.y))})
  return true
end

return M
