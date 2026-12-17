-- Фаза 2: бесконечные апгрейды юнитов улья.
--
-- Реализованы:
--   * Ярость роя    — только tech-effect (движок), скрипта не требует.
--   * Быстрые лапы  — этот модуль отдаёт множитель, unit_control.lua его применяет.
--   * Регенерация   — per-tick heal по всем юнитам улья (раз в секунду).
--   * Едкая слюна   — on_entity_damaged → трекинг жертвы + кислотный DoT.
--
-- НЕ реализованы (требуют data-правок или невозможны в рантайме):
--   * Прочность панциря (+HP)  — max_health read-only.
--   * Дальнобойность (+range)  — часть прототипа.

local shared    = require("shared")
local State     = require("script.state")
local Force     = require("script.force")
local Find = require("script.find")

local M = {}

-- ── Уровни технологий ─────────────────────────────────────────────────────
-- tech.level = "следующий уровень для исследования" → завершено уровней = level - 1.

local function tech_level(name)
  local force = Force.get_hive()
  if not force then return 0 end
  local tech = force.technologies[name]
  if not tech then return 0 end
  local lvl = (tech.level or 1) - 1
  if lvl < 0 then lvl = 0 end
  return lvl
end

-- Принимает surface (опционально), чтобы учесть планетные множители
-- из Hive In Space (например, замедление на Аквило).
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

-- ── Регенерация ───────────────────────────────────────────────────────────

local regen_acc = 0

function M.tick_regen()
  local frac = M.regen_fraction_per_sec()
  if frac <= 0 then return end
  local force = Force.get_hive()
  if not force then return end
  -- Раз в секунду лечим всех юнитов улья. find_entities_filtered по одной
  -- поверхности приемлемо, т.к. технология обычно исследуется поздно.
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

-- ── Едкая слюна (DoT) ─────────────────────────────────────────────────────
--
-- state.acid_dots[victim_unit_number] = {
--   victim = LuaEntity,
--   expires = uint,
--   dps = number,
--   next_tick = uint,
-- }

local DOT_DURATION_TICKS = 3 * 60     -- 3 секунды
local DOT_TICK_INTERVAL  = 30         -- применяем раз в 0.5 сек

function M.on_entity_damaged(event)
  local dps = M.saliva_dps()
  if dps <= 0 then return end
  local victim = event.entity
  local cause  = event.cause
  if not (victim and victim.valid and cause and cause.valid) then return end
  if cause.force.name ~= shared.force_name then return end
  if victim.force and victim.force.name == shared.force_name then return end
  -- Нейтральные (деревья, камни) — без unit_number, движок их не отдаёт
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

-- ── Публичный тик ─────────────────────────────────────────────────────────

function M.tick(tick)
  -- Регенерация — раз в секунду
  if tick % 60 == 0 then
    M.tick_regen()
  end
  -- DoT — каждый тик (быстрый выход, если очередь пуста)
  M.tick_dots()
end

return M