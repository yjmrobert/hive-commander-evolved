local shared = require("shared")

-- Technology icons are borrowed from the game's own technologies and
-- entities, read from data.raw so paths and sizes always match the game.
local function game_tech(name)
  local t = data.raw["technology"][name]
  if not t then error("hive-commander-evolved: technology icon source missing: " .. name) end
  if t.icons then return {icons = table.deepcopy(t.icons)} end
  return {icon = t.icon, icon_size = t.icon_size or 256}
end

local function entity_icon(category, name)
  local e = data.raw[category] and data.raw[category][name]
  if not e then error("hive-commander-evolved: entity icon source missing: " .. name) end
  if e.icons then return {icons = table.deepcopy(e.icons)} end
  return {icon = e.icon, icon_size = e.icon_size or 64}
end

local function with_icon(tech, source)
  tech.icon, tech.icon_size, tech.icons = source.icon, source.icon_size, source.icons
  return tech
end

local ICONS =
{
  hive_labs        = game_tech("biolab"),
  hive_spawners    = game_tech("captivity"),
  hive_supremacy   = game_tech("overgrowth-soil"),
  attraction_reach = game_tech("radar"),
  spawning_pool    = game_tech("biochamber"),
  mutation_altar   = game_tech("yumako"),
  spore_bloom      = entity_icon("tree", "sunnycomb"),
  unit_fury        = game_tech("military"),
  unit_legs        = game_tech("exoskeleton-equipment"),
  unit_regen       = game_tech("health"),
  unit_saliva      = game_tech("sulfur-processing"),
}

local function make_tech(name, icon_source, order, prerequisites, effects)
  return with_icon(
  {
    type = "technology",
    name = name,
    localised_name = {"technology-name." .. name},
    localised_description = {"technology-description." .. name},
    order = order,
    prerequisites = prerequisites or {},
    effects = effects or {},
    enabled = false,
    unit =
    {
      count = 50,
      time = 15,
      ingredients = {{shared.items.pollution_science_pack, 1}}
    }
  }, icon_source)
end

local function unlock(recipe_name)
  return {type = "unlock-recipe", recipe = recipe_name}
end

local techs =
{
  make_tech(
    shared.technologies.hive_labs,
    ICONS.hive_labs,
    "z[hive]-a[labs]",
    {},
    {
      unlock(shared.recipes.hive_lab),
      unlock(shared.recipes.chemical_hive)
    }
  ),

  make_tech(
    shared.technologies.hive_spawners,
    ICONS.hive_spawners,
    "z[hive]-b[spawners]",
    {shared.technologies.hive_labs},
    {
      unlock(shared.recipes.hive_node),
      unlock(shared.recipes.hive_spawner),
      unlock(shared.recipes.hive_spitter_spawner),
      unlock(shared.recipes.promote_node)
    }
  )
}

local worm_tech_icons = {}
for _, tier in pairs(shared.worm_tiers) do
  worm_tech_icons[tier] = entity_icon("turret", tier .. "-worm-turret")
end

local prev_tier_tech = shared.technologies.hive_spawners
for tier_index, tier in pairs(shared.worm_tiers) do
  local w = shared.worm[tier]
  techs[#techs + 1] = make_tech(
    w.tech,
    worm_tech_icons[tier],
    ("z[hive]-c[worm-%d-%s]"):format(tier_index, tier),
    {prev_tier_tech},
    {unlock(w.recipe)}
  )
  prev_tier_tech = w.tech
end

-- Hive Supremacy
techs[#techs + 1] =
{
  type = "technology",
  name = shared.technologies.hive_supremacy,
  localised_name = {"technology-name." .. shared.technologies.hive_supremacy},
  localised_description = {"technology-description." .. shared.technologies.hive_supremacy},
  icon = ICONS.hive_supremacy.icon,
  icon_size = ICONS.hive_supremacy.icon_size,
  icons = ICONS.hive_supremacy.icons,
  order = "z[hive]-d[supremacy]",
  prerequisites = {shared.technologies.hive_labs},
  effects = {{ type = "nothing", effect_description = {"effect-description." .. shared.technologies.hive_supremacy} }},
  enabled = false,
  unit = { count = shared.supremacy.research_packs, time = 30, ingredients = {{shared.items.pollution_science_pack, 1}} }
}

-- Attraction Reach
techs[#techs + 1] =
{
  type = "technology",
  name = shared.technologies.attraction_reach,
  localised_name = {"technology-name." .. shared.technologies.attraction_reach},
  localised_description = {"technology-description." .. shared.technologies.attraction_reach},
  icon = ICONS.attraction_reach.icon,
  icon_size = ICONS.attraction_reach.icon_size,
  icons = ICONS.attraction_reach.icons,
  order = "z[hive]-g[attraction-reach]",
  max_level = "infinite",
  prerequisites = {shared.technologies.hive_labs},
  effects = {{ type = "nothing", effect_description = {"effect-description." .. shared.technologies.attraction_reach} }},
  enabled = false,
  unit = { count_formula = "2^(L-1)*100", time = 30, ingredients = {{shared.items.pollution_science_pack, 1}} }
}

-- Бараки улья
techs[#techs + 1] =
{
  type = "technology",
  name = "hm-hive-barracks",
  localised_name = {"technology-name.hm-hive-barracks"},
  localised_description = {"technology-description.hm-hive-barracks"},
  icon = ICONS.spawning_pool.icon,
  icon_size = ICONS.spawning_pool.icon_size,
  icons = ICONS.spawning_pool.icons,
  order = "z[hive]-h[barracks]",
  prerequisites = {"hm-hive-labs"},
  effects = {unlock("hm-hive-barracks")},
  enabled = false,
  unit = {count = 100, time = 30, ingredients = {{shared.items.pollution_science_pack, 1}}}
}

-- Алтарь мутации
techs[#techs + 1] =
{
  type = "technology",
  name = "hm-mutation-altar",
  localised_name = {"technology-name.hm-mutation-altar"},
  localised_description = {"technology-description.hm-mutation-altar"},
  icon = ICONS.mutation_altar.icon,
  icon_size = ICONS.mutation_altar.icon_size,
  icons = ICONS.mutation_altar.icons,
  order = "z[hive]-i[altar]",
  prerequisites = {"hm-hive-barracks"},
  effects = {unlock("hm-mutation-altar")},
  enabled = false,
  unit = {count = 200, time = 30, ingredients = {{shared.items.pollution_science_pack, 1}}}
}

-- Токсичный нарост
techs[#techs + 1] =
{
  type = "technology",
  name = "hm-toxic-growth",
  localised_name = {"technology-name.hm-toxic-growth"},
  localised_description = {"technology-description.hm-toxic-growth"},
  icon = ICONS.spore_bloom.icon,
  icon_size = ICONS.spore_bloom.icon_size,
  icons = ICONS.spore_bloom.icons,
  order = "z[hive]-j[toxic-growth]",
  prerequisites = {"hm-hive-labs"},
  effects = {unlock("hm-toxic-growth")},
  enabled = false,
  unit = {count = 300, time = 30, ingredients = {{shared.items.pollution_science_pack, 1}}}
}

-- Технология: Разрушитель улья (открывает и найм, и призыв)
techs[#techs + 1] =
{
  type = "technology",
  name = "hm-destroyer",
  localised_name = {"technology-name.hm-destroyer"},
  localised_description = {"technology-description.hm-destroyer"},
  icons = {
    {
      icon = "__space-age__/graphics/icons/small-demolisher.png",
      icon_size = 64,
      scale = 4.0, -- Увеличиваем прямоугольную иконку до размера 256x256
    }
  },
  order = "z[hive]-k[destroyer]",
  prerequisites = {"hm-mutation-altar"},
  effects = {
    unlock("hm-destroyer-small"),
    unlock("hm-destroyer-medium"),
    unlock("hm-destroyer-big"),
    {type = "nothing", effect_description = {"effect-description.hm-destroyer-summon"}}
  },
  enabled = false,
  unit = {count = 1000, time = 60, ingredients = {{shared.items.pollution_science_pack, 1}}}
}

-- Ярость роя
techs[#techs + 1] =
{
  type = "technology",
  name = shared.technologies.unit_fury,
  localised_name = {"technology-name.hm-unit-fury"},
  localised_description = {"technology-description.hm-unit-fury"},
  icon = ICONS.unit_fury.icon,
  icon_size = ICONS.unit_fury.icon_size,
  icons = ICONS.unit_fury.icons,
  order = "z[hive]-j[fury]",
  max_level = "infinite",
  prerequisites = {"hm-mutation-altar"},
  effects =
  {
    {type = "ammo-damage", ammo_category = "melee",      modifier = 0.05},
    {type = "ammo-damage", ammo_category = "biological", modifier = 0.05},
  },
  enabled = false,
  unit = {count_formula = "2^(L-1)*100", time = 30, ingredients = {{shared.items.pollution_science_pack, 1}}}
}

-- Быстрые лапы
techs[#techs + 1] =
{
  type = "technology",
  name = shared.technologies.unit_legs,
  localised_name = {"technology-name.hm-unit-legs"},
  localised_description = {"technology-description.hm-unit-legs"},
  icon = ICONS.unit_legs.icon,
  icon_size = ICONS.unit_legs.icon_size,
  icons = ICONS.unit_legs.icons,
  order = "z[hive]-k[legs]",
  max_level = "infinite",
  prerequisites = {"hm-mutation-altar"},
  effects = {{type = "nothing", effect_description = {"effect-description.hm-unit-legs"}}},
  enabled = false,
  unit = {count_formula = "2^(L-1)*100", time = 30, ingredients = {{shared.items.pollution_science_pack, 1}}}
}

-- Регенерация
techs[#techs + 1] =
{
  type = "technology",
  name = shared.technologies.unit_regen,
  localised_name = {"technology-name.hm-unit-regen"},
  localised_description = {"technology-description.hm-unit-regen"},
  icon = ICONS.unit_regen.icon,
  icon_size = ICONS.unit_regen.icon_size,
  icons = ICONS.unit_regen.icons,
  order = "z[hive]-l[regen]",
  max_level = "infinite",
  prerequisites = {"hm-mutation-altar"},
  effects = {{type = "nothing", effect_description = {"effect-description.hm-unit-regen"}}},
  enabled = false,
  unit = {count_formula = "2^(L-1)*100", time = 30, ingredients = {{shared.items.pollution_science_pack, 1}}}
}

-- Едкая слюна
techs[#techs + 1] =
{
  type = "technology",
  name = shared.technologies.unit_saliva,
  localised_name = {"technology-name.hm-unit-saliva"},
  localised_description = {"technology-description.hm-unit-saliva"},
  icon = ICONS.unit_saliva.icon,
  icon_size = ICONS.unit_saliva.icon_size,
  icons = ICONS.unit_saliva.icons,
  order = "z[hive]-m[saliva]",
  max_level = "infinite",
  prerequisites = {"hm-mutation-altar"},
  effects = {{type = "nothing", effect_description = {"effect-description.hm-unit-saliva"}}},
  enabled = false,
  unit = {count_formula = "2^(L-1)*100", time = 30, ingredients = {{shared.items.pollution_science_pack, 1}}}
}

data:extend(techs)
