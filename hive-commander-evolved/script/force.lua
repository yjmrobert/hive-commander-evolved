-- Hive force, permission group, and recipe/tech enable matrix.

local shared = require("shared")
local State  = require("script.state")

local M = {}

-- Рецепты, всегда доступные силе hivemind (не зависят от технологий)
local function build_always_enabled()
  local list = {}
  local s = State.get()
  if s and s.pheromones_unlocked then
    list[#list + 1] = shared.recipes.pheromones_on
  end
  if shared.feature_enabled("hm-debug-vent") then
    list[#list + 1] = shared.recipes.pollution_generator
  end
  list[#list + 1] = "hm-chemical-conversion"
  list[#list + 1] = "hm-chemical-pause"
  return list
end

function M.get_hive()
  local force = game.forces[shared.force_name]
  if force then return force end
  force = game.create_force(shared.force_name)
  local enemy = game.forces.enemy
  force.set_cease_fire(enemy, true)
  force.set_friend(enemy, true)
  enemy.set_cease_fire(force, true)
  enemy.set_friend(force, true)
  if game.forces.spectator then
    force.set_cease_fire(game.forces.spectator, true)
    force.set_friend(game.forces.spectator, true)
    game.forces.spectator.set_cease_fire(force, true)
    game.forces.spectator.set_friend(force, true)
  end
  return force
end

function M.get_enemy()
  return game.forces.enemy
end

function M.read_evolution(surface)
  local enemy = game.forces.enemy
  if not (enemy and surface) then return 0 end
  local ok, value = pcall(enemy.get_evolution_factor, surface)
  if ok and type(value) == "number" then return value end
  return 0
end

function M.get_permission_group()
  local group = game.permissions.get_group(shared.permission_group)
  if not group then
    group = game.permissions.create_group(shared.permission_group)
  end
  group.set_allows_action(defines.input_action.begin_mining, false)
  group.set_allows_action(defines.input_action.begin_mining_terrain, false)
  group.set_allows_action(defines.input_action.drop_item, true)
  group.set_allows_action(defines.input_action.fast_entity_transfer, true)
  group.set_allows_action(defines.input_action.inventory_transfer, true)
  group.set_allows_action(defines.input_action.stack_transfer, true)
  group.set_allows_action(defines.input_action.cursor_transfer, true)
  return group
end

function M.get_permission_group_unlocked()
  local group = game.permissions.get_group(shared.permission_group_unlocked)
  if not group then
    group = game.permissions.create_group(shared.permission_group_unlocked)
  end
  group.set_allows_action(defines.input_action.begin_mining, true)
  group.set_allows_action(defines.input_action.begin_mining_terrain, true)
  group.set_allows_action(defines.input_action.drop_item, true)
  group.set_allows_action(defines.input_action.fast_entity_transfer, true)
  group.set_allows_action(defines.input_action.inventory_transfer, true)
  group.set_allows_action(defines.input_action.stack_transfer, true)
  group.set_allows_action(defines.input_action.cursor_transfer, true)
  return group
end

local function is_hive_tech(name)
  return name:sub(1, 3) == "hm-"
end

function M.configure(force)
  if not (force and force.valid) then return end
  for _, recipe in pairs(force.recipes)      do recipe.enabled = false end
  for _, tech   in pairs(force.technologies) do
    tech.enabled = is_hive_tech(tech.name)
  end

  for _, name in pairs(build_always_enabled()) do
    if force.recipes[name] then force.recipes[name].enabled = true end
  end

  local function on_tech(tech_name, recipe_names)
    local tech = force.technologies[tech_name]
    if tech and tech.researched then
      for _, rname in pairs(recipe_names) do
        if force.recipes[rname] then force.recipes[rname].enabled = true end
      end
    end
  end
  on_tech(shared.technologies.hive_spawners,
          {shared.recipes.hive_node, shared.recipes.hive_spawner, shared.recipes.hive_spitter_spawner, shared.recipes.promote_node})
  on_tech(shared.technologies.hive_labs,
          {shared.recipes.hive_lab, shared.recipes.chemical_hive})
  for _, tier in pairs(shared.worm_tiers) do
    on_tech(shared.worm[tier].tech, {shared.worm[tier].recipe})
  end

  -- Бараки, Алтарь, Нарост и Разрушители — отдельные технологии.
  on_tech("hm-hive-barracks",  {"hm-hive-barracks"})
  on_tech("hm-mutation-altar", {"hm-mutation-altar"})
  on_tech("hm-toxic-growth",   {"hm-toxic-growth"})
  on_tech("hm-destroyer", {
    "hm-destroyer-small",
    "hm-destroyer-medium",
    "hm-destroyer-big",
  })
end

return M
