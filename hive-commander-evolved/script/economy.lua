-- Minerals and gas: one shared pool for the whole hive, filled by drones.
--
-- A drone belongs to a Hatchery and has one job. Mineral drones walk between
-- the Hatchery and any ore within range; gas drones walk between the Hatchery
-- and an Extractor built on a gas vent. The walking is for show: income is
-- counted from how many drones hold each job, so nothing is carried, no ore is
-- used up, and the cost stays flat however many trips are made.
--
-- A Hatchery gets income from at most `drones_per_hatchery` mineral drones and
-- an Extractor from at most `drones_per_extractor`, so growing means a new
-- Hatchery at a new field.

local shared = require("shared")
local State  = require("script.state")
local Hive   = require("script.hive")
local Anchor = require("script.anchor")

local M = {}

local E = shared.economy
local MOVE_INTERVAL   = 30
local INCOME_INTERVAL = 60
local FIELD_REFRESH   = 600
local TRIP_TIMEOUT    = 25 * 60
local ARRIVE_DISTANCE = 5

-- ── State ────────────────────────────────────────────────────────────────────

local function state()
  local s = State.get()
  if not s.economy then
    s.economy =
    {
      minerals   = next(s.joined_players) and E.starting_minerals or 0,
      gas        = 0,
      hatcheries = {},
      extractors = {},
      rate       = {minerals = 0, gas = 0},
    }
  end
  return s.economy
end

-- ── Resource names ───────────────────────────────────────────────────────────

-- Ore is anything mined as an item; a gas vent is anything mined as a fluid
-- (crude oil, sulfuric acid geysers, fluorine vents, and whatever mods add).
-- Derived from prototypes, so it is the same on every machine.
local solid_names, fluid_names

local function resource_names()
  if solid_names then return solid_names, fluid_names end
  solid_names, fluid_names = {}, {}
  for name, proto in pairs(prototypes.get_entity_filtered{{filter = "type", type = "resource"}}) do
    local fluid = false
    local props = proto.mineable_properties
    for _, product in pairs((props and props.products) or {}) do
      if product.type == "fluid" then fluid = true end
    end
    if fluid then fluid_names[#fluid_names + 1] = name else solid_names[#solid_names + 1] = name end
  end
  table.sort(solid_names); table.sort(fluid_names)
  return solid_names, fluid_names
end

-- True when `entity` (an Extractor, or the ghost of one) sits on a gas vent.
function M.on_vent(entity)
  local _, fluids = resource_names()
  if #fluids == 0 then return false end
  return entity.surface.count_entities_filtered{area = entity.bounding_box, name = fluids} > 0
end

-- ── Pool ─────────────────────────────────────────────────────────────────────

function M.get(kind)
  return math.floor(state()[kind] or 0)
end

function M.add(kind, amount)
  if not amount or amount <= 0 then return end
  local e = state()
  e[kind] = (e[kind] or 0) + amount
end

-- Adds a price back to the pool, or `fraction` of it.
function M.refund(price, fraction)
  if not price then return shared.price(0, 0) end
  fraction = fraction or 1
  local back = shared.price(math.floor((price.minerals or 0) * fraction), math.floor((price.gas or 0) * fraction))
  M.add("minerals", back.minerals); M.add("gas", back.gas)
  return back
end

-- Takes a price from the pool. Returns true, or false and what was short.
function M.spend(price)
  local e = state()
  local minerals, gas = math.ceil(price.minerals or 0), math.ceil(price.gas or 0)
  if e.minerals < minerals then
    return false, {resource = "minerals", need = minerals, have = math.floor(e.minerals)}
  end
  if e.gas < gas then
    return false, {resource = "gas", need = gas, have = math.floor(e.gas)}
  end
  e.minerals = e.minerals - minerals
  e.gas = e.gas - gas
  return true
end

-- "50 [minerals] 20 [gas]" for captions and messages.
function M.format(price)
  local parts = {}
  if (price.minerals or 0) > 0 or (price.gas or 0) <= 0 then
    parts[#parts + 1] = tostring(price.minerals or 0) .. " [item=" .. shared.items.minerals .. "]"
  end
  if (price.gas or 0) > 0 then
    parts[#parts + 1] = tostring(price.gas) .. " [item=" .. shared.items.gas .. "]"
  end
  return table.concat(parts, " ")
end

-- ── Hatcheries and drones ────────────────────────────────────────────────────

local function dist2(a, b)
  local dx, dy = a.x - b.x, a.y - b.y
  return dx * dx + dy * dy
end

local function send(drone, position)
  local commandable = drone.entity.commandable
  if not commandable then return end
  commandable.set_command{
    type        = defines.command.go_to_location,
    destination = position,
    radius      = 2,
    distraction = defines.distraction.none,
  }
end

local function refresh_fields(h)
  local hive = h.entity
  local solids = resource_names()
  local fields = {}
  if #solids > 0 then
    local found = hive.surface.find_entities_filtered{
      position = hive.position, radius = E.field_range, name = solids, limit = 200
    }
    for i = 1, #found do
      local p = found[i].position
      fields[#fields + 1] = {x = p.x, y = p.y}
    end
  end
  h.fields = fields
  h.fields_tick = game.tick
end

local function spawn_drone(h, job, extractor)
  local hive = h.entity
  local name = shared.entities.drone
  local pos = hive.surface.find_non_colliding_position(name, hive.position, 10, 0.5) or hive.position
  local entity = hive.surface.create_entity{name = name, position = pos, force = hive.force, raise_built = false}
  if not (entity and entity.valid) then return nil end
  local drone = {entity = entity, job = job, extractor = extractor, phase = "back", since = 0}
  h.drones[entity.unit_number] = drone
  return drone
end

-- The record of a finished Hatchery, created the first time it is seen.
local function hatchery(hive)
  if not (hive and hive.valid and hive.unit_number) then return nil end
  local record = Hive.get_storage(hive)
  if not record or Anchor.is_building(record) then return nil end
  local e = state()
  local h = e.hatcheries[hive.unit_number]
  if not h then
    h = {entity = hive, drones = {}}
    e.hatcheries[hive.unit_number] = h
    refresh_fields(h)
    -- A Hatchery grown from a seed starts with a few drones; one promoted
    -- from a Creep Tumor has to be stocked.
    if not record.is_promoted then
      for _ = 1, E.starting_drones do spawn_drone(h, "minerals") end
    end
  end
  h.entity = hive
  return h
end

local function count(h)
  local minerals, gas = 0, 0
  for unit_number, d in pairs(h.drones) do
    if not (d.entity and d.entity.valid) then
      h.drones[unit_number] = nil
    elseif d.job == "gas" then gas = gas + 1
    else minerals = minerals + 1 end
  end
  return minerals, gas
end

local function extractor_load(e, extractor)
  local n = 0
  for _, h in pairs(e.hatcheries) do
    for _, d in pairs(h.drones) do
      if d.job == "gas" and d.extractor == extractor and d.entity and d.entity.valid then n = n + 1 end
    end
  end
  return n
end

-- The nearest Extractor in range of `hive` that still has room for a drone.
local function free_extractor(e, hive)
  local best, best_d
  local range2 = E.field_range * E.field_range
  for unit_number, x in pairs(e.extractors) do
    local entity = x.entity
    if not (entity and entity.valid) then
      e.extractors[unit_number] = nil
    elseif entity.surface == hive.surface then
      local d = dist2(entity.position, hive.position)
      if d <= range2 and (not best_d or d < best_d) and extractor_load(e, entity) < E.drones_per_extractor then
        best, best_d = entity, d
      end
    end
  end
  return best
end

function M.track_extractor(entity)
  if not (entity and entity.valid and entity.unit_number) then return end
  state().extractors[entity.unit_number] = {entity = entity}
end

-- An Extractor is gone: its drones go back to minerals.
function M.untrack_extractor(entity)
  if not (entity and entity.unit_number) then return end
  local e = state()
  e.extractors[entity.unit_number] = nil
  for _, h in pairs(e.hatcheries) do
    for _, d in pairs(h.drones) do
      if d.extractor == entity then d.job = "minerals"; d.extractor = nil; d.since = 0 end
    end
  end
end

-- What one Hatchery has, for its window.
function M.hatchery_info(hive)
  local h = hatchery(hive)
  if not h then return nil end
  local e = state()
  local minerals, gas = count(h)
  local slots = 0
  local range2 = E.field_range * E.field_range
  for _, x in pairs(e.extractors) do
    if x.entity and x.entity.valid and x.entity.surface == hive.surface
       and dist2(x.entity.position, hive.position) <= range2 then
      slots = slots + E.drones_per_extractor
    end
  end
  return {
    mineral_drones = minerals,
    gas_drones     = gas,
    mineral_cap    = E.drones_per_hatchery,
    gas_slots      = slots,
    has_ore        = #(h.fields or {}) > 0,
    free_extractor = free_extractor(e, hive) ~= nil,
  }
end

-- Grow one drone at `hive` for `job` ("minerals" or "gas").
-- Returns true, or false and a locale key that says why not.
function M.buy_drone(hive, job)
  local h = hatchery(hive)
  if not h then return false, "message.hm-drone-hatchery-not-ready" end
  local e = state()
  local minerals = count(h)
  local extractor
  if job == "gas" then
    extractor = free_extractor(e, hive)
    if not extractor then return false, "message.hm-drone-no-extractor" end
  else
    job = "minerals"
    if minerals >= E.drones_per_hatchery then return false, "message.hm-drone-saturated" end
  end
  local ok, short = M.spend(E.drone_cost)
  if not ok then return false, "message.hm-not-enough-" .. short.resource, short end
  if not spawn_drone(h, job, extractor) then
    M.refund(E.drone_cost)
    return false, "message.hm-drone-no-room"
  end
  return true
end

-- Move one drone of `hive` to the other job.
function M.reassign(hive, to)
  local h = hatchery(hive)
  if not h then return false, "message.hm-drone-hatchery-not-ready" end
  local e = state()
  local minerals = count(h)
  local extractor
  if to == "gas" then
    extractor = free_extractor(e, hive)
    if not extractor then return false, "message.hm-drone-no-extractor" end
  elseif minerals >= E.drones_per_hatchery then
    return false, "message.hm-drone-saturated"
  end
  local from = to == "gas" and "minerals" or "gas"
  for _, d in pairs(h.drones) do
    if d.job == from and d.entity and d.entity.valid then
      d.job, d.extractor, d.since = to, extractor, 0
      return true
    end
  end
  return false, "message.hm-drone-none-to-move"
end

-- ── Ticks ────────────────────────────────────────────────────────────────────

local function drop_hatchery(e, unit_number, h)
  for _, d in pairs(h.drones) do
    if d.entity and d.entity.valid then d.entity.die() end
  end
  e.hatcheries[unit_number] = nil
end

local function move_drones(h, now)
  local hive = h.entity
  local home = hive.position
  local fields = h.fields or {}
  for unit_number, d in pairs(h.drones) do
    local entity = d.entity
    if not (entity and entity.valid) then
      h.drones[unit_number] = nil
    else
      if d.job == "gas" and not (d.extractor and d.extractor.valid) then
        d.job, d.extractor, d.since = "minerals", nil, 0
      end
      local out
      if d.job == "gas" then out = d.extractor.position
      elseif #fields > 0 then
        if not d.field or d.since == 0 then d.field = fields[math.random(#fields)] end
        out = d.field
      end
      if out then
        local target = d.phase == "out" and out or home
        local arrived = dist2(entity.position, target) <= ARRIVE_DISTANCE * ARRIVE_DISTANCE
        if d.since == 0 or arrived or now - d.since > TRIP_TIMEOUT then
          if d.since ~= 0 then d.phase = d.phase == "out" and "back" or "out" end
          if d.phase == "out" and d.job ~= "gas" then
            d.field = fields[math.random(#fields)]
            out = d.field
          end
          d.since = now
          send(d, d.phase == "out" and out or home)
        end
      end
    end
  end
end

function M.tick(tick)
  local moving = tick % MOVE_INTERVAL == 0
  local paying = tick % INCOME_INTERVAL == 0
  if not (moving or paying) then return end
  local e = state()

  -- Finished Hatcheries get their record (and first drones) here.
  if paying then
    for _, hive in pairs(Hive.all()) do hatchery(hive) end
  end

  local minerals_per_minute, gas_per_minute = 0, 0
  for unit_number, h in pairs(e.hatcheries) do
    if not (h.entity and h.entity.valid) then
      drop_hatchery(e, unit_number, h)
    else
      if not h.fields_tick or tick - h.fields_tick >= FIELD_REFRESH then refresh_fields(h) end
      if moving then move_drones(h, tick) end
      if paying then
        local minerals, gas = count(h)
        if #h.fields > 0 then
          minerals_per_minute = minerals_per_minute
            + math.min(minerals, E.drones_per_hatchery) * E.minerals_per_drone_per_minute
        end
        gas_per_minute = gas_per_minute + gas * E.gas_per_drone_per_minute
      end
    end
  end

  if paying then
    e.rate.minerals, e.rate.gas = minerals_per_minute, gas_per_minute
    local share = INCOME_INTERVAL / 3600
    e.minerals = e.minerals + minerals_per_minute * share
    e.gas      = e.gas + gas_per_minute * share
  end
end

-- Totals for the readout at the top of the screen.
function M.totals()
  local e = state()
  local minerals, gas = 0, 0
  for _, h in pairs(e.hatcheries) do
    local m, g = count(h)
    minerals, gas = minerals + m, gas + g
  end
  return {
    minerals            = math.floor(e.minerals),
    gas                 = math.floor(e.gas),
    minerals_per_minute = e.rate.minerals,
    gas_per_minute      = e.rate.gas,
    mineral_drones      = minerals,
    gas_drones          = gas,
  }
end

return M
