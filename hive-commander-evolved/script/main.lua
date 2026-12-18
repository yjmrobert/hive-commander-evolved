local shared    = require("shared")
names = shared

local State     = require("script.state")
local Force     = require("script.force")
local Director  = require("script.director")
local Hive      = require("script.hive")
local Network   = require("script.network")
local Creatures = require("script.creatures")
local Build     = require("script.build")
local Death     = require("script.death")
local Creep     = require("script.creep")
local Lab       = require("script.lab")
local Labels    = require("script.labels")
local Workers   = require("script.workers")
local Supremacy = require("script.supremacy")
local Debug     = require("script.debug")
local Telemetry = require("script.telemetry")
local Scan      = require("script.scan")
local Pheromone = require("script.pheromone")
local Vent      = require("script.vent")
local Anchor    = require("script.anchor")
local Promote   = require("script.promote")
local Reconcile = require("script.reconcile")
local Guidance  = require("script.guidance")
local Cost      = require("script.cost")

local UControl = require("script.unit_control")
local UDeployment = require("script.unit_deployment")
local UnitUpgrades = require("script.unit_upgrades")
local Fog = require("script.fog_of_war")
local ProductionQueue = require("script.production_queue")
local Demolish = require("script.demolish")
local Economy = require("script.economy")
local HatcheryGUI = require("script.hatchery_gui")
local Cheats = require("script.cheats")
local BonusesPanel = require("script.bonuses_panel")
local SurfaceActivity = require("script.surface_activity")
local Rally = require("script.rally")
local ToxicGrowth = require("script.toxic_growth")
local ToxicGrowthGUI = require("script.toxic_growth_gui")
local DestroyerTail = require("script.destroyer_tail")
local SummonDemolisher = require("script.summon_demolisher")
local Find = require("script.find")
local OrbitalDrop = require("script.orbital_drop")

local function auto_research_lab()
  local force = Force.get_hive()
  if not force then return end
  local tech = force.technologies[shared.technologies.hive_labs]
  if not tech or tech.researched then return end
  local has_live_hive = false
  for _, hive in pairs(Hive.all()) do
    if hive and hive.valid then
      local record = Hive.get_storage(hive)
      if record and not Anchor.is_building(record) then has_live_hive = true; break end
    end
  end
  if has_live_hive then
    Anchor.unlock_basics(force)
  end
end

local function auto_track_missing_nodes()
  local s = State.get()
  for _, surface in pairs(game.surfaces) do
    if SurfaceActivity.is_active(surface) then
      local nodes = Find.by_name(surface, shared.entities.hive_node, shared.force_name)
      for _, node in pairs(nodes) do
        if node and node.valid and node.unit_number and not s.hive_nodes[node.unit_number] then
          Hive.track_node(node)
        end
      end
      local labs = Find.by_name(surface, shared.entities.hive_lab, shared.force_name)
      for _, lab in pairs(labs) do
        if lab and lab.valid and lab.unit_number and not s.hive_labs[lab.unit_number] then
          Hive.track_lab(lab)
        end
      end
    end
  end
end

local function auto_create_storage_chest()
  for _, hive in pairs(Hive.all()) do
    if hive and hive.valid and SurfaceActivity.is_active(hive.surface) then
      local record = Hive.get_storage(hive)
      if record and not Anchor.is_building(record) then
        if not Hive.get_chest(hive) then
          Network.ensure_chest_at_primary(hive)
        end
      end
    end
  end
end

local function ensure_pause_frame(player, opened)
  local s = State.get()
  local is_paused = s.hm_paused and s.hm_paused[opened.unit_number] or false
  local frame = player.gui.relative["hm-pause-gui"]
  if frame and frame.valid then
    local btn = frame["hm-toggle-pause"]
    if btn and btn.valid then
      pcall(function() btn.caption = {is_paused and "gui.hm-resume-btn" or "gui.hm-pause-btn"} end)
    end
    return
  end

  local ok, new_frame = pcall(function()
    return player.gui.relative.add({
      type = "frame",
      name = "hm-pause-gui",
      caption = {"gui.hm-pause-caption"},
      anchor = {gui = defines.relative_gui_type.lab_gui, position = defines.relative_gui_position.right}
    })
  end)

  if ok and new_frame and new_frame.valid then
    local btn = new_frame.add({
      type = "button",
      name = "hm-toggle-pause",
      caption = is_paused and {"gui.hm-resume-btn"} or {"gui.hm-pause-btn"}
    })
    btn.tags = {entity = opened.unit_number}
  end
end

local function on_tick(event)
  SurfaceActivity.check_now()

  Telemetry.measure("restore_mined", Director.restore_mined_entities)
  Director.process_pending_gui_opens()
  local tick = event.tick
  Fog.tick()
  Telemetry.measure("economy", Economy.tick, tick)
  OrbitalDrop.tick(tick)

  if tick % 15 == 0 then
    for _, player in pairs(game.connected_players) do
      local opened = player.opened
      if opened and opened.object_name == "LuaEntity" and opened.valid and opened.name == shared.entities.hive_lab then
        ensure_pause_frame(player, opened)
      else
        local frame = player.gui.relative["hm-pause-gui"]
        if frame and frame.valid then frame.destroy() end
      end
    end
  end

  if tick % shared.intervals.supply    == 0 then Telemetry.measure("supply",    Lab.tick_supply)             end
  if tick % shared.intervals.workers   == 0 then Telemetry.measure("workers",   Workers.tick)                end
  if tick % 60                         == 0 then Telemetry.measure("anchor",    Anchor.tick)                 end
  if tick % 60                         == 0 then auto_research_lab() end
  if tick % 60                         == 0 then auto_track_missing_nodes() end
  if tick % 60                         == 0 then auto_create_storage_chest() end
  if tick % 60                         == 0 then Telemetry.measure("toxic_growth", ToxicGrowth.tick) end
  if tick % shared.intervals.creep     == 0 then
    Telemetry.measure("creep",        Creep.tick)
    Telemetry.measure("creep.recede", Creep.recede_tick)
  end

  if tick % 30 == 0 then Telemetry.measure("labels", Labels.tick) end
  if tick % 30 == 0 then Telemetry.measure("pheromone.unlock", Pheromone.check_unlock) end

  if tick % shared.intervals.loadout   == 0 then Telemetry.measure("loadout",   Director.refill_all_loadouts) end
  if tick % shared.intervals.supremacy == 0 then Telemetry.measure("supremacy", Supremacy.tick)              end
  if tick % shared.intervals.scan      == 0 then Telemetry.measure("pheromone", Pheromone.tick)              end
  if tick % shared.intervals.reconcile == 0 then Telemetry.measure("reconcile", Reconcile.tick)              end
  Telemetry.measure("debug", Debug.tick)

  if tick % shared.intervals.scan == 0 then
    Telemetry.flush_recruit(tick)
    Telemetry.flush_perf(tick)
  end

  if UControl.events[defines.events.on_tick] then UControl.events[defines.events.on_tick](event) end
  if UDeployment.events[defines.events.on_tick] then UDeployment.events[defines.events.on_tick](event) end

  Telemetry.measure("summon", SummonDemolisher.tick)
  Telemetry.measure("production_queue", ProductionQueue.tick)
  Telemetry.measure("demolish", Demolish.tick)

  if tick % 30 == 0 then Rally.tick() end
  if tick % 4 == 0 then DestroyerTail.tick() DestroyerTail.break_terrain() end
  SummonDemolisher.tick()
  if tick % 30 == 0 then
    Cheats.refresh()
    BonusesPanel.refresh()
  end
  
  if tick % 60 == 0 then Telemetry.measure("toxic_growth", ToxicGrowth.tick) end
  if tick % 6 == 0 then ToxicGrowthGUI.tick() end
  if tick % 30 == 0 then HatcheryGUI.tick() end

  local spawns = State.get().pending_spawns
  if spawns then
    for i = #spawns, 1, -1 do
      if game.tick >= spawns[i].tick then
        local sp = spawns[i]
        if sp.surface and sp.surface.valid then
          local pos = sp.surface.find_non_colliding_position(sp.unit_name, sp.position, 3, 0.5)
          if pos then
            local unit = sp.surface.create_entity{
              name = sp.unit_name, position = pos, force = sp.force
            }
            if unit and unit.valid then
              pcall(function()
                remote.call("unit_control", "register_unit", unit)
              end)
              if sp.building then Rally.send_to_rally(unit, sp.building) end
            end
          end
        end
        table.remove(spawns, i)
      end
    end
  end
end

script.on_init(function()
  State.get()
  Force.configure(Force.get_hive())
  Force.get_permission_group()
  Force.get_permission_group_unlocked()
  Director.update_all_hive_buttons()
  Pheromone.reset()
  Fog.on_init()
  Labels.cleanup_legacy_labels()
  Hive.invalidate_cache()
  Hive.invalidate_labs_cache()
  Network.invalidate_cache()
  UControl.on_init()
  UDeployment.on_init()
  SurfaceActivity.recompute()
  DestroyerTail.on_init()
  SummonDemolisher.on_init()
end)

script.on_configuration_changed(function()
  local s = State.get()

  -- Migration 1.5.0: remove the Pheromone Vent from old saves.
  if prototypes.entity["hm-pheromone-vent"] then
    for _, surface in pairs(game.surfaces) do
      local vents = surface.find_entities_filtered{name = "hm-pheromone-vent"}
      for _, vent in pairs(vents) do
        if vent and vent.valid then
          vent.destroy({raise_destroy = false})
        end
      end
    end
  end
  s.pheromone_vents = {}

  Force.configure(Force.get_hive())
  Force.get_permission_group()
  Force.get_permission_group_unlocked()
  Anchor.reconcile_permission_groups()
  Director.update_all_hive_buttons()
  Hive.invalidate_cache()
  Hive.invalidate_labs_cache()
  Network.invalidate_cache()
  UControl.on_configuration_changed()
  UDeployment.on_configuration_changed()
  DestroyerTail.on_configuration_changed()
  SummonDemolisher.on_configuration_changed()
  for player_index in pairs(s.joined_players) do
    local player = game.get_player(player_index)
    if player and player.valid and player.controller_type ~= defines.controllers.god then
      player.set_controller({type = defines.controllers.god})
    end
  end
  for _, hive in pairs(Hive.all()) do Network.ensure_chest_at_primary(hive) end
  for _, force in pairs(game.forces) do
    if force.name ~= shared.force_name then
      local recipe = force.recipes[shared.recipes.pollution_generator]
      if recipe then recipe.enabled = false end
    end
  end
  Pheromone.reset()
  Fog.on_init()
  Labels.cleanup_legacy_labels()
  SurfaceActivity.recompute()
end)

script.on_load(function()
  UControl.on_load()
  UDeployment.on_load()
end)

remote.add_interface("hive_reboot", {
  register_creature_role   = Creatures.register_role,
  unregister_creature_role = Creatures.unregister_role,
  join_hive = function(player_index)
    local player = game.get_player(player_index)
    if player then Director.join(player) end
  end,
  consume_pollution = function(surface, position, amount)
    local ok, reason, info = Cost.consume(surface, position, amount, 0)
    return ok, reason, info
  end,
  total_pollution = function()
    return Cost.total_pollution and Cost.total_pollution() or 0
  end,
  is_hive_player = function(player_index)
    local player = game.get_player(player_index)
    return Director.is_player(player) and true or false
  end,
  is_hive_force = function(force_name)
    return force_name == shared.force_name
  end,
  get_pollution_income = function()
    return Economy.totals().minerals_per_minute
  end,
  get_world_pollution = function()
    return 0
  end,
  get_resources = function()
    return Economy.totals()
  end,
  register_hive = function(player_index, entity)
    if not (entity and entity.valid) then return false end
    Hive.track(player_index or 0, entity)
    return true
  end,
  unregister_hive = function(unit_number)
    if type(unit_number) ~= "number" then return false end
    Hive.untrack({unit_number = unit_number})
    return true
  end,
})

commands.add_command("hm-help", "Print Hive Mind Reworked help. Usage: /hm-help", Guidance.command_hm_help)

local e = defines.events
local function timed(category, handler) return function(ev) Telemetry.measure(category, handler, ev) end end

script.on_event(e.on_tick, on_tick)
script.on_event(e.on_player_created,      timed("on_player_created",   Director.on_player_created))
script.on_event(e.on_player_respawned,    timed("on_player_respawned", Director.on_player_respawned))
script.on_event("hm-summon-demolisher", SummonDemolisher.on_hotkey)

local function on_gui_click_dispatch(event)
  if OrbitalDrop.on_gui_click(event) then return end
  if Cheats.on_gui_click(event) then return end
  if BonusesPanel.on_gui_click(event) then return end
  if SummonDemolisher.on_gui_click(event) then return end
  if HatcheryGUI.on_gui_click(event) then return end
  Director.on_gui_click(event)
  UControl.events[defines.events.on_gui_click](event)
end
script.on_event(e.on_gui_click,           timed("on_gui_click",        on_gui_click_dispatch))
script.on_event(e.on_gui_opened,          timed("on_gui_opened",       Director.on_gui_opened))

local function on_gui_closed_dispatch(event)
  Director.on_gui_closed(event)
  ToxicGrowthGUI.on_gui_closed(event)
  HatcheryGUI.on_gui_closed(event)
  if UControl.events[defines.events.on_gui_closed] then
    UControl.events[defines.events.on_gui_closed](event)
  end
end
script.on_event(e.on_gui_closed, timed("on_gui_closed", on_gui_closed_dispatch))

-- Unit control listens to this event too. Its handler used to replace the Director's,
-- so a Hatchery mined while rooting left its storage behind and its item was lost.
local function on_player_mined_entity_dispatch(event)
  Director.on_player_mined_entity(event)
  local h = UControl.events[defines.events.on_player_mined_entity]
  if h then h(event) end
end
script.on_event(e.on_player_mined_entity, timed("on_player_mined_entity", on_player_mined_entity_dispatch))
script.on_event(e.on_player_mined_item,   timed("on_player_mined_item",   Director.on_player_mined_item))

local function clear_forbidden(event, inventory_id)
  Director.clear_forbidden_inventory(game.get_player(event.player_index), inventory_id)
end
script.on_event(e.on_player_gun_inventory_changed, timed("on_gun_inv",   function(ev) clear_forbidden(ev, defines.inventory.character_guns)  end))
script.on_event(e.on_player_ammo_inventory_changed, timed("on_ammo_inv",  function(ev) clear_forbidden(ev, defines.inventory.character_ammo)  end))
script.on_event(e.on_player_armor_inventory_changed, timed("on_armor_inv", function(ev) clear_forbidden(ev, defines.inventory.character_armor) end))

local function on_crafted_dispatch(event)
  Pheromone.on_crafted(event)
  Promote.on_crafted(event)
end
script.on_event(e.on_player_crafted_item, timed("on_crafted", on_crafted_dispatch))

local function on_built_dispatch(event)
  OrbitalDrop.on_built(event)
  if not (event.entity and event.entity.valid) then return end
  Build.on_built(event)
  Promote.on_built(event)
  if UDeployment.events[defines.events.on_built_entity] then UDeployment.events[defines.events.on_built_entity](event) end
end
script.on_event(e.on_built_entity,     timed("on_built",           on_built_dispatch))
script.on_event(e.script_raised_built, timed("on_script_built",    on_built_dispatch))
script.on_event(e.on_research_finished, timed("on_research_finished", Guidance.on_research_finished))

local function on_removed(event)
  Workers.on_worker_died(event.entity)
  Fog.on_entity_died(event)
  Rally.on_entity_removed(event.entity)
  Death.on_removed(event)
  if UControl.events[defines.events.on_entity_died] then UControl.events[defines.events.on_entity_died](event) end
  if UControl.events[defines.events.on_robot_mined_entity] then UControl.events[defines.events.on_robot_mined_entity](event) end
  if UControl.events[defines.events.script_raised_destroy] then UControl.events[defines.events.script_raised_destroy](event) end
end
script.on_event(e.on_entity_died,        timed("on_entity_died",      on_removed))
script.on_event(e.on_robot_mined_entity, timed("on_robot_mined",      on_removed))
script.on_event(e.script_raised_destroy, timed("on_script_destroy",   on_removed))

script.on_event("alt-right-click", function(event)
  Demolish.on_alt_right_click(event)
end)

script.on_event("hm-toggle-cheats", function(event)
  Cheats.toggle_menu(event.player_index)
end)

script.on_event("hm-toggle-bonuses", function(event)
  BonusesPanel.toggle(event.player_index)
end)

for event_name, handler in pairs(UControl.events) do
  if event_name ~= defines.events.on_tick and event_name ~= defines.events.on_gui_click
     and event_name ~= defines.events.on_gui_closed
     and event_name ~= defines.events.on_entity_died and event_name ~= defines.events.on_robot_mined_entity
     and event_name ~= defines.events.script_raised_destroy
     and event_name ~= defines.events.on_player_mined_entity
     and event_name ~= "right-click" then
    script.on_event(event_name, handler)
  end
end

script.on_event(e.on_lua_shortcut, timed("on_lua_shortcut", OrbitalDrop.on_shortcut))

script.on_event("right-click", function(event)
  if Rally.on_right_click(event) then return end
  local h = UControl.events["right-click"]
  if h then h(event) end
end)

for event_name, handler in pairs(UDeployment.events) do
  if event_name ~= defines.events.on_tick
     and event_name ~= defines.events.on_built_entity
     and event_name ~= defines.events.script_raised_built
     and event_name ~= defines.events.script_raised_revive
     and event_name ~= defines.events.on_entity_cloned
     and event_name ~= defines.events.on_robot_built_entity then
    script.on_event(event_name, handler)
  end
end
