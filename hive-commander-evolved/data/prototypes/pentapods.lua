-- ============================================
-- HIVE PENTAPODS (spider-unit): loaded in data-final-fixes
-- ============================================
-- IMPORTANT: this file is called from data-final-fixes.lua, not from data.lua.
-- Reason: space-age loads the pentapod prototypes in the data.lua phase AFTER
-- our mod (see factorio-current.log). In data.lua data.raw["spider-unit"]
-- is empty and our lookups return nil. data-final-fixes runs AFTER
-- space-age, so the pentapods already exist here.

local shared = require("shared")

-- IMPORTANT: wrigglers in SA are type="unit", while strafers and stompers are
-- type="spider-unit". An inconsistency in the game, so look in both.
local SPIDER_UNITS = {}
for name, proto in pairs(data.raw["spider-unit"] or {}) do SPIDER_UNITS[name] = proto end
for name, proto in pairs(data.raw["unit"] or {})        do SPIDER_UNITS[name] = proto end

local PENTAPOD_BASES = {
  wriggler = "small-wriggler-pentapod",
  strafer  = "medium-strafer-pentapod",
  stomper  = "big-stomper-pentapod",
}

log("[HMR/pentapods] wriggler base = " .. tostring(PENTAPOD_BASES.wriggler) ..
    " exists=" .. tostring(SPIDER_UNITS[PENTAPOD_BASES.wriggler] ~= nil))
log("[HMR/pentapods] strafer  base = " .. tostring(PENTAPOD_BASES.strafer) ..
    " exists=" .. tostring(SPIDER_UNITS[PENTAPOD_BASES.strafer] ~= nil))
log("[HMR/pentapods] stomper  base = " .. tostring(PENTAPOD_BASES.stomper) ..
    " exists=" .. tostring(SPIDER_UNITS[PENTAPOD_BASES.stomper] ~= nil))

local function make_hive_pentapod(base_name, new_name, hp_mult, dmg_mult, spd_mult)
  local base_unit = SPIDER_UNITS[base_name]
  if not base_unit then return nil end

  local u = table.deepcopy(base_unit)
  u.name = new_name
  u.localised_name = {"entity-name." .. new_name}
  u.localised_description = {"entity-description." .. new_name}

  if base_unit.max_health and base_unit.max_health > 0 then
    u.max_health = math.floor(base_unit.max_health * hp_mult)
  end
  if base_unit.speed then
    u.speed = base_unit.speed * spd_mult
  end

  if u.attack_parameters and u.attack_parameters.ammo_type then
    local at = u.attack_parameters.ammo_type
    if type(at) == "table" and at.action and at.action.action_delivery
       and at.action.action_delivery.target_effects then
      for _, eff in pairs(at.action.action_delivery.target_effects) do
        if eff.damage and eff.damage.amount then
          eff.damage.amount = math.floor(eff.damage.amount * dmg_mult)
        end
      end
    end
  end

  -- Remove everything that could crash an engineer's client.
  u.dying_trigger_effect = nil
  u.dying_explosion = nil
  u.spawning_time_modifier = nil
  u.working_sound = nil
  u.warcry = nil
  -- spider_legs should be inherited, but check.
  if u.spider_legs then
    for _, leg in pairs(u.spider_legs) do
      if leg.leg_injury_animation then leg.leg_injury_animation = nil end
    end
  end

  return u
end

local hive_pentapods = {
  make_hive_pentapod(PENTAPOD_BASES.wriggler, "hm-wriggler", 1.0, 1.2, 1.0),
  make_hive_pentapod(PENTAPOD_BASES.strafer,  "hm-strafer",  1.5, 1.0, 0.95),
  make_hive_pentapod(PENTAPOD_BASES.stomper,  "hm-stomper",  1.2, 1.5, 0.90),
}
for _, u in pairs(hive_pentapods) do
  if u then data:extend{u} end
end

-- Items for the pentapods (the icon comes straight from the copied hm unit)
local pentapod_item_defs = {"hm-wriggler", "hm-strafer", "hm-stomper"}
for _, item_name in ipairs(pentapod_item_defs) do
  local unit = data.raw["spider-unit"] and data.raw["spider-unit"][item_name]
  if unit then
    local proto = {
      type = "item",
      name = item_name,
      localised_name = {"entity-name." .. item_name},
      localised_description = {"entity-description." .. item_name},
      subgroup = "defensive-structure",
      order = "z[hive]-u[" .. item_name .. "]",
      stack_size = 50,
    }
    if unit.icons then
      proto.icons = table.deepcopy(unit.icons)
      proto.icon_size = unit.icon_size or (unit.icons[1] and unit.icons[1].icon_size) or 64
    elseif unit.icon then
      proto.icon = unit.icon
      proto.icon_size = unit.icon_size or 64
    end
    data:extend{proto}
  end
end