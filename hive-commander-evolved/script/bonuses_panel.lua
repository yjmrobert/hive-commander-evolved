-- Панель бонусов улья. Открывается F7.

local M = {}

local GUI_NAME = "hm-bonuses-panel"

local TECH = {
  fury    = "hm-unit-fury",
  legs    = "hm-unit-legs",
  regen   = "hm-unit-regen",
  saliva  = "hm-unit-saliva",
  reach   = "hm-attraction-reach",
  supremacy = "hm-hive-supremacy",
}

local HIVE_FORCE = "hivemind"

local function get_force()
  return game.forces[HIVE_FORCE]
end

local function completed_levels(force, tech_name)
  if not (force and tech_name) then return 0 end
  local tech = force.technologies[tech_name]
  if not tech then return 0 end
  if not tech.researched and (tech.level or 1) <= 1 then return 0 end
  local lvl = (tech.level or 1) - 1
  if lvl < 0 then lvl = 0 end
  return lvl
end

local function is_researched(force, tech_name)
  if not (force and tech_name) then return false end
  local tech = force.technologies[tech_name]
  return tech and tech.researched == true
end

local function collect_bonuses()
  local force = get_force()
  if not force then return {} end

  local b = {}

  local fury_lvl = completed_levels(force, TECH.fury)
  b[#b + 1] = {
    name = {"gui.hm-bonus-fury"},
    line = {"gui.hm-bonus-fury-line", tostring(fury_lvl * 5)},
    active = fury_lvl > 0,
  }

  local legs_lvl = completed_levels(force, TECH.legs)
  b[#b + 1] = {
    name = {"gui.hm-bonus-legs"},
    line = {"gui.hm-bonus-legs-line", tostring(legs_lvl * 10)},
    active = legs_lvl > 0,
  }

  local regen_lvl = completed_levels(force, TECH.regen)
  b[#b + 1] = {
    name = {"gui.hm-bonus-regen"},
    line = {"gui.hm-bonus-regen-line", tostring(regen_lvl)},
    active = regen_lvl > 0,
  }

  local saliva_lvl = completed_levels(force, TECH.saliva)
  b[#b + 1] = {
    name = {"gui.hm-bonus-saliva"},
    line = {"gui.hm-bonus-saliva-line", tostring(saliva_lvl * 2)},
    active = saliva_lvl > 0,
  }

  local reach_lvl = completed_levels(force, TECH.reach)
  b[#b + 1] = {
    name = {"gui.hm-bonus-reach"},
    line = {"gui.hm-bonus-reach-line", tostring(reach_lvl * 10)},
    active = reach_lvl > 0,
  }

  local sup = is_researched(force, TECH.supremacy)
  b[#b + 1] = {
    name = {"gui.hm-bonus-supremacy"},
    line = sup and {"gui.hm-bonus-supremacy-active"}
              or {"gui.hm-bonus-supremacy-off"},
    active = sup,
  }

  return b
end

local function build_panel(player)
  local old = player.gui.screen[GUI_NAME]
  if old and old.valid then old.destroy() end

  local frame = player.gui.screen.add{
    type = "frame",
    name = GUI_NAME,
    caption = {"gui.hm-bonus-caption"},
    direction = "vertical"
  }
  frame.force_auto_center()
  frame.style.minimal_width = 360

  local pool = 0
  pcall(function()
    pool = remote.call("hive_reboot", "total_pollution") or 0
  end)
  local pool_label = frame.add{
    type = "label",
    name = "hmb-pool",
    caption = {"", {"gui.hm-bonus-pool"}, tostring(pool)}
  }
  pool_label.style.font = "default-bold"

  frame.add{type = "line"}

  local header = frame.add{type = "label", name = "hmb-header", caption = {"gui.hm-bonus-header"}}
  header.style.font = "default-bold"

  local scroll = frame.add{
    type = "scroll-pane",
    name = "hmb-scroll",
    direction = "vertical",
    horizontal_scroll_policy = "never"
  }
  scroll.style.maximal_height = 350
  scroll.style.minimal_width = 340

  M.populate_bonuses(player, scroll)

  frame.add{type = "line"}

  local btn_row = frame.add{type = "flow", direction = "horizontal"}
  btn_row.add{type = "button", name = "hmb-refresh", caption = {"gui.hm-bonus-refresh"}}
  btn_row.add{type = "button", name = "hmb-close",   caption = {"gui.hm-bonus-close"}}

  return frame
end

function M.populate_bonuses(player, scroll)
  scroll.clear()
  local bonuses = collect_bonuses()

  if #bonuses == 0 then
    scroll.add{type = "label", caption = "—"}
    return
  end

  for _, entry in ipairs(bonuses) do
    local row = scroll.add{type = "flow", direction = "horizontal"}
    row.style.vertical_align = "center"

    local marker = entry.active and "[+]" or "[ ]"
    local marker_lbl = row.add{type = "label", caption = marker}
    marker_lbl.style.minimal_width = 28
    if entry.active then
      marker_lbl.style.font_color = {r = 0.5, g = 1.0, b = 0.5}
    else
      marker_lbl.style.font_color = {r = 0.6, g = 0.6, b = 0.6}
    end

    local name_lbl = row.add{type = "label", caption = entry.name}
    name_lbl.style.minimal_width = 150

    local line_lbl = row.add{type = "label", caption = entry.line}
    line_lbl.style.minimal_width = 180
    if entry.active then
      line_lbl.style.font_color = {r = 0.85, g = 1.0, b = 0.6}
    else
      line_lbl.style.font_color = {r = 0.55, g = 0.55, b = 0.55}
    end
  end
end

function M.toggle(player_index)
  local player = game.get_player(player_index)
  if not (player and player.valid) then return end
  if player.force.name ~= HIVE_FORCE then return end

  local existing = player.gui.screen[GUI_NAME]
  if existing and existing.valid then
    existing.destroy()
  else
    build_panel(player)
  end
end

function M.refresh()
  for _, player in pairs(game.connected_players) do
    local frame = player.gui.screen[GUI_NAME]
    if frame and frame.valid then
      local pool = 0
      pcall(function()
        pool = remote.call("hive_reboot", "total_pollution") or 0
      end)
      local lbl = frame["hmb-pool"]
      if lbl and lbl.valid then
        lbl.caption = {"", {"gui.hm-bonus-pool"}, tostring(pool)}
      end
    end
  end
end

function M.on_gui_click(event)
  local element = event.element
  if not (element and element.valid) then return false end
  local name = element.name
  if not name or name:sub(1, 4) ~= "hmb-" then return false end

  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return false end

  if name == "hmb-close" then
    local frame = player.gui.screen[GUI_NAME]
    if frame and frame.valid then frame.destroy() end
    return true
  end

  if name == "hmb-refresh" then
    local frame = player.gui.screen[GUI_NAME]
    if frame and frame.valid then
      local scroll = frame["hmb-scroll"]
      if scroll and scroll.valid then
        M.populate_bonuses(player, scroll)
      end
    end
    return true
  end

  return false
end

return M
