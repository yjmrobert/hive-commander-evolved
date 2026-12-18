-- Phase 2: infinite upgrades for hive units.
--
-- Implemented:
--   * Swarm Fury     - tech effect only (engine), needs no script.
--   * Fast Legs      - this module gives the multiplier, unit_control.lua applies it.
--   * Regeneration   - heals all hive units (once a second).
--   * Caustic Saliva - on_entity_damaged tracks the victim and applies acid damage over time.
--
-- NOT implemented (need data changes or are impossible at runtime):
--   * Carapace toughness (+HP) - max_health is read-only.
--   * Range (+range)           - part of the prototype.

local shared    = require("shared")
local State     = require("script.state")
local Force     = require("script.force")
local Find = require("script.find")

local M = {}

-- ── Technology levels ──
-- tech.level is the next level to research, so completed levels = level - 1.

local function tech_level(name)
  local force = Force.get_hive()
  if not force then return 0 end
  local tech = force.technologies[name]
  if not tech then return 0 end
  local lvl = (tech.level or 1) - 1
  if lvl < 0 then lvl = 0 end
  return lvl
end

-- Takes a surface (optional) to account for planet multipliers
-- from Hive In Space (for example, slowness on Aquilo).
function M.speed_multiplier(surface)
  local base = 1 + 0.10 * tech_level(shared.technologies.unit_legs)
  if surface and storage.his_planet_speed then
    local mult = storage.his_planet_speed[surface.index]
    if mult then
      return base * mult
    end
  end
  return base
end

function M.regen_fraction_per_sec()
  return 0.01 * tech_level(shared.technologies.unit_regen)
end

function M.saliva_dps()
  local lvl = tech_level(shared.technologies.unit_saliva)
  if lvl <= 0 then return 0 end
  return 2 + 2 * lvl   -- 4/6/8/10 ... DPS
end

-- ── Regeneration ──

local regen_acc = 0

function M.tick_regen()
  local frac = M.regen_fraction_per_sec()
  if frac <= 0 then return end
  local force = Force.get_hive()
  if not force then return end
  -- Heal all hive units once a second. find_entities_filtered on one
  -- surface is acceptable, since the technology is usually researched late.
  for _, surface in pairs(game.surfaces) do
    if surface and surface.valid then
      local units = Find.by_type(surface, {"unit"}, force)
      for _, u in pairs(units) do
        if u.valid and u.health and u.max_health and u.health < u.max_health then
          local heal = u.max_health * frac
          u.health = math.min(u.max_health, u.health + heal)
        end
      end
    end
  end
end

-- ── Caustic Saliva (damage over time) ──
--
-- state.acid_dots[victim_unit_number] = {
--   victim = LuaEntity,
--   expires = uint,
--   dps = number,
--   next_tick = uint,
-- }

local DOT_DURATION_TICKS = 3 * 60     -- 3 seconds
local DOT_TICK_INTERVAL  = 30         -- applied every 0.5 seconds

function M.on_entity_damaged(event)
  local dps = M.saliva_dps()
  if dps <= 0 then return end
  local victim = event.entity
  local cause  = event.cause
  if not (victim and victim.valid and cause and cause.valid) then return end
  if cause.force.name ~= shared.force_name then return end
  if victim.force and victim.force.name == shared.force_name then return end
  -- Neutrals (trees, rocks) have no unit_number, the engine does not return them
  local uid = victim.unit_number
  if not uid then return end

  local s = State.get()
  s.acid_dots = s.acid_dots or {}
  s.acid_dots[uid] = {
    victim    = victim,
    expires   = game.tick + DOT_DURATION_TICKS,
    dps       = dps,
    next_tick = game.tick + DOT_TICK_INTERVAL,
  }
end

function M.tick_dots()
  local s = State.get()
  s.acid_dots = s.acid_dots or {}
  if not next(s.acid_dots) then return end
  local force = Force.get_hive()
  if not force then return end
  local now = game.tick
  for uid, dot in pairs(s.acid_dots) do
    if not (dot.victim and dot.victim.valid) then
      s.acid_dots[uid] = nil
    elseif now >= dot.expires then
      s.acid_dots[uid] = nil
    elseif now >= dot.next_tick then
      local damage = dot.dps * DOT_TICK_INTERVAL / 60
      dot.victim.damage(damage, force, "acid")
      dot.next_tick = now + DOT_TICK_INTERVAL
    end
  end
end

-- ── Public tick ──

function M.tick(tick)
  -- Regeneration: once a second
  if tick % 60 == 0 then
    M.tick_regen()
  end
  -- DoT: every tick (quick exit when the queue is empty)
  M.tick_dots()
end

return M