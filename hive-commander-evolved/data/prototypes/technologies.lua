local shared = require("shared")

local MOD_ICON_SIZE = 256
local ICON = "__hive-commander-evolved__/graphics/technology/"

local function make_tech(name, icon_path, order, prerequisites, effects, icon_size)
  return
  {
    type = "technology",
    name = name,
    localised_name = {"technology-name." .. name},
    localised_description = {"technology-description." .. name},
    icon = icon_path,
    icon_size = icon_size or MOD_ICON_SIZE,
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
  }
end

local function unlock(recipe_name)
  return {type = "unlock-recipe", recipe = recipe_name}
end

local techs =
{
  make_tech(
    shared.technologies.hive_labs,
    ICON .. "hm-hive-labs.png",
    "z[hive]-a[labs]",
    {},
    {
      unlock(shared.recipes.hive_lab),
      unlock(shared.recipes.chemical_hive)
    }
  ),

  make_tech(
    shared.technologies.hive_spawners,
    ICON .. "hm-hive-spawners.png",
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

local worm_tech_icons =
{
  small    = ICON .. "hm-worms-small.png",
  medium   = ICON .. "hm-worms-medium.png",
  big      = ICON .. "hm-worms-big.png",
  behemoth = ICON .. "hm-worms-behemoth.png",
}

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
  icon = ICON .. "hm-hive-supremacy.png",
  icon_size = MOD_ICON_SIZE,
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
  icon = ICON .. "hm-attraction-reach.png",
  icon_size = MOD_ICON_SIZE,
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
  icon = ICON .. "hm-hive-barracks.png",
  icon_size = MOD_ICON_SIZE,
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
  icon = ICON .. "hm-mutation-altar.png",
  icon_size = MOD_ICON_SIZE,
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
  icon = ICON .. "hm-toxic-growth.png",
  icon_size = MOD_ICON_SIZE,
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
  icon = ICON .. "hm-unit-fury.png",
  icon_size = MOD_ICON_SIZE,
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
  icon = ICON .. "hm-unit-legs.png",
  icon_size = MOD_ICON_SIZE,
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
  icon = ICON .. "hm-unit-regen.png",
  icon_size = MOD_ICON_SIZE,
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
  icon = ICON .. "hm-unit-saliva.png",
  icon_size = MOD_ICON_SIZE,
  order = "z[hive]-m[saliva]",
  max_level = "infinite",
  prerequisites = {"hm-mutation-altar"},
  effects = {{type = "nothing", effect_description = {"effect-description.hm-unit-saliva"}}},
  enabled = false,
  unit = {count_formula = "2^(L-1)*100", time = 30, ingredients = {{shared.items.pollution_science_pack, 1}}}
}

data:extend(techs)
