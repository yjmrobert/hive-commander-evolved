-- Туман войны как у инженеров:
--   * Память карты (chart) накапливается по мере разведки юнитами.
--   * Никогда не стирается сама по себе.
--   * ПРИ ПЕРВОМ улье (когда ни у кого ещё нет улья) — разовая очистка
--     всей памяти карты. Дальше копится заново.
--   * Если другой игрок уже поставил свой улей — очистки нет.
--   * Если все ульи уничтожены — флаг сбрасывается, следующая постройка
--     улья снова запустит очистку.
--
-- Камера ограничена радиусом 96 тайлов от ближайшего источника обзора.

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
  ["hm-chemical-hive"]    = 50,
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
local MAX_CAM_DIST    = 128
local MAX_CAM_DIST_SQ = MAX_CAM_DIST * MAX_CAM_DIST
local PULL_STEP_TILES = 4
local PULL_INTERVAL   = 6
local CHART_INTERVAL  = 30

-- Buildings that are not in the mod's own lists and have to be searched for.
local SEARCHED_BUILDINGS = {"hm-hive-barracks", "hm-mutation-altar", "hm-chemical-hive"}
local UNIT_TYPES = {"spider-unit", "unit"}

local function dbg(msg)
  if not shared.feature_enabled("hm-debug-telemetry") then return end
  log("[hm-fog] tick=" .. tostring(game.tick) .. " " .. msg)
end

-- ── Источники обзора ───────────────────────────────────────────────────────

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

-- ── Chart вокруг источника ────────────────────────────────────────────────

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

-- ── Проверка: есть ли хоть один живой улей у силы hivemind ────────────────

local function has_any_hive()
  local force = Force.get_hive()
  -- The force keeps a count per entity name, which costs nothing to read.
  return force ~= nil and force.get_entity_count(shared.entities.hive) > 0
end

-- ── Разовая очистка карты ─────────────────────────────────────────────────

local function purge_all_charts_once()
  local force = Force.get_hive()
  if not force then return end
  local count = 0
  for _, surface in pairs(game.surfaces) do
    if surface and surface.valid then
      local ok, iter = pcall(function() return surface.get_chunks() end)
      if ok and iter then
        for chunk in iter do
          local cx = chunk.x or chunk[1]
          local cy = chunk.y or chunk[2]
          if cx and cy then
            pcall(function() force.unchart_chunk({cx, cy}, surface) end)
            count = count + 1
          end
        end
      end
    end
  end
  dbg("purge: uncharted " .. tostring(count) .. " chunks")
end

-- ── Ограничение камеры игрока ──────────────────────────────────────────────

local function nearest_source_to(player, sources)
  local best, best_d2
  for _, src in ipairs(sources) do
    if src.surface == player.surface then
      local dx = src.pos.x - player.position.x
      local dy = src.pos.y - player.position.y
      local d2 = dx*dx + dy*dy
      if not best_d2 or d2 < best_d2 then
        best_d2 = d2
        best    = src
      end
    end
  end
  return best, best_d2
end

-- Жёсткая стенка: если игрок за пределами лимита — мгновенно отбрасываем
-- на границу. Ощущение «врезался в стенку».
local function pull_player_towards(player, src)
  local dx = player.position.x - src.pos.x
  local dy = player.position.y - src.pos.y
  local dist = math.sqrt(dx*dx + dy*dy)
  if dist <= MAX_CAM_DIST then return end
  local ux = dx / dist
  local uy = dy / dist
  local new_pos = {x = src.pos.x + ux * MAX_CAM_DIST, y = src.pos.y + uy * MAX_CAM_DIST}
  pcall(function() player.teleport(new_pos) end)
end

local function constrain_players(sources)
  local s = State.get()
  for pi in pairs(s.joined_players or {}) do
    local player = game.get_player(pi)
    if player and player.valid and player.connected
       and player.force.name == "hivemind"
       and player.surface and player.surface.valid then
      local src, d2 = nearest_source_to(player, sources)
      if src and d2 and d2 > MAX_CAM_DIST_SQ then
        pull_player_towards(player, src)
      end
    end
  end
end

-- ── Публичные хуки ─────────────────────────────────────────────────────────

function M.tick()
  local s = State.get()
  local hive_exists = has_any_hive()

  -- Сброс флага: если ульев больше нет — следующая постройка вызовет
  -- очистку заново.
  if not hive_exists then
    if s.fog_purge_done then
      s.fog_purge_done = false
    end
    return
  end

  -- Есть улей, но очистка ещё не сделана — делаем (один раз).
  if not s.fog_purge_done then
    purge_all_charts_once()
    s.fog_purge_done = true
  end

  -- Периодический chart вокруг источников → память копится.
  -- The camera limit below uses the same list, so the map is searched once
  -- every half second instead of five times every tenth of a second.
  if not s.fog_sources or game.tick % CHART_INTERVAL == 0 then
    s.fog_sources = gather_sources()
    chart_sources(s.fog_sources)
  end
end

function M.tick_camera()
  -- The list is kept in storage, not a local: it moves players, so a client
  -- that joins mid-game has to work from the same list as the server.
  local sources = State.get().fog_sources
  if sources and #sources > 0 and game.tick % PULL_INTERVAL == 0 then
    constrain_players(sources)
  end
end

function M.on_entity_died(event)
  -- Память не стирается при смерти источника.
end

function M.on_init()
  local s = State.get()
  -- На первом запуске мода флаг = false. Не сбрасываем при загрузке.
  if s.fog_purge_done == nil then
    s.fog_purge_done = false
  end
end

return M
