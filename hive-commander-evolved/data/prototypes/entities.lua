local shared = require("shared")
local space_age_assets = require("data.prototypes.space_age_assets")

-- ── Sprite helpers ──
local function tint_sprite(t, tint)
  if type(t) ~= "table" then return end
  if t.filename or t.filenames then t.tint = tint end
  if t.hr_version then tint_sprite(t.hr_version, tint) end
  if t.layers then for _, l in pairs(t.layers) do tint_sprite(l, tint) end end
  if t.sheets then for _, s in pairs(t.sheets) do tint_sprite(s, tint) end end
  if t.sheet  then tint_sprite(t.sheet, tint) end
  for _, dir in pairs{"north","south","east","west"} do
    if t[dir] then tint_sprite(t[dir], tint) end
  end
end

local invisible_tint = {r = 0, g = 0, b = 0, a = 0}
local function hide_sprite(t) tint_sprite(t, invisible_tint) end

local function add_flag(proto, flag)
  proto.flags = proto.flags or {}
  for _, existing in ipairs(proto.flags) do
    if existing == flag then return end
  end
  table.insert(proto.flags, flag)
end

local function lock_decon(proto) add_flag(proto, "not-deconstructable") end

local spawner_proto  = data.raw["unit-spawner"]["biter-spawner"]
local roboport_proto = data.raw["roboport"]["roboport"]
local lab_proto      = data.raw["lab"]["lab"]
local chest_proto    = data.raw["logistic-container"]["passive-provider-chest"]
local assembling_proto = data.raw["assembling-machine"]["assembling-machine-1"]

local function animation_from(proto)
  local source = (proto.graphics_set and proto.graphics_set.animations) or proto.animations
  if source and source[1] then return table.deepcopy(source[1]) end
  return table.deepcopy(source)
end

local function spawner_animation() return animation_from(spawner_proto) end

local function rescale_sprite(t, factor)
  if type(t) ~= "table" then return end
  if t.scale then t.scale = t.scale * factor end
  if t.hr_version then rescale_sprite(t.hr_version, factor) end
  if t.layers then for _, l in pairs(t.layers) do rescale_sprite(l, factor) end end
  if t.sheets then for _, s in pairs(t.sheets) do rescale_sprite(s, factor) end end
  if t.sheet  then rescale_sprite(t.sheet, factor) end
  for _, dir in pairs{"north","south","east","west"} do if t[dir] then rescale_sprite(t[dir], factor) end end
end

local function tinted_spawner_anim(tint)
  local anim = spawner_animation()
  tint_sprite(anim, tint)
  return anim
end

local function gleba_spawner_anim(scale)
  local anim = space_age_assets.gleba_spawner_animation()
  if scale and scale ~= 1 then rescale_sprite(anim, scale) end
  return anim
end

local function spawner_sprite(tint)
  local sprite = spawner_animation()
  sprite.frame_count = 1
  if sprite.layers then for _, layer in pairs(sprite.layers) do layer.frame_count = 1 end end
  if tint then tint_sprite(sprite, tint) end
  return sprite
end

local function worm_anim(tier, tint)
  local real = data.raw["turret"][tier .. "-worm-turret"] or data.raw["unit"][tier .. "-worm-turret"]
  if not real then return nil end
  local source
  if real.graphics_set then
    source = real.graphics_set.animation or real.graphics_set.animations
          or (real.graphics_set.base_visualisation and real.graphics_set.base_visualisation.animation)
          or (real.graphics_set.base_visualisation and real.graphics_set.base_visualisation.animations)
  end
  source = source or real.animations or real.animation or real.prepared_animation or real.folded_animation
  if not source then return nil end
  local anim
  if source[1] then anim = table.deepcopy(source[1])
  else anim = table.deepcopy(source) end
  if tint then tint_sprite(anim, tint) end
  return anim
end

local col_hive = {r = 0.90, g = 0.35, b = 0.05, a = 1}

-- ── Hive ──
local hive = table.deepcopy(roboport_proto)
hive.name = shared.entities.hive
hive.localised_name = {"entity-name." .. shared.entities.hive}
hive.localised_description = {"entity-description." .. shared.entities.hive}
hive.minable = {mining_time = 0.5, result = shared.items.hive}
hive.max_health = 2000
hive.logistics_radius = shared.ranges.hive
hive.construction_radius = shared.ranges.hive
hive.robot_slots_count = 0
hive.material_slots_count = 0
hive.energy_source = {type = "void"}
hive.energy_usage = "1W"
hive.charging_energy = "10MW"
hive.recharge_minimum = "1MJ"
hive.icon = space_age_assets.gleba_spawner_icon
hive.icon_size = space_age_assets.icon_size
hive.icons = nil
hide_sprite(hive.base)
hide_sprite(hive.base_patch)
hide_sprite(hive.door_animation_up)
hide_sprite(hive.door_animation_down)
hide_sprite(hive.recharging_animation)
hive.recharging_light = nil
hive.base_animation = gleba_spawner_anim(2.0)
lock_decon(hive)

-- ── Hive Node ──
local function space_age_boxes(category, name, default_collision, default_selection)
  local p = data.raw[category] and data.raw[category][name]
  if p and p.collision_box and p.selection_box then
    return table.deepcopy(p.collision_box), table.deepcopy(p.selection_box)
  end
  return default_collision, default_selection
end

local hive_node_collision, hive_node_selection = space_age_boxes("unit-spawner", "gleba-spawner-small", {{-1.4, -1.4}, {1.4, 1.4}}, {{-1.5, -1.5}, {1.5, 1.5}})

local hive_node = table.deepcopy(roboport_proto)
hive_node.name = shared.entities.hive_node
hive_node.localised_name = {"entity-name." .. shared.entities.hive_node}
hive_node.localised_description = {"entity-description." .. shared.entities.hive_node}
hive_node.minable = {mining_time = 0.5, result = shared.items.hive_node}
hive_node.max_health = 1000
hive_node.logistics_radius = shared.ranges.hive_node
hive_node.construction_radius = shared.ranges.hive_node
hive_node.robot_slots_count = 0
hive_node.material_slots_count = 0
hive_node.energy_source = {type = "void"}
hive_node.energy_usage = "1W"
hive_node.charging_energy = "1MW"
hive_node.recharge_minimum = "1MJ"
hive_node.icon = space_age_assets.gleba_spawner_small_icon
hive_node.icon_size = space_age_assets.icon_size
hive_node.icons = nil
hide_sprite(hive_node.base)
hide_sprite(hive_node.base_patch)
hide_sprite(hive_node.door_animation_up)
hide_sprite(hive_node.door_animation_down)
hide_sprite(hive_node.recharging_animation)
hive_node.recharging_light = nil
hive_node.base_animation = space_age_assets.gleba_spawner_small_animation()
hive_node.collision_box = hive_node_collision
hive_node.selection_box = hive_node_selection
lock_decon(hive_node)

-- ── Hive Lab ──
local hive_lab_collision, hive_lab_selection = space_age_boxes("lab", "biolab", {{-2.2, -2.2}, {2.2, 2.2}}, {{-2.5, -2.5}, {2.5, 2.5}})
local hive_lab = table.deepcopy(lab_proto)
hive_lab.name = shared.entities.hive_lab
hive_lab.localised_name = {"entity-name." .. shared.entities.hive_lab}
hive_lab.localised_description = {"entity-description." .. shared.entities.hive_lab}
hive_lab.minable = {mining_time = 0.5, result = shared.items.hive_lab}
hive_lab.inputs = {shared.items.pollution_science_pack}
hive_lab.energy_source = {type = "void"}
hive_lab.energy_usage = "1W"
hive_lab.researching_speed = 1
hive_lab.icon = space_age_assets.biolab_icon
hive_lab.icon_size = space_age_assets.icon_size
hive_lab.icons = nil
hive_lab.on_animation = space_age_assets.biolab_on_animation()
hive_lab.off_animation = space_age_assets.biolab_off_animation()
hive_lab.entity_info_icon_shift = nil
if hive_lab.working_visualisations then hive_lab.working_visualisations = nil end
if hive_lab.light then hive_lab.light = nil end
hive_lab.collision_box = hive_lab_collision
hive_lab.selection_box = hive_lab_selection
lock_decon(hive_lab)

-- ── Hive Worker ──
local worker_base = data.raw["unit"]["small-wriggler-pentapod"] or data.raw["unit"]["small-biter"]
local hive_worker = table.deepcopy(worker_base)
hive_worker.name = shared.entities.hive_worker
hive_worker.localised_name = {"entity-name." .. shared.entities.hive_worker}
hive_worker.localised_description = {"entity-description." .. shared.entities.hive_worker}
hive_worker.minable = nil
hive_worker.max_health = 100
hive_worker.movement_speed = (hive_worker.movement_speed or 0.05) * 1.5
hive_worker.distraction_cooldown = 0
hive_worker.pollution_to_join_attack = nil
hive_worker.spawning_time_modifier = nil
space_age_assets.apply_wriggler_unit(hive_worker)

-- ── Hive Storage Chest ──
local hive_storage = table.deepcopy(chest_proto)
hive_storage.name = shared.entities.hive_storage
hive_storage.localised_name = {"entity-name." .. shared.entities.hive_storage}
hive_storage.localised_description = {"entity-description." .. shared.entities.hive_storage}
hive_storage.minable = nil
hive_storage.inventory_size = 200
hive_storage.flags = {"not-blueprintable", "not-deconstructable"}
hive_storage.icon = spawner_proto.icon
hive_storage.icon_size = spawner_proto.icon_size
hive_storage.icons = nil
if hive_storage.picture then hide_sprite(hive_storage.picture) end
if hive_storage.animation then hide_sprite(hive_storage.animation) end
hive_storage.circuit_connector = nil
hive_storage.circuit_wire_max_distance = 0
hive_storage.selectable_in_game = true

-- ── Pollution Generator (debug) ──
local pollution_gen = table.deepcopy(data.raw["container"]["iron-chest"])
pollution_gen.name = shared.entities.pollution_generator
pollution_gen.localised_name = {"entity-name." .. shared.entities.pollution_generator}
pollution_gen.localised_description = {"entity-description." .. shared.entities.pollution_generator}
pollution_gen.minable = {mining_time = 0.5, result = shared.items.pollution_generator}
pollution_gen.inventory_size = 1
pollution_gen.icon = spawner_proto.icon
pollution_gen.icon_size = spawner_proto.icon_size
pollution_gen.icons = nil
tint_sprite(pollution_gen.picture, {r = 0.9, g = 0.2, b = 0.0, a = 1})
lock_decon(pollution_gen)

-- ── Proxy (гнёзда, черви) ──
local function make_proxy(name, color, footprint, selection, anim_override)
  local proxy = table.deepcopy(lab_proto)
  proxy.name = name
  proxy.localised_name = {"entity-name." .. name}
  proxy.localised_description = {"entity-description." .. name}
  proxy.minable = nil
  proxy.flags = {"not-deconstructable", "not-rotatable", "placeable-neutral", "player-creation"}
  proxy.collision_box = footprint
  proxy.selection_box = selection
  proxy.inputs = {}
  proxy.energy_source = {type = "void"}
  proxy.energy_usage = "1W"
  proxy.icon = spawner_proto.icon
  proxy.icon_size = spawner_proto.icon_size
  proxy.icons = nil
  if anim_override then
    proxy.on_animation = anim_override
    proxy.off_animation = anim_override
  else
    proxy.on_animation = tinted_spawner_anim(color)
    proxy.off_animation = tinted_spawner_anim(color)
  end
  if proxy.working_visualisations then proxy.working_visualisations = nil end
  if proxy.light then proxy.light = nil end
  return proxy
end

local spawner_ghost = make_proxy(shared.entities.spawner_ghost, col_hive, {{-2.2, -2.2}, {2.2, 2.2}}, {{-2.5, -2.5}, {2.5, 2.5}})
local col_spitter = {r = 0.45, g = 0.85, b = 0.20, a = 1}
local spitter_spawner_ghost = make_proxy(shared.entities.spitter_spawner_ghost, col_spitter, {{-2.2, -2.2}, {2.2, 2.2}}, {{-2.5, -2.5}, {2.5, 2.5}})

local worm_colors = {
  small    = {r = 0.50, g = 0.20, b = 0.60, a = 1},
  medium   = {r = 0.55, g = 0.10, b = 0.65, a = 1},
  big      = {r = 0.65, g = 0.08, b = 0.75, a = 1},
  behemoth = {r = 0.80, g = 0.05, b = 0.85, a = 1}
}
local worm_proxies = {}
for _, tier in pairs(shared.worm_tiers) do
  local w = shared.worm[tier]
  local anim = worm_anim(tier, worm_colors[tier])
  worm_proxies[#worm_proxies + 1] = make_proxy(w.ghost, worm_colors[tier], {{-1.4, -1.4}, {1.4, 1.4}}, {{-1.5, -1.5}, {1.5, 1.5}}, anim)
end

-- ============================================
-- ── ХИМИЧЕСКИЙ УЛЕЙ ──
-- ============================================
local chemical_hive = table.deepcopy(assembling_proto)
chemical_hive.name = shared.entities.chemical_hive
chemical_hive.localised_name = {"entity-name." .. shared.entities.chemical_hive}
chemical_hive.localised_description = {"entity-description." .. shared.entities.chemical_hive}
chemical_hive.minable = {mining_time = 0.5, result = shared.items.chemical_hive}
chemical_hive.max_health = 1000
chemical_hive.energy_source = {type = "void"}
chemical_hive.energy_usage = "1W"
chemical_hive.crafting_categories = {"chemistry"}
chemical_hive.crafting_speed = 1
chemical_hive.icon = "__hive-commander-evolved__/graphics/entity/chemical-hive/chemical-hive.png"
chemical_hive.icon_size = 256
chemical_hive.icons = nil

chemical_hive.light = {intensity = 0.4, size = 15, color = {r = 0, g = 1, b = 0}}

chemical_hive.graphics_set = {
    animation = {
        filename = "__hive-commander-evolved__/graphics/entity/chemical-hive/chemical-hive.png",
        width = 256, height = 256, scale = 0.5,
        frame_count = 1, line_length = 1,
        mipmap_count = 1,
    },
    working_visualisations = {
        {
            animation = {
                filename = "__hive-commander-evolved__/graphics/entity/chemical-hive/chemical-hive.png",
                width = 256, height = 256, scale = 0.5,
                frame_count = 1, line_length = 1,
                draw_as_glow = true,
                blend_mode = "additive",
                tint = {r = 0.4, g = 1.0, b = 0.4, a = 0.35},
            }
        }
    }
}

chemical_hive.collision_box = {{-1.4, -1.4}, {1.4, 1.4}}
chemical_hive.selection_box = {{-1.5, -1.5}, {1.5, 1.5}}
chemical_hive.next_upgrade_target = nil
chemical_hive.next_upgrade = nil
lock_decon(chemical_hive)

-- ============================================
-- ЮНИТЫ УЛЬЯ (кусаки / плеваки)
-- ============================================
local HIVE_UNIT_STATS =
{
  ["hm-small-biter"]      = {hp = 25,   damage = 4},
  ["hm-medium-biter"]     = {hp = 100,  damage = 10},
  ["hm-big-biter"]        = {hp = 500,  damage = 25},
  ["hm-behemoth-biter"]   = {hp = 1000, damage = 60},
  ["hm-small-spitter"]    = {hp = 15,   damage = 8,   range = 15},
  ["hm-medium-spitter"]   = {hp = 50,   damage = 20,  range = 16},
  ["hm-big-spitter"]      = {hp = 250,  damage = 45,  range = 18},
  ["hm-behemoth-spitter"] = {hp = 750,  damage = 120, range = 22},
}

local function make_hive_unit(base_name, new_name)
  local base = data.raw["unit"][base_name]
  if not base then return nil end
  local u = table.deepcopy(base)
  u.name = new_name
  u.localised_name = {"entity-name." .. new_name}
  u.localised_description = {"entity-description." .. new_name}
  u.flags = u.flags or {}
  local stats = HIVE_UNIT_STATS[new_name]
  if stats then
    if stats.hp then u.max_health = stats.hp end
    if stats.range and u.attack_parameters then
      u.attack_parameters.range = stats.range
    end
  end
  return u
end

local function set_melee_damage(unit, damage)
  if not (unit and unit.attack_parameters) then return end
  local at = unit.attack_parameters.ammo_type
  if type(at) ~= "table" then return end
  local delivery = at.action and at.action.action_delivery
  if not (delivery and delivery.target_effects) then return end
  for _, eff in pairs(delivery.target_effects) do
    if eff.damage and eff.damage.amount then
      eff.damage.amount = damage
    end
  end
end

local function set_projectile_damage(unit, damage)
  if not (unit and unit.attack_parameters) then return end
  local at = unit.attack_parameters.ammo_type
  if type(at) ~= "table" then return end
  local delivery = at.action and at.action.action_delivery
  if not delivery then return end

  local proj_name = delivery.projectile
  if not proj_name then
    if delivery.target_effects then
      for _, eff in pairs(delivery.target_effects) do
        if eff.damage and eff.damage.amount then
          eff.damage.amount = damage
        end
      end
    end
    return
  end

  local base_proj = data.raw["projectile"] and data.raw["projectile"][proj_name]
  if not base_proj then return end

  local new_proj_name = unit.name .. "-projectile"
  local new_proj = table.deepcopy(base_proj)
  new_proj.name = new_proj_name

  if new_proj.action then
    local d2 = new_proj.action.action_delivery
    if d2 and d2.target_effects then
      for _, eff in pairs(d2.target_effects) do
        if eff.damage and eff.damage.amount then
          eff.damage.amount = damage
        end
      end
    end
  end
  data:extend{new_proj}

  delivery.projectile = new_proj_name
end

local hive_units = {
  make_hive_unit("small-biter",      "hm-small-biter"),
  make_hive_unit("medium-biter",     "hm-medium-biter"),
  make_hive_unit("big-biter",        "hm-big-biter"),
  make_hive_unit("behemoth-biter",   "hm-behemoth-biter"),
  make_hive_unit("small-spitter",    "hm-small-spitter"),
  make_hive_unit("medium-spitter",   "hm-medium-spitter"),
  make_hive_unit("big-spitter",      "hm-big-spitter"),
  make_hive_unit("behemoth-spitter", "hm-behemoth-spitter"),
}
for _, u in pairs(hive_units) do
  if u then
    local stats = HIVE_UNIT_STATS[u.name]
    if stats then
      if u.name:find("biter") then
        set_melee_damage(u, stats.damage)
      elseif u.name:find("spitter") then
        set_projectile_damage(u, stats.damage)
      end
    end
    data:extend{u}
  end
end

-- ============================================
-- ── БАРАКИ УЛЬЯ ──
-- ============================================
local barracks = table.deepcopy(assembling_proto)
barracks.name = "hm-hive-barracks"
barracks.localised_name = {"entity-name.hm-hive-barracks"}
barracks.localised_description = {"entity-description.hm-hive-barracks"}
barracks.minable = {mining_time = 0.5, result = "hm-hive-barracks"}
barracks.max_health = 1500
barracks.energy_source = {type = "void"}
barracks.energy_usage = "1W"
barracks.crafting_categories = {"chemistry"}
barracks.crafting_speed = 1
barracks.icon = "__hive-commander-evolved__/graphics/entity/hive-barracks/hive-barracks.png"
barracks.icon_size = 256
barracks.icons = nil

barracks.light = {intensity = 0.35, size = 15, color = {r = 0.8, g = 0.2, b = 1}}

barracks.graphics_set = {
    animation = {
        filename = "__hive-commander-evolved__/graphics/entity/hive-barracks/hive-barracks.png",
        width = 256, height = 256, scale = 0.5,
        frame_count = 1, line_length = 1,
        mipmap_count = 1,
    },
    working_visualisations = {
        {
            animation = {
                filename = "__hive-commander-evolved__/graphics/entity/hive-barracks/hive-barracks.png",
                width = 256, height = 256, scale = 0.5,
                frame_count = 1, line_length = 1,
                draw_as_glow = true,
                blend_mode = "additive",
                tint = {r = 0.8, g = 0.4, b = 1.0, a = 0.35},
            }
        }
    }
}

barracks.collision_box = {{-2.2, -2.2}, {2.2, 2.2}}
barracks.selection_box = {{-2.5, -2.5}, {2.5, 2.5}}
barracks.next_upgrade_target = nil
barracks.next_upgrade = nil
lock_decon(barracks)

-- ============================================
-- ── АЛТАРЬ МУТАЦИИ ──
-- ============================================
local altar = table.deepcopy(assembling_proto)
altar.name = "hm-mutation-altar"
altar.localised_name = {"entity-name.hm-mutation-altar"}
altar.localised_description = {"entity-description.hm-mutation-altar"}
altar.minable = {mining_time = 0.5, result = "hm-mutation-altar"}
altar.max_health = 2000
altar.energy_source = {type = "void"}
altar.energy_usage = "1W"
altar.crafting_categories = {"chemistry"}
altar.crafting_speed = 1
altar.icon = "__hive-commander-evolved__/graphics/entity/mutation-altar/mutation-altar.png"
altar.icon_size = 256
altar.icons = nil

altar.light = {intensity = 0.5, size = 15, color = {r = 0, g = 1, b = 0.4}}

altar.graphics_set = {
    animation = {
        filename = "__hive-commander-evolved__/graphics/entity/mutation-altar/mutation-altar.png",
        width = 256, height = 256, scale = 0.5,
        frame_count = 1, line_length = 1,
        mipmap_count = 1,
    },
    working_visualisations = {
        {
            animation = {
                filename = "__hive-commander-evolved__/graphics/entity/mutation-altar/mutation-altar.png",
                width = 256, height = 256, scale = 0.5,
                frame_count = 1, line_length = 1,
                draw_as_glow = true,
                blend_mode = "additive",
                tint = {r = 0.3, g = 1.0, b = 0.5, a = 0.35},
            }
        }
    }
}

altar.collision_box = {{-2.2, -2.2}, {2.2, 2.2}}
altar.selection_box = {{-2.5, -2.5}, {2.5, 2.5}}
altar.next_upgrade_target = nil
altar.next_upgrade = nil
lock_decon(altar)

-- ============================================
-- ── ТОКСИЧНЫЙ НАРОСТ ──
-- ============================================
local toxic_growth = table.deepcopy(data.raw["container"]["iron-chest"])
toxic_growth.name = "hm-toxic-growth"
toxic_growth.localised_name = {"entity-name.hm-toxic-growth"}
toxic_growth.localised_description = {"entity-description.hm-toxic-growth"}
toxic_growth.minable = {mining_time = 0.5, result = "hm-toxic-growth"}
toxic_growth.max_health = 500
toxic_growth.inventory_size = 0
toxic_growth.icon = "__hive-commander-evolved__/graphics/entity/toxic-growth/toxic-growth.png"
toxic_growth.icon_size = 256
toxic_growth.icons = nil

toxic_growth.picture = {
  filename = "__hive-commander-evolved__/graphics/entity/toxic-growth/toxic-growth-entity.png",
  width    = 256,
  height   = 256,
  scale    = 0.5,
  shift    = {0, 0},
}

toxic_growth.light = {
  intensity = 0.5,
  size      = 15,
  color     = {r = 0.5, g = 1.0, b = 0.2},
}

toxic_growth.collision_box = {{-1.4, -1.4}, {1.4, 1.4}}
toxic_growth.selection_box = {{-1.5, -1.5}, {1.5, 1.5}}
lock_decon(toxic_growth)

data:extend({barracks, altar, toxic_growth})

-- ============================================
-- ── НЕВИДИМЫЙ МАРКЕР ПОВЫШЕНИЯ УЗЛА ──
-- ============================================
-- Нужен только для того, чтобы предмет hm-promote-node был placeable
-- и срабатывал on_built_entity. В момент постройки уничтожается,
-- а promote.lua выполняет само действие.
local promote_marker = table.deepcopy(data.raw["container"]["iron-chest"])
promote_marker.name = "hm-promote-node-marker"
promote_marker.localised_name = {"entity-name.hm-promote-node-marker"}
promote_marker.localised_description = {"entity-description.hm-promote-node-marker"}
promote_marker.minable = nil
promote_marker.max_health = 1
promote_marker.inventory_size = 0
promote_marker.flags = {"placeable-off-grid", "not-on-map", "not-deconstructable", "not-blueprintable", "hide-alt-info"}
promote_marker.collision_box = nil
promote_marker.selection_box = nil
promote_marker.selectable_in_game = false
promote_marker.circuit_connector = nil
promote_marker.circuit_wire_max_distance = 0
promote_marker.open_sound = nil
promote_marker.close_sound = nil
promote_marker.picture = {
  filename = "__core__/graphics/white-square.png",
  width    = 1,
  height   = 1,
  scale    = 0.001,
  tint     = {r = 0, g = 0, b = 0, a = 0},
}
lock_decon(promote_marker)

data:extend({promote_marker})

data:extend({
  {
    type     = "sprite",
    name     = "hm-demolisher-icon",
    filename = "__space-age__/graphics/icons/small-demolisher.png",
    width    = 64,
    height   = 64,
    scale    = 1.0,
  }
})

data:extend({
  hive, hive_node, hive_lab, hive_worker, hive_storage, pollution_gen,
  spawner_ghost, spitter_spawner_ghost,
  chemical_hive
})
for _, w in pairs(worm_proxies) do data:extend{w} end
