local shared = require("shared")

local subgroup_pheromones = "production-machine"
local subgroup_other = "intermediate-product"

local function recipe(name, results)
  return {
    type = "recipe", name = name,
    localised_name = {"recipe-name." .. name},
    subgroup = subgroup_other, enabled = false, energy_required = 0.5,
    ingredients = {}, results = results
  }
end

local recipes = {
  recipe(shared.recipes.hive, {{type = "item", name = shared.items.hive, amount = 1}}),
  recipe(shared.recipes.hive_node, {{type = "item", name = shared.items.hive_node, amount = 1}}),
  recipe(shared.recipes.hive_lab, {{type = "item", name = shared.items.hive_lab, amount = 1}}),
  recipe(shared.recipes.hive_spawner, {{type = "item", name = shared.items.hive_spawner, amount = 1}}),
  recipe(shared.recipes.hive_spitter_spawner, {{type = "item", name = shared.items.hive_spitter_spawner, amount = 1}}),
  recipe(shared.recipes.pollution_generator, {{type = "item", name = shared.items.pollution_generator, amount = 1}}),
  recipe(shared.recipes.chemical_hive, {{type = "item", name = shared.items.chemical_hive, amount = 1}}),
  { type = "recipe", name = shared.recipes.promote_node, localised_name = {"recipe-name." .. shared.recipes.promote_node}, subgroup = subgroup_pheromones, enabled = false, energy_required = 0.5, ingredients = {}, results = {{type = "item", name = shared.items.promote_node, amount = 1}} },
  { type = "recipe", name = shared.recipes.pheromones_on, localised_name = {"recipe-name." .. shared.recipes.pheromones_on}, subgroup = subgroup_pheromones, enabled = false, energy_required = 0.5, ingredients = {}, results = {{type = "item", name = shared.items.pheromones, amount = 1}} },
}

for _, tier in pairs(shared.worm_tiers) do
  local w = shared.worm[tier]
  recipes[#recipes + 1] = recipe(w.recipe, {{type = "item", name = w.item, amount = 1}})
end

-- СКРЫТЫЙ РЕЦЕПТ: переработка загрязнения в колбы
recipes[#recipes + 1] =
{
  type = "recipe",
  name = "hm-chemical-conversion",
  categories = {"chemistry"},
  energy_required = 5,
  ingredients = {{type = "item", name = shared.items.pollution, amount = 5}},
  results = {{type = "item", name = shared.items.pollution_science_pack, amount = 1}},
  enabled = true,
  hidden = true,
  subgroup = subgroup_other,
  order = "z[hive]-chem-conv"
}

-- ФИКТИВНЫЙ РЕЦЕПТ-ПАУЗА
recipes[#recipes + 1] =
{
  type = "recipe",
  name = "hm-chemical-pause",
  categories = {"chemistry"},
  energy_required = 999999,
  ingredients = {},
  results = {},
  enabled = true,
  hidden = true,
  localised_name = {"recipe-name.hm-chemical-pause"},
  icon = data.raw.item["iron-plate"].icon,
  icon_size = data.raw.item["iron-plate"].icon_size,
  subgroup = subgroup_other,
  order = "z[hive]-chem-pause"
}

recipes[#recipes + 1] = {
  type = "recipe", name = "hm-hive-barracks",
  localised_name = {"recipe-name.hm-hive-barracks"},
  subgroup = subgroup_other, enabled = false, energy_required = 0.5,
  ingredients = {}, results = {{type = "item", name = "hm-hive-barracks", amount = 1}}
}
recipes[#recipes + 1] = {
  type = "recipe", name = "hm-mutation-altar",
  localised_name = {"recipe-name.hm-mutation-altar"},
  subgroup = subgroup_other, enabled = false, energy_required = 0.5,
  ingredients = {}, results = {{type = "item", name = "hm-mutation-altar", amount = 1}}
}
recipes[#recipes + 1] = {
  type = "recipe", name = "hm-toxic-growth",
  localised_name = {"recipe-name.hm-toxic-growth"},
  subgroup = subgroup_other, enabled = false, energy_required = 0.5,
  ingredients = {}, results = {{type = "item", name = "hm-toxic-growth", amount = 1}}
}

for _, tier in ipairs({"small", "medium", "big"}) do
  recipes[#recipes + 1] = {
    type = "recipe",
    name = "hm-destroyer-" .. tier,
    localised_name = {"recipe-name.hm-destroyer-" .. tier},
    subgroup = subgroup_other,
    enabled = false,
    energy_required = 0.5,
    ingredients = {},
    results = {{type = "item", name = "hm-destroyer-" .. tier, amount = 1}},
  }
end

data:extend(recipes)
