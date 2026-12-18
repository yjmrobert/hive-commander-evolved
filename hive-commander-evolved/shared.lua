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
  extractor = "hm-extractor",
  drone = "hm-drone",
  hive_barracks  = "hm-hive-barracks",
  mutation_altar = "hm-mutation-altar",
  toxic_growth   = "hm-toxic-growth",
}

shared.items =
{
  hive = "hm-hive",
  hive_node = "hm-hive-node",
  hive_lab = "hm-hive-lab",
  pheromones = "hm-pheromones",
  minerals = "hm-minerals",
  gas = "hm-gas",
  pollution_science_pack = "hm-pollution-science-pack",
  pollution_generator = "hm-pollution-generator",
  promote_node = "hm-promote-node",
  extractor = "hm-extractor",
  hive_barracks  = "hm-hive-barracks",
  mutation_altar = "hm-mutation-altar",
  toxic_growth   = "hm-toxic-growth",
}

shared.recipes =
{
  hive = "hm-hive",
  hive_node = "hm-hive-node",
  hive_lab = "hm-hive-lab",
  pheromones_on = "hm-pheromones-on",
  pollution_generator = "hm-pollution-generator",
  promote_node = "hm-promote-node",
  extractor = "hm-extractor",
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

-- Every price is a pair: minerals, then gas.
local function price(minerals, gas) return {minerals = minerals or 0, gas = gas or 0} end
shared.price = price

shared.build_costs =
{
  [shared.entities.hive_node]  = price(100),
  [shared.entities.hive_lab]   = price(150),
  [shared.entities.extractor]  = price(75),
  ["hm-hive-barracks"]         = price(300),
  ["hm-mutation-altar"]        = price(400, 200),
  ["hm-toxic-growth"]          = price(300, 150),
}

local worm_costs = {small = price(150), medium = price(250, 50), big = price(400, 150), behemoth = price(600, 300)}
for _, tier in pairs(shared.worm_tiers) do
  shared.build_costs[shared.worm[tier].ghost] = worm_costs[tier]
end

shared.ghost_items = {}
for _, tier in pairs(shared.worm_tiers) do
  shared.ghost_items[shared.worm[tier].ghost] = shared.worm[tier].item
end

-- Hive In Space: Споро-Ракета.
shared.build_costs["his-spore-rocket"] = price(5000)
shared.ghost_items["his-spore-rocket"] = "his-spore-rocket"

-- ============================================
-- Economy: minerals and gas, gathered by drones
-- ============================================
shared.economy =
{
  starting_minerals        = 400,
  starting_drones          = 4,     -- free, with a player's first Hatchery
  drone_cost               = price(50),
  drones_per_hatchery      = 16,    -- mineral drones that still add income
  drones_per_extractor     = 3,
  minerals_per_drone_per_minute = 45,
  gas_per_drone_per_minute      = 40,
  field_range              = 40,    -- tiles from a Hatchery to ore and Extractors
  gas_per_science_pack     = 2,
  bloom_evolution_per_minute = 0.0006,
}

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
shared.fallback_build_cost = price(100)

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

shared.promotion =
{
  cost          = price(600),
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
    ["hm-hive-node"]           = shared.build_costs["hm-hive-node"],
    ["hm-hive-lab"]            = shared.build_costs["hm-hive-lab"],
    ["hm-extractor"]           = shared.build_costs["hm-extractor"],
    ["hm-hive-barracks"]       = shared.build_costs["hm-hive-barracks"],
    ["hm-mutation-altar"]      = shared.build_costs["hm-mutation-altar"],
    ["hm-toxic-growth"]        = shared.build_costs["hm-toxic-growth"],
    ["hm-pollution-generator"] = price(0),
    ["small-worm-turret"]      = worm_costs.small,
    ["medium-worm-turret"]     = worm_costs.medium,
    ["big-worm-turret"]        = worm_costs.big,
    ["behemoth-worm-turret"]   = worm_costs.behemoth,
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

-- cost and upgrade_cost are minerals; gas and upgrade_gas are gas. All per unit.
shared.units = {
  biter = {
    small    = {name = "hm-small-biter",    cost = 10,  gas = 0,  pack = 5, upgrade_to = "hm-medium-biter",   upgrade_cost = 30,  upgrade_gas = 10, upgrade_consume = 5, upgrade_create = 5},
    medium   = {name = "hm-medium-biter",   cost = 30,  gas = 0,  pack = 5, upgrade_to = "hm-big-biter",      upgrade_cost = 60,  upgrade_gas = 30, upgrade_consume = 5, upgrade_create = 5},
    big      = {name = "hm-big-biter",      cost = 80,  gas = 20, pack = 3, upgrade_to = "hm-behemoth-biter", upgrade_cost = 120, upgrade_gas = 80, upgrade_consume = 3, upgrade_create = 3},
    behemoth = {name = "hm-behemoth-biter", cost = 200, gas = 80, pack = 3, upgrade_to = nil,                 upgrade_cost = 0},
  },
  spitter = {
    small    = {name = "hm-small-spitter",    cost = 15,  gas = 5,   pack = 5, upgrade_to = "hm-medium-spitter",   upgrade_cost = 40,  upgrade_gas = 20,  upgrade_consume = 5, upgrade_create = 5},
    medium   = {name = "hm-medium-spitter",   cost = 45,  gas = 15,  pack = 5, upgrade_to = "hm-big-spitter",      upgrade_cost = 80,  upgrade_gas = 50,  upgrade_consume = 5, upgrade_create = 5},
    big      = {name = "hm-big-spitter",      cost = 120, gas = 50,  pack = 3, upgrade_to = "hm-behemoth-spitter", upgrade_cost = 160, upgrade_gas = 120, upgrade_consume = 3, upgrade_create = 3},
    behemoth = {name = "hm-behemoth-spitter", cost = 300, gas = 120, pack = 3, upgrade_to = nil,                   upgrade_cost = 0},
  },
  pentapod = {
    wriggler = {
      name = "hm-wriggler", cost = 25, gas = 0, pack = 5,
      upgrade_to = "hm-strafer", upgrade_cost = 50, upgrade_gas = 40,
      upgrade_consume = 5, upgrade_create = 1,
    },
    strafer = {
      name = "hm-strafer", cost = 60, gas = 40, pack = 1,
      upgrade_to = "hm-stomper", upgrade_cost = 100, upgrade_gas = 100,
      upgrade_consume = 3, upgrade_create = 1,
    },
    stomper = {
      name = "hm-stomper", cost = 150, gas = 100, pack = 1,
      upgrade_to = nil, upgrade_cost = 0,
    },
  },
}

-- Destroyer — три тира управляемого червя, отдельная категория.
shared.units.destroyer = {
  small = {
    name = "hm-destroyer-small", cost = 500, gas = 250, pack = 1,
    upgrade_to = "hm-destroyer-medium", upgrade_cost = 1000, upgrade_gas = 500,
    upgrade_consume = 1, upgrade_create = 1,
  },
  medium = {
    name = "hm-destroyer-medium", cost = 1500, gas = 750, pack = 1,
    upgrade_to = "hm-destroyer-big", upgrade_cost = 2000, upgrade_gas = 1000,
    upgrade_consume = 1, upgrade_create = 1,
  },
  big = {
    name = "hm-destroyer-big", cost = 4000, gas = 2000, pack = 1,
    upgrade_to = nil, upgrade_cost = 0,
  },
}

return shared
