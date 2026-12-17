-- Чит-меню для разработки. Открывается F8.

local shared = require("shared")
local Find = require("script.find")

local M = {}

local GUI_NAME = "hm-cheats-menu"

local function is_enabled()
  if not settings or not settings.startup then return false end
  local s = settings.startup["hm-enable-cheats"]
  return s and s.value == true
end

local function find_chest()
  for _, surface in pairs(game.surfaces) do
    local chests = Find.by_name(surface, shared.entities.hive_storage)
    if chests and chests[1] then return chests[1] end
  end
  return nil
end

local function add_item(item_name, count)
  local chest = find_chest()
  if not chest then return 0 end
  local inv = chest.get_inventory(defines.inventory.chest)
  if not inv then return 0 end
  local added = 0
  pcall(function()
    added = inv.insert{name = item_name, count = count}
  end)
  return added or 0
end

local function get_hive_techs()
  local force = game.forces[shared.force_name]
  if not force then return {} end
  local list = {}
  for name, tech in pairs(force.technologies) do
    if name:sub(1, 3) == "hm-" or name:sub(1, 4) == "his-" then
      list[#list + 1] = {name = name, tech = tech}
    end
  end
  table.sort(list, function(a, b) return a.name < b.name end)
  return list
end

local function clean_pollution_area(surface, center, radius_tiles, per_chunk_amount)
  if not (surface and surface.valid and center) then return 0 end
  local cx = math.floor(center.x / 32)
  local cy = math.floor(center.y / 32)
  local rc = math.ceil(radius_tiles / 32)
  local total_removed = 0

  for dx = -rc, rc do
    for dy = -rc, rc do
      local pos = { x = (cx + dx) * 32 + 16, y = (cy + dy) * 32 + 16 }
      local ok, current = pcall(function() return surface.get_pollution(pos) end)
      if ok and current and current > 0 then
        local to_remove = math.min(current, per_chunk_amount)
        if to_remove > 0 then
          pcall(function() surface.pollute(pos, -to_remove) end)
          total_removed = total_removed + to_remove
        end
      end
    end
  end

  return total_removed
end

local function populate_tech_list(player, scroll)
  scroll.clear()
  local techs = get_hive_techs()
  for _, entry in ipairs(techs) do
    local row = scroll.add{type = "flow", direction = "horizontal"}
    row.style.vertical_align = "center"

    local status = entry.tech.researched and "[+]" or "[ ]"
    local label = row.add{
      type = "label",
      name = "hmc-label-" .. entry.name,
      caption = {"", status, " ", {"technology-name." .. entry.name}}
    }
    label.style.minimal_width = 260

    local btn = row.add{
      type = "button",
      name = "hmc-tech-toggle-" .. entry.name,
      caption = entry.tech.researched and {"gui.hm-cheat-tech-close"}
                                  or {"gui.hm-cheat-tech-open"}
    }
    btn.style.width = 90
  end
end

local function build_menu(player)
  local old = player.gui.screen[GUI_NAME]
  if old and old.valid then old.destroy() end

  local frame = player.gui.screen.add{
    type = "frame",
    name = GUI_NAME,
    caption = {"gui.hm-cheat-caption"},
    direction = "vertical"
  }
  frame.force_auto_center()
  frame.style.minimal_width = 440

  local pool_label = frame.add{type = "label", name = "hmc-pool", caption = "..."}
  pool_label.style.font = "default-bold"

  frame.add{type = "line"}

  frame.add{type = "label", caption = {"gui.hm-cheat-add-pollution"}}
  local pol_row = frame.add{type = "flow", direction = "horizontal"}
  for _, amount in ipairs({1000, 10000, 100000}) do
    pol_row.add{type = "button", name = "hmc-add-pollution-" .. amount,
                caption = "+" .. amount}
  end

  frame.add{type = "label", caption = {"gui.hm-cheat-add-science"}}
  local sci_row = frame.add{type = "flow", direction = "horizontal"}
  for _, amount in ipairs({100, 1000, 10000}) do
    sci_row.add{type = "button", name = "hmc-add-science-" .. amount,
                caption = "+" .. amount}
  end

  frame.add{type = "line"}

  frame.add{type = "label", caption = {"gui.hm-cheat-planet-pollution"}}
  local pol_pl_row = frame.add{type = "flow", direction = "horizontal"}
  for _, amount in ipairs({1000, 10000, 100000}) do
    pol_pl_row.add{type = "button", name = "hmc-planet-pollute-" .. amount,
                   caption = "+" .. amount}
  end
  local pol_minus_row = frame.add{type = "flow", direction = "horizontal"}
  for _, amount in ipairs({1000, 10000, 100000}) do
    pol_minus_row.add{type = "button", name = "hmc-planet-clean-" .. amount,
                      caption = "-" .. amount}
  end

  frame.add{type = "label", caption = {"gui.hm-cheat-time"}}
  local time_row = frame.add{type = "flow", direction = "horizontal"}
  time_row.add{type = "button", name = "hmc-time-dawn",  caption = {"gui.hm-cheat-time-dawn"}}
  time_row.add{type = "button", name = "hmc-time-day",   caption = {"gui.hm-cheat-time-day"}}
  time_row.add{type = "button", name = "hmc-time-dusk",  caption = {"gui.hm-cheat-time-dusk"}}
  time_row.add{type = "button", name = "hmc-time-night", caption = {"gui.hm-cheat-time-night"}}

  frame.add{type = "line"}

  frame.add{type = "label", caption = {"gui.hm-cheat-techs"}}
  local tech_row = frame.add{type = "flow", direction = "horizontal"}
  tech_row.add{type = "button", name = "hmc-tech-unlock-all", caption = {"gui.hm-cheat-techs-unlock"}}
  tech_row.add{type = "button", name = "hmc-tech-lock-all",   caption = {"gui.hm-cheat-techs-lock"}}
  tech_row.add{type = "button", name = "hmc-tech-refresh",    caption = {"gui.hm-cheat-techs-refresh"}}

  local scroll = frame.add{
    type = "scroll-pane",
    name = "hmc-tech-scroll",
    direction = "vertical",
    horizontal_scroll_policy = "never"
  }
  scroll.style.maximal_height = 260
  scroll.style.minimal_width = 420

  populate_tech_list(player, scroll)

  frame.add{type = "line"}

  frame.add{type = "label", caption = {"gui.hm-cheat-spawn"}}
  local spawn_row = frame.add{type = "flow", direction = "horizontal"}
  spawn_row.add{type = "button", name = "hmc-spawn-biters",    caption = {"gui.hm-cheat-spawn-biters"}}
  spawn_row.add{type = "button", name = "hmc-spawn-spitters",  caption = {"gui.hm-cheat-spawn-spitters"}}
  spawn_row.add{type = "button", name = "hmc-spawn-pentapods", caption = {"gui.hm-cheat-spawn-pentapods"}}

  frame.add{type = "line"}

  frame.add{type = "button", name = "hmc-close", caption = {"gui.hm-cheat-close"}}

  return frame
end

function M.toggle_menu(player_index)
  if not is_enabled() then return end
  local player = game.get_player(player_index)
  if not (player and player.valid) then return end
  if player.force.name ~= shared.force_name then return end

  local existing = player.gui.screen[GUI_NAME]
  if existing and existing.valid then
    existing.destroy()
  else
    build_menu(player)
  end
end

function M.refresh()
  if not is_enabled() then return end
  for _, player in pairs(game.connected_players) do
    local frame = player.gui.screen[GUI_NAME]
    if frame and frame.valid then
      local pool = 0
      pcall(function()
        pool = remote.call("hive_reboot", "total_pollution") or 0
      end)
      local lbl = frame["hmc-pool"]
      if lbl and lbl.valid then
        lbl.caption = {"", {"gui.hm-cheat-pool"}, tostring(pool)}
      end
    end
  end
end

function M.on_gui_click(event)
  if not is_enabled() then return false end
  local element = event.element
  if not (element and element.valid) then return false end
  local name = element.name
  if not name or name:sub(1, 4) ~= "hmc-" then return false end

  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return false end

  if name == "hmc-close" then
    local frame = player.gui.screen[GUI_NAME]
    if frame and frame.valid then frame.destroy() end
    return true
  end

  local pollution = name:match("^hmc%-add%-pollution%-(%d+)$")
  if pollution then
    local n = tonumber(pollution)
    if n then
      local added = add_item(shared.items.pollution, n)
      player.print({"gui.hm-cheat-print-added-pollution", tostring(added)})
    end
    return true
  end

  local science = name:match("^hmc%-add%-science%-(%d+)$")
  if science then
    local n = tonumber(science)
    if n then
      local added = add_item(shared.items.pollution_science_pack, n)
      player.print({"gui.hm-cheat-print-added-science", tostring(added)})
    end
    return true
  end

  local planet_pol = name:match("^hmc%-planet%-pollute%-(%d+)$")
  if planet_pol then
    local n = tonumber(planet_pol)
    if n then
      player.surface.pollute(player.position, n)
      player.print({"gui.hm-cheat-print-planet-pollute",
                    tostring(n), player.surface.name})
    end
    return true
  end

  local planet_clean = name:match("^hmc%-planet%-clean%-(%d+)$")
  if planet_clean then
    local n = tonumber(planet_clean)
    if n then
      local radius
      if n <= 1000 then radius = 100
      elseif n <= 10000 then radius = 300
      else radius = 1000 end
      local removed = clean_pollution_area(player.surface, player.position, radius, n)
      player.print({"gui.hm-cheat-print-planet-clean",
                    tostring(math.floor(removed)),
                    tostring(radius),
                    player.surface.name})
    end
    return true
  end

  if name == "hmc-time-dawn" then
    player.surface.daytime = 0.25
    player.print({"gui.hm-cheat-print-time", {"gui.hm-cheat-time-dawn"}})
    return true
  end
  if name == "hmc-time-day" then
    player.surface.daytime = 0.0
    player.print({"gui.hm-cheat-print-time", {"gui.hm-cheat-time-day"}})
    return true
  end
  if name == "hmc-time-dusk" then
    player.surface.daytime = 0.75
    player.print({"gui.hm-cheat-print-time", {"gui.hm-cheat-time-dusk"}})
    return true
  end
  if name == "hmc-time-night" then
    player.surface.daytime = 0.5
    player.print({"gui.hm-cheat-print-time", {"gui.hm-cheat-time-night"}})
    return true
  end

  if name == "hmc-tech-unlock-all" then
    local force = game.forces[shared.force_name]
    if force then
      for _, t in pairs(force.technologies) do
        if t.name:sub(1, 3) == "hm-" or t.name:sub(1, 4) == "his-" then t.researched = true end
      end
      player.print({"gui.hm-cheat-print-unlocked"})
      local scroll = player.gui.screen[GUI_NAME] and player.gui.screen[GUI_NAME]["hmc-tech-scroll"]
      if scroll and scroll.valid then populate_tech_list(player, scroll) end
    end
    return true
  end

  if name == "hmc-tech-lock-all" then
    local force = game.forces[shared.force_name]
    if force then
      for _, t in pairs(force.technologies) do
        if t.name:sub(1, 3) == "hm-" then t.researched = false end
      end
      player.print({"gui.hm-cheat-print-locked"})
      local scroll = player.gui.screen[GUI_NAME] and player.gui.screen[GUI_NAME]["hmc-tech-scroll"]
      if scroll and scroll.valid then populate_tech_list(player, scroll) end
    end
    return true
  end

  if name == "hmc-tech-refresh" then
    local scroll = player.gui.screen[GUI_NAME] and player.gui.screen[GUI_NAME]["hmc-tech-scroll"]
    if scroll and scroll.valid then populate_tech_list(player, scroll) end
    return true
  end

  local tech_name = name:match("^hmc%-tech%-toggle%-(.+)$")
  if tech_name then
    local force = game.forces[shared.force_name]
    if force then
      local tech = force.technologies[tech_name]
      if tech then
        tech.researched = not tech.researched
        local scroll = player.gui.screen[GUI_NAME] and player.gui.screen[GUI_NAME]["hmc-tech-scroll"]
        if scroll and scroll.valid then populate_tech_list(player, scroll) end
      end
    end
    return true
  end

  if name == "hmc-spawn-biters" or name == "hmc-spawn-spitters" or name == "hmc-spawn-pentapods" then
    local units
    if name == "hmc-spawn-biters" then
      units = {"hm-small-biter", "hm-medium-biter", "hm-big-biter"}
    elseif name == "hmc-spawn-spitters" then
      units = {"hm-small-spitter", "hm-medium-spitter", "hm-big-spitter"}
    else
      units = {"hm-wriggler", "hm-strafer", "hm-stomper"}
    end
    local surface = player.surface
    local p = player.position
    local spawned = 0
    for _, unit_name in ipairs(units) do
      if prototypes.entity[unit_name] then
        for _ = 1, 4 do
          local angle = math.random() * math.pi * 2
          local dist  = 5 + math.random() * 5
          local pos = {x = p.x + math.cos(angle) * dist, y = p.y + math.sin(angle) * dist}
          local ok, u = pcall(function()
            return surface.create_entity{name = unit_name, position = pos, force = player.force, raise_built = false}
          end)
          if ok and u and u.valid then
            spawned = spawned + 1
            pcall(function()
              remote.call("unit_control", "register_unit", u)
            end)
          end
        end
      end
    end
    player.print({"gui.hm-cheat-print-spawned", tostring(spawned)})
    return true
  end

  return false
end

return M
