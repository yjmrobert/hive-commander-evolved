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

  -- Phase 2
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

-- Hive In Space: Spore Rocket.
shared.build_costs["his-spore-rocket"] = price(5000)
shared.ghost_items["his-spore-rocket"] = "his-spore-rocket"

-- ============================================
-- Economy: minerals and gas, gathered by drones
-- ============================================
shared.economy =
{
  starting_minerals        = 400,
  starting_drones          = 4,     -- free, with a player's first Hatchery
  drone_cost               = price(75),
  drones_per_hatchery      = 16,    -- mineral drones that still add income
  drones_per_extractor     = 3,
  minerals_per_drone_per_minute = 30,
  gas_per_drone_per_minute      = 25,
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
-- Unit production (the queue in the Spawning Pool and Mutation Altar)
-- ============================================
shared.production =
{
  max_queue = 20,

  recruit_interval_seconds =
  {
    biter     = {small = 10, medium = 20, big = 30, behemoth = 45},
    spitter   = {small = 10, medium = 20, big = 30, behemoth = 45},
    pentapod  = {wriggler = 10, strafer = 45, stomper = 90},
    destroyer = {small = 120, medium = 240, big = 480},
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
-- Demolishing hive buildings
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
-- ADDED FROM UNIT CONTROL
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
-- HIVE UNITS
-- ============================================
shared.unit_tiers      = {"small", "medium", "big", "behemoth"}
shared.pentapod_tiers  = {"wriggler", "strafer", "stomper"}
shared.destroyer_tiers = {"small", "medium", "big"}

-- cost and upgrade_cost are minerals; gas and upgrade_gas are gas. All per unit.
-- `evolution` is the enemy evolution a unit needs before the hive can spawn it
-- or upgrade into it. Evolution follows the engineers' pollution and the
-- hive's Spore Blooms, so the swarm's strength keeps pace with the factory.
shared.units = {
  biter = {
    small    = {name = "hm-small-biter",    evolution = 0,    cost = 25,  gas = 0,   pack = 5, upgrade_to = "hm-medium-biter",   upgrade_cost = 40,  upgrade_gas = 10,  upgrade_consume = 5, upgrade_create = 5},
    medium   = {name = "hm-medium-biter",   evolution = 0.20, cost = 60,  gas = 10,  pack = 5, upgrade_to = "hm-big-biter",      upgrade_cost = 100, upgrade_gas = 40,  upgrade_consume = 5, upgrade_create = 5},
    big      = {name = "hm-big-biter",      evolution = 0.50, cost = 150, gas = 50,  pack = 3, upgrade_to = "hm-behemoth-biter", upgrade_cost = 250, upgrade_gas = 150, upgrade_consume = 3, upgrade_create = 3},
    behemoth = {name = "hm-behemoth-biter", evolution = 0.90, cost = 400, gas = 200, pack = 3, upgrade_to = nil,                 upgrade_cost = 0},
  },
  spitter = {
    small    = {name = "hm-small-spitter",    evolution = 0.10, cost = 30,  gas = 10,  pack = 5, upgrade_to = "hm-medium-spitter",   upgrade_cost = 50,  upgrade_gas = 20,  upgrade_consume = 5, upgrade_create = 5},
    medium   = {name = "hm-medium-spitter",   evolution = 0.25, cost = 80,  gas = 30,  pack = 5, upgrade_to = "hm-big-spitter",      upgrade_cost = 120, upgrade_gas = 60,  upgrade_consume = 5, upgrade_create = 5},
    big      = {name = "hm-big-spitter",      evolution = 0.50, cost = 200, gas = 80,  pack = 3, upgrade_to = "hm-behemoth-spitter", upgrade_cost = 300, upgrade_gas = 200, upgrade_consume = 3, upgrade_create = 3},
    behemoth = {name = "hm-behemoth-spitter", evolution = 0.90, cost = 500, gas = 250, pack = 3, upgrade_to = nil,                   upgrade_cost = 0},
  },
  pentapod = {
    wriggler = {
      name = "hm-wriggler", evolution = 0.15, cost = 40, gas = 0, pack = 5,
      upgrade_to = "hm-strafer", upgrade_cost = 100, upgrade_gas = 80,
      upgrade_consume = 5, upgrade_create = 1,
    },
    strafer = {
      name = "hm-strafer", evolution = 0.40, cost = 120, gas = 80, pack = 1,
      upgrade_to = "hm-stomper", upgrade_cost = 200, upgrade_gas = 200,
      upgrade_consume = 3, upgrade_create = 1,
    },
    stomper = {
      name = "hm-stomper", evolution = 0.70, cost = 300, gas = 200, pack = 1,
      upgrade_to = nil, upgrade_cost = 0,
    },
  },
}
shared.units.destroyer = {
  small = {
    name = "hm-destroyer-small", evolution = 0.50, cost = 800, gas = 400, pack = 1,
    upgrade_to = "hm-destroyer-medium", upgrade_cost = 1500, upgrade_gas = 750,
    upgrade_consume = 1, upgrade_create = 1,
  },
  medium = {
    name = "hm-destroyer-medium", evolution = 0.70, cost = 2000, gas = 1000, pack = 1,
    upgrade_to = "hm-destroyer-big", upgrade_cost = 3000, upgrade_gas = 1500,
    upgrade_consume = 1, upgrade_create = 1,
  },
  big = {
    name = "hm-destroyer-big", evolution = 0.90, cost = 5000, gas = 2500, pack = 1,
    upgrade_to = nil, upgrade_cost = 0,
  },
}

-- Evolution needed for a unit, by entity name.
shared.unit_evolution = {}
for _, tiers in pairs(shared.units) do
  for _, info in pairs(tiers) do shared.unit_evolution[info.name] = info.evolution or 0 end
end

-- ============================================
-- Orbital drop: the engineers' answer to the swarm
-- ============================================
shared.orbital_drop =
{
  item             = "hm-orbital-drop",
  marker           = "hm-orbital-drop-marker",
  shortcut         = "hm-orbital-drop",
  cooldown_setting = "hm-orbital-drop-cooldown",   -- minutes, per player
  turret           = "gun-turret",
  wall             = "stone-wall",
  magazines        = 25,                            -- per turret
  ammo             = {"uranium-rounds-magazine", "piercing-rounds-magazine", "firearm-magazine"},
  impact_damage    = 300,                           -- to hive things under the drop
}

return shared
