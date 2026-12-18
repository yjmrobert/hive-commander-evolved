-- Fog of war like the engineers have:
--   * Map memory (chart) builds up as units and buildings scout.
--   * It is never erased.
-- The director's camera is free: it may fly anywhere and explore.

local shared = require("shared")
local State  = require("script.state")
local Force  = require("script.force")
local Find = require("script.find")

local M = {}

local VISION =
{
  ["hm-hive"]             = 50,
  ["hm-hive-node"]        = 50,
  ["hm-hive-lab"]         = 50,
  ["hm-hive-barracks"]    = 50,
  ["hm-mutation-altar"]   = 50,
  ["hm-extractor"]        = 30,
  ["hm-drone"]            = 12,
  ["hm-pheromone-vent"]   = 25,
  ["hm-hive-worker"]      = 16,

  ["hm-small-biter"]      = 16,
  ["hm-medium-biter"]     = 18,
  ["hm-big-biter"]        = 20,
  ["hm-behemoth-biter"]   = 22,

  ["hm-small-spitter"]    = 20,
  ["hm-medium-spitter"]   = 22,
  ["hm-big-spitter"]      = 24,
  ["hm-behemoth-spitter"] = 26,

  ["hm-wriggler"]         = 26,
  ["hm-strafer"]          = 30,
  ["hm-stomper"]          = 40,
}

local CHUNK_SIZE      = 32
local PULL_STEP_TILES = 4
local CHART_INTERVAL  = 30

-- Buildings that are not in the mod's own lists and have to be searched for.
local SEARCHED_BUILDINGS = {"hm-hive-barracks", "hm-mutation-altar", "hm-extractor"}
local UNIT_TYPES = {"spider-unit", "unit"}

local function dbg(msg)
  if not shared.feature_enabled("hm-debug-telemetry") then return end
  log("[hm-fog] tick=" .. tostring(game.tick) .. " " .. msg)
end

-- ── Vision sources ──

local function gather_sources()
  local list = {}
  local force = Force.get_hive()
  if not force then return list end
  local s = State.get()

  for _, bucket in pairs(s.hives_by_player or {}) do
    for _, rec in pairs(bucket) do
      local e = rec.entity
      if e and e.valid then
        list[#list + 1] = {pos = {x = e.position.x, y = e.position.y}, surface = e.surface, radius = VISION["hm-hive"] or 50}
      end
    end
  end
  for _, rec in pairs(s.hive_nodes or {}) do
    local e = rec.entity
    if e and e.valid then
      list[#list + 1] = {pos = {x = e.position.x, y = e.position.y}, surface = e.surface, radius = VISION["hm-hive-node"] or 50}
    end
  end
  for _, rec in pairs(s.hive_labs or {}) do
    local e = rec.entity
    if e and e.valid then
      list[#list + 1] = {pos = {x = e.position.x, y = e.position.y}, surface = e.surface, radius = VISION["hm-hive-lab"] or 50}
    end
  end
  for _, rec in pairs(s.pheromone_vents or {}) do
    local e = rec.entity
    if e and e.valid then
      list[#list + 1] = {pos = {x = e.position.x, y = e.position.y}, surface = e.surface, radius = VISION["hm-pheromone-vent"] or 25}
    end
  end

  -- Whole-surface searches were most of a tick here; Find keeps their results.
  for _, surface in pairs(game.surfaces) do
    if surface and surface.valid then
      for _, name in ipairs(SEARCHED_BUILDINGS) do
        for _, e in pairs(Find.by_name(surface, name, force)) do
          list[#list + 1] = {pos = {x = e.position.x, y = e.position.y}, surface = surface, radius = VISION[name] or 50}
        end
      end
      for _, e in pairs(Find.by_type(surface, UNIT_TYPES, force)) do
        local r = VISION[e.name] or (e.type == "unit" and 16 or 20)
        list[#list + 1] = {pos = {x = e.position.x, y = e.position.y}, surface = surface, radius = r}
      end
    end
  end

  return list
end

-- ── Chart around a source ──

local function chart_around(force, src)
  local r_chunks = math.ceil(src.radius / CHUNK_SIZE)
  local cx = math.floor(src.pos.x / CHUNK_SIZE)
  local cy = math.floor(src.pos.y / CHUNK_SIZE)
  for dx = -r_chunks, r_chunks do
    for dy = -r_chunks, r_chunks do
      local ccx = cx + dx
      local ccy = cy + dy
      local center_x = ccx * CHUNK_SIZE + CHUNK_SIZE / 2
      local center_y = ccy * CHUNK_SIZE + CHUNK_SIZE / 2
      local ddx = center_x - src.pos.x
      local ddy = center_y - src.pos.y
      if ddx*ddx + ddy*ddy <= src.radius * src.radius then
        pcall(function()
          force.chart(src.surface, {{ccx * CHUNK_SIZE, ccy * CHUNK_SIZE},
                                    {(ccx + 1) * CHUNK_SIZE, (ccy + 1) * CHUNK_SIZE}})
        end)
      end
    end
  end
end

local function chart_sources(sources)
  local force = Force.get_hive()
  if not force then return end
  for _, src in ipairs(sources) do
    if src.surface and src.surface.valid then
      chart_around(force, src)
    end
  end
end

-- ── Check: does the hivemind force have at least one living hive ──

local function has_any_hive()
  local force = Force.get_hive()
  -- The force keeps a count per entity name, which costs nothing to read.
  return force ~= nil and force.get_entity_count(shared.entities.hive) > 0
end

-- ── Public hooks ──

function M.tick()
  local s = State.get()
  local hive_exists = has_any_hive()

  if not hive_exists then return end

  -- Periodic chart around the sources, so memory builds up.
  if not s.fog_sources or game.tick % CHART_INTERVAL == 0 then
    s.fog_sources = gather_sources()
    chart_sources(s.fog_sources)
  end
end

function M.on_entity_died(event)
  -- Memory is not erased when a source dies.
end

function M.on_init()
  local s = State.get()
  -- On the mod's first run the flag is false. Do not reset it on load.
  if s.fog_purge_done == nil then
    s.fog_purge_done = false
  end
end

return M
