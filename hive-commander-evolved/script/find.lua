-- Cached searches for entities by name or type over a whole surface.
--
-- A search without an area walks every chunk of the surface, so it gets slower
-- as the map is explored, and the mod used to run dozens of them every second.
-- Buildings are kept until the number of them changes, which a force counts
-- for free. Units are kept for half a second. The cache lives in storage, so every player in a multiplayer
-- game works from the same lists.

local State = require("script.state")

local M = {}

local MAX_AGE = 600  -- ticks; safety net for a removal and an addition that cancel out

local function total(names)
  local n = 0
  for _, force in pairs(game.forces) do
    for i = 1, #names do n = n + force.get_entity_count(names[i]) end
  end
  return n
end

local function cached(surface, key, names, search)
  local s = State.get()
  s.find_cache = s.find_cache or {}
  local per_surface = s.find_cache[surface.index]
  if not per_surface then per_surface = {}; s.find_cache[surface.index] = per_surface end
  local entry, count, tick = per_surface[key], total(names), game.tick
  if not entry or entry.count ~= count or tick - entry.tick >= MAX_AGE then
    entry = {count = count, tick = tick, list = search()}
    per_surface[key] = entry
    return entry.list
  end
  local list, kept = entry.list, {}
  for i = 1, #list do
    local e = list[i]
    if e.valid and e.surface == surface then kept[#kept + 1] = e end
  end
  entry.list = kept
  return kept
end

local function force_name(force)
  if not force then return nil end
  return type(force) == "string" and force or force.name
end

-- Same result as surface.find_entities_filtered{name = name, force = force}.
-- The returned table belongs to the cache: read it, do not change it.
function M.by_name(surface, name, force)
  local fname = force_name(force)
  return cached(surface, "n|" .. name .. "|" .. (fname or ""), {name}, function()
    return surface.find_entities_filtered{name = name, force = fname}
  end)
end

local UNIT_AGE = 30  -- ticks

-- Like surface.find_entities_filtered{type = types, force = force}, but up to
-- half a second old. Forces do not count units reliably, so this one goes by
-- age alone: something that just appeared can be missing for a moment.
function M.by_type(surface, types, force)
  local fname = force_name(force)
  local s = State.get()
  s.find_cache = s.find_cache or {}
  local per_surface = s.find_cache[surface.index]
  if not per_surface then per_surface = {}; s.find_cache[surface.index] = per_surface end
  local key = "t|" .. table.concat(types, ",") .. "|" .. (fname or "")
  local entry, tick = per_surface[key], game.tick
  if not entry or tick - entry.tick >= UNIT_AGE then
    entry = {tick = tick, list = surface.find_entities_filtered{type = types, force = fname}}
    per_surface[key] = entry
    return entry.list
  end
  local list, kept = entry.list, {}
  for i = 1, #list do
    local e = list[i]
    if e.valid and e.surface == surface and (not fname or e.force.name == fname) then kept[#kept + 1] = e end
  end
  entry.list = kept
  return kept
end

return M
