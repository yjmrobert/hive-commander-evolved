local shared = {}

shared.force_name = "hivemind"
shared.permission_group = "hm-hive-director"
shared.permission_group_unlocked = "hm-hive-director-unlocked"
shared.creature_item_prefix = "hm-creature-"

shared.gui =
{
  join_button   = "hm-join-hive-button",
  reject_button = "hm-reject-hive-button"
}

shared.worm_tiers = {"small", "medium", "big", "behemoth"}

local function worm_real(tier)  return tier .. "-worm-turret" end
local function worm_item(tier)  return "hm-" .. tier .. "-worm" end
local function worm_ghost(tier) return "hm-" .. tier .. "-worm-ghost" end
local function worm_recipe(tier) return "hm-" .. tier .. "-worm" end
local function worm_tech(tier)  return "hm-worms-" .. tier end

shared.entities =
{
  hive = "hm-hive",
  hive_node = "hm-hive-node",
  hive_lab = "hm-hive-lab",
  hive_storage = "hm-hive-storage",
  hive_worker = "hm-hive-worker",
  pollution_generator = "hm-pollution-generator",
  spawner_ghost = "hm-spawner-ghost",
  spitter_spawner_ghost = "hm-spitter-spawner-ghost",
  chemical_hive = "hm-chemical-hive",
  hive_barracks  = "hm-hive-barracks",
  mutation_altar = "hm-mutation-altar",
  toxic_growth   = "hm-toxic-growth",
}

shared.items =
{
  hive = "hm-hive",
  hive_node = "hm-hive-node",
  hive_lab = "hm-hive-lab",
  hive_spawner = "hm-biter-spawner",
  hive_spitter_spawner = "hm-spitter-spawner",
  pheromones = "hm-pheromones",
  pollution = "hm-pollution",
  pollution_science_pack = "hm-pollution-science-pack",
  pollution_generator = "hm-pollution-generator",
  promote_node = "hm-promote-node",
  chemical_hive = "hm-chemical-hive",
  hive_barracks  = "hm-hive-barracks",
  mutation_altar = "hm-mutation-altar",
  toxic_growth   = "hm-toxic-growth",
}

shared.recipes =
{
  hive = "hm-hive",
  hive_node = "hm-hive-node",
  hive_lab = "hm-hive-lab",
  hive_spawner = "hm-biter-spawner",
  hive_spitter_spawner = "hm-spitter-spawner",
  pheromones_on = "hm-pheromones-on",
  pollution_generator = "hm-pollution-generator",
  promote_node = "hm-promote-node",
  chemical_hive = "hm-chemical-hive",
  hive_barracks  = "hm-hive-barracks",
  mutation_altar = "hm-mutation-altar",
  toxic_growth   = "hm-toxic-growth",
}

shared.technologies =
{
  hive_spawners = "hm-hive-spawners",
  hive_labs = "hm-hive-labs",
  worms_small = "hm-worms-small",
  worms_medium = "hm-worms-medium",
  worms_big = "hm-worms-big",
  worms_behemoth = "hm-worms-behemoth",
  attraction_reach = "hm-attraction-reach",
  hive_supremacy = "hm-hive-supremacy",

  hive_barracks  = "hm-hive-barracks",
  mutation_altar = "hm-mutation-altar",
  toxic_growth   = "hm-toxic-growth",

  -- Фаза 2
  unit_fury   = "hm-unit-fury",
  unit_legs   = "hm-unit-legs",
  unit_regen  = "hm-unit-regen",
  unit_saliva = "hm-unit-saliva",
}

shared.attraction_reach_step = 0.1

shared.worm = {}
for _, tier in pairs(shared.worm_tiers) do
  shared.worm[tier] =
  {
    real   = worm_real(tier),
    item   = worm_item(tier),
    ghost  = worm_ghost(tier),
    recipe = worm_recipe(tier),
    tech   = worm_tech(tier)
  }
end

shared.ranges =
{
  hive      = 50,
  hive_node = 25
}

shared.intervals =
{
  supply         = 60,
  workers        = 6,
  creep          = 3,
  labels         = 30,
  loadout        = 60,
  supremacy      = 1,
  scan           = 60,
  reconcile      = 600,
  forbidden_zone = 30
}

shared.hive_workers_per_hive = 5
shared.workers_arrival_radius = 2
shared.workers_timeout_ticks = 60 * 60
shared.workers_max_attempts = 3

shared.build_costs =
{
  [shared.entities.hive_node]             = 100,
  [shared.entities.hive_lab]              = 150,
  [shared.entities.spawner_ghost]         = 500,
  [shared.entities.spitter_spawner_ghost] = 500,
  [shared.entities.chemical_hive]         = 150,
  ["hm-hive-barracks"]                    = 500,
  ["hm-mutation-altar"]                   = 1000,
  ["hm-toxic-growth"]                     = 750,
}

for _, tier in pairs(shared.worm_tiers) do
  local tier_cost = ({small = 200, medium = 350, big = 600, behemoth = 1000})[tier]
  shared.build_costs[shared.worm[tier].ghost] = tier_cost
end

shared.ghost_items =
{
  [shared.entities.spawner_ghost]         = shared.items.hive_spawner,
  [shared.entities.spitter_spawner_ghost] = shared.items.hive_spitter_spawner,
}
for _, tier in pairs(shared.worm_tiers) do
  shared.ghost_items[shared.worm[tier].ghost] = shared.worm[tier].item
end

-- Hive In Space: Споро-Ракета.
shared.build_costs["his-spore-rocket"] = 5000
shared.ghost_items["his-spore-rocket"] = "his-spore-rocket"

shared.item_pollution_factors =
{
  ["wood"]                  = 1,
  ["coal"]                  = 1,
  ["stone"]                 = 1,
  ["iron-ore"]              = 1,
  ["copper-ore"]            = 1,
  ["iron-plate"]            = 1,
  ["copper-plate"]          = 1,
  ["steel-plate"]           = 5,
  ["iron-stick"]            = 1,
  ["iron-gear-wheel"]       = 2,
  ["copper-cable"]          = 1,
  ["electronic-circuit"]    = 5,
  ["advanced-circuit"]      = 15,
  ["processing-unit"]       = 50,
  ["plastic-bar"]           = 3,
  ["sulfur"]                = 2,
  ["battery"]               = 5,
  ["explosives"]            = 5,
  ["pipe"]                  = 1,
  ["engine-unit"]           = 10,
  ["electric-engine-unit"]  = 25,
  ["flying-robot-frame"]    = 50,
  ["low-density-structure"] = 30,
  ["lubricant"]             = 1,
  ["water"]                 = 0,
  ["concrete"]              = 1,
  ["refined-concrete"]      = 2,
  ["stone-brick"]           = 1
}
shared.default_item_pollution_factor = 2
shared.fallback_build_cost = 100

shared.pollution_generator_per_tick = 10000 / 3600

shared.science =
{
  pollution_per_pack = 5
}

shared.recruit =
{
  per_spawner_per_second = 0.05,
  bucket_cap_factor = 10,
  gate_attack_groups = false
}

shared.anchor =
{
  construction_ticks = 30 * 60
}

shared.starting_pollution = 1000

shared.promotion =
{
  cost          = 1000,
  search_radius = 20
}

shared.network =
{
  evolution_step      = 0.05,
  uncap_at_node       = 50,
  uncap_at_evolution  = 0.90
}

shared.pheromones =
{
  unlock_evolution = 0.05
}

shared.forbidden_zone =
{
  chunk_radius = 2,
  scout_radius = 96
}

shared.pheromone_burst =
{
  arrival_radius      = 16,
  timeout_ticks       = 30 * 60,
  disgorge_cap_factor = 3
}

shared.supremacy =
{
  tree_lifetime          = 30,
  building_lifetime      = 60,
  tree_pollution_default = 50,
  research_packs         = 200,
  candidate_scan         = 600
}

shared.creep_tile = "hm-creep"

shared.creep_radius =
{
  hive      = 50,
  hive_node = 25
}

shared.creep_tiles_per_call =
{
  hive      = 12,
  hive_node = 4
}

shared.creep =
{
  recede_tiles_per_call = 500
}

-- ============================================
-- Производство юнитов (очередь в бараке/алтаре)
-- ============================================
shared.production =
{
  max_queue = 20,

  recruit_interval_seconds =
  {
    biter     = {small = 5,  medium = 10, big = 15, behemoth = 20},
    spitter   = {small = 5,  medium = 10, big = 15, behemoth = 20},
    pentapod  = {wriggler = 5, strafer = 30, stomper = 60},
    destroyer = {small = 60, medium = 120, big = 300},
  },

  upgrade_interval_seconds =
  {
    biter     = {small = 25, medium = 25, big = 15, behemoth = 0},
    spitter   = {small = 25, medium = 25, big = 15, behemoth = 0},
    pentapod  = {wriggler = 75, strafer = 90, stomper = 0},
    destroyer = {small = 120, medium = 300, big = 0},
  },
}

-- ============================================
-- Демонтаж зданий улья
-- ============================================
shared.demolish =
{
  pct = 0.5,
  costs =
  {
    ["hm-hive-node"]           = 100,
    ["hm-hive-lab"]            = 150,
    ["hm-chemical-hive"]       = 150,
    ["hm-hive-barracks"]       = 500,
    ["hm-mutation-altar"]      = 1000,
    ["hm-toxic-growth"]        = 750,
    ["hm-pollution-generator"] = 0,
    ["biter-spawner"]          = 500,
    ["spitter-spawner"]        = 500,
    ["small-worm-turret"]      = 200,
    ["medium-worm-turret"]     = 350,
    ["big-worm-turret"]        = 600,
    ["behemoth-worm-turret"]   = 1000,
  },
}

shared.creature_roles =
{
  attract = "attract",
  store = "store",
  consume = "consume"
}

function shared.creature_item_name(unit_name)
  return shared.creature_item_prefix .. unit_name
end

function shared.feature_enabled(name)
  if not settings then return false end
  if settings.startup and settings.startup[name] then
    return settings.startup[name].value == true
  end
  if settings.global and settings.global[name] then
    return settings.global[name].value == true
  end
  return false
end

function shared.creature_unit_name(item_name)
  if type(item_name) ~= "string" then return nil end
  if item_name:sub(1, #shared.creature_item_prefix) ~= shared.creature_item_prefix then return nil end
  return item_name:sub(#shared.creature_item_prefix + 1)
end

function shared.is_creep_tile(tile_name)
  return tile_name == shared.creep_tile
end

function shared.setting_int(name, default_value)
  if not (settings and settings.global and settings.global[name]) then
    return default_value
  end
  local v = settings.global[name].value
  if type(v) ~= "number" then return default_value end
  return v
end

-- ============================================
-- ДОБАВЛЕНО ИЗ UNIT CONTROL
-- ============================================
shared.hotkeys =
{
  suicide = "suicide",
  suicide_all = "suicide-all",
  stop = "stop",
  queue_stop = "queue-stop",
  hold_position = "hold-position",
  queue_hold_position = "queue-hold-position",
  select_all_units = "select-all-units",
  select_all_deployers = "select-all-deployers",
}

shared.unit_tools =
{
  unit_selection_tool = "select-units",
  deployer_selection_tool = "select-deployers",
  unit_move_tool = "move-to-position",
  unit_patrol_tool = "add-patrol-waypoint",
  unit_move_sound = "unit-move-sound",
  unit_attack_move_tool = "attack-move-to-position",
  unit_attack_tool = "attack-targets",
  unit_force_attack_tool = "force-attack-targets",
  unit_follow_tool = "follow-target",
  select_units_shortcut = "select-units-shortcut",
  select_deployers_shortcut = "select-deployers-shortcut",
}

-- ============================================
-- ЮНИТЫ УЛЬЯ
-- ============================================
shared.unit_tiers      = {"small", "medium", "big", "behemoth"}
shared.pentapod_tiers  = {"wriggler", "strafer", "stomper"}
shared.destroyer_tiers = {"small", "medium", "big"}

shared.units = {
  biter = {
    small    = {name = "hm-small-biter",    cost = 10,  pack = 5, upgrade_to = "hm-medium-biter",   upgrade_cost = 50,  upgrade_consume = 5, upgrade_create = 5},
    medium   = {name = "hm-medium-biter",   cost = 30,  pack = 5, upgrade_to = "hm-big-biter",      upgrade_cost = 100, upgrade_consume = 5, upgrade_create = 5},
    big      = {name = "hm-big-biter",      cost = 80,  pack = 3, upgrade_to = "hm-behemoth-biter", upgrade_cost = 200, upgrade_consume = 3, upgrade_create = 3},
    behemoth = {name = "hm-behemoth-biter", cost = 200, pack = 3, upgrade_to = nil,                 upgrade_cost = 0},
  },
  spitter = {
    small    = {name = "hm-small-spitter",    cost = 15,  pack = 5, upgrade_to = "hm-medium-spitter",   upgrade_cost = 75,  upgrade_consume = 5, upgrade_create = 5},
    medium   = {name = "hm-medium-spitter",   cost = 45,  pack = 5, upgrade_to = "hm-big-spitter",      upgrade_cost = 150, upgrade_consume = 5, upgrade_create = 5},
    big      = {name = "hm-big-spitter",      cost = 120, pack = 3, upgrade_to = "hm-behemoth-spitter", upgrade_cost = 300, upgrade_consume = 3, upgrade_create = 3},
    behemoth = {name = "hm-behemoth-spitter", cost = 300, pack = 3, upgrade_to = nil,                   upgrade_cost = 0},
  },
  pentapod = {
    wriggler = {
      name = "hm-wriggler", cost = 25, pack = 5,
      upgrade_to = "hm-strafer", upgrade_cost = 75,
      upgrade_consume = 5, upgrade_create = 1,
    },
    strafer = {
      name = "hm-strafer", cost = 60, pack = 1,
      upgrade_to = "hm-stomper", upgrade_cost = 150,
      upgrade_consume = 3, upgrade_create = 1,
    },
    stomper = {
      name = "hm-stomper", cost = 150, pack = 1,
      upgrade_to = nil, upgrade_cost = 0,
    },
  },
}

-- Destroyer — три тира управляемого червя, отдельная категория.
shared.units.destroyer = {
  small = {
    name = "hm-destroyer-small", cost = 500, pack = 1,
    upgrade_to = "hm-destroyer-medium", upgrade_cost = 1500,
    upgrade_consume = 1, upgrade_create = 1,
  },
  medium = {
    name = "hm-destroyer-medium", cost = 1500, pack = 1,
    upgrade_to = "hm-destroyer-big", upgrade_cost = 3000,
    upgrade_consume = 1, upgrade_create = 1,
  },
  big = {
    name = "hm-destroyer-big", cost = 4000, pack = 1,
    upgrade_to = nil, upgrade_cost = 0,
  },
}

return shared
