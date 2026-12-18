-- The window of a Hatchery (and of an Extractor, which shows the Hatchery it
-- feeds): how many drones gather what, and buttons to grow or move them.

local shared  = require("shared")
local Economy = require("script.economy")
local Hive    = require("script.hive")
local Cost    = require("script.cost")

local M = {}

local GUI_NAME = "hm-hatchery-gui"
local BUTTONS =
{
  ["hm-drone-buy-minerals"] = {buy = "minerals"},
  ["hm-drone-buy-gas"]      = {buy = "gas"},
  ["hm-drone-to-gas"]       = {move = "gas"},
  ["hm-drone-to-minerals"]  = {move = "minerals"},
}

local function refs()
  storage.hm_hatchery_gui = storage.hm_hatchery_gui or {}
  return storage.hm_hatchery_gui
end

-- The finished Hatchery closest to `entity`, within gathering range.
local function nearest_hatchery(entity)
  local best, best_d
  local range2 = shared.economy.field_range * shared.economy.field_range
  for _, hive in pairs(Hive.all()) do
    if hive.valid and hive.surface == entity.surface and Economy.hatchery_info(hive) then
      local dx, dy = hive.position.x - entity.position.x, hive.position.y - entity.position.y
      local d = dx * dx + dy * dy
      if d <= range2 and (not best_d or d < best_d) then best, best_d = hive, d end
    end
  end
  return best
end

local function refresh(frame, hive)
  local body = frame["hm-hatchery-body"]
  if not (body and body.valid) then return end
  local info = hive and hive.valid and Economy.hatchery_info(hive)
  local status = body["hm-hatchery-status"]
  if not info then
    status.caption = {"gui.hm-hatchery-none", tostring(shared.economy.field_range)}
    body["hm-hatchery-minerals"].caption = ""
    body["hm-hatchery-gas"].caption = ""
    return
  end
  if not info.has_ore then
    status.caption = {"gui.hm-hatchery-no-ore", tostring(shared.economy.field_range)}
  elseif info.mineral_drones >= info.mineral_cap then
    status.caption = {"gui.hm-hatchery-saturated"}
  else
    status.caption = {"gui.hm-hatchery-gathering"}
  end
  body["hm-hatchery-minerals"].caption = {"gui.hm-hatchery-minerals",
    tostring(info.mineral_drones), tostring(info.mineral_cap),
    tostring(math.min(info.mineral_drones, info.mineral_cap) * (info.has_ore and shared.economy.minerals_per_drone_per_minute or 0))}
  body["hm-hatchery-gas"].caption = {"gui.hm-hatchery-gas",
    tostring(info.gas_drones), tostring(info.gas_slots),
    tostring(info.gas_drones * shared.economy.gas_per_drone_per_minute)}
end

function M.close(player)
  local frame = player.gui.screen[GUI_NAME]
  if frame and frame.valid then frame.destroy() end
  refs()[player.index] = nil
end

-- `entity` is a Hatchery or an Extractor.
function M.build(player, entity)
  if not (player and player.valid and entity and entity.valid) then return end
  M.close(player)

  local is_extractor = entity.name == shared.entities.extractor
  local hive = is_extractor and nearest_hatchery(entity) or entity
  refs()[player.index] = {entity = entity, hive = hive}

  local frame = player.gui.screen.add{
    type = "frame", name = GUI_NAME, direction = "vertical",
    caption = {"entity-name." .. entity.name},
  }
  frame.force_auto_center()
  frame.style.minimal_width = 360

  local body = frame.add{type = "flow", name = "hm-hatchery-body", direction = "vertical"}
  body.style.vertical_spacing = 4
  local status = body.add{type = "label", name = "hm-hatchery-status", caption = ""}
  status.style.single_line = false
  status.style.maximal_width = 340
  body.add{type = "label", name = "hm-hatchery-minerals", caption = ""}.style.font = "default-bold"
  body.add{type = "label", name = "hm-hatchery-gas", caption = ""}.style.font = "default-bold"

  body.add{type = "line"}
  local price = Cost.format(shared.economy.drone_cost)
  local function button(name, caption)
    local b = body.add{type = "button", name = name, caption = caption}
    b.style.minimal_width = 340
    b.style.horizontal_align = "left"
  end
  button("hm-drone-buy-minerals", {"gui.hm-drone-buy-minerals", price})
  button("hm-drone-buy-gas",      {"gui.hm-drone-buy-gas", price})
  button("hm-drone-to-gas",       {"gui.hm-drone-to-gas"})
  button("hm-drone-to-minerals",  {"gui.hm-drone-to-minerals"})

  local row = body.add{type = "flow", direction = "horizontal"}
  row.style.top_margin = 8
  if is_extractor then
    local price_back = shared.demolish.costs[entity.name] or shared.price(0)
    local pct = shared.demolish.pct or 0.5
    row.add{type = "button", name = "hm-extractor-demolish",
            caption = {"gui.hm-demolish-button", Cost.format(shared.price(math.floor(price_back.minerals * pct), math.floor(price_back.gas * pct)))}}
  end
  row.add{type = "button", name = "hm-hatchery-close", caption = {"gui.hm-close-button-simple"}}

  refresh(frame, hive)
  -- Lets E or Escape close the window.
  player.opened = frame
end

function M.tick()
  local r = refs()
  for _, player in pairs(game.connected_players) do
    local frame = player.gui.screen[GUI_NAME]
    if frame and frame.valid then
      local ref = r[player.index]
      if not (ref and ref.entity and ref.entity.valid) then
        M.close(player)
      else
        refresh(frame, ref.hive)
      end
    end
  end
end

function M.on_gui_click(event)
  local element = event.element
  if not (element and element.valid) then return false end
  local name = element.name
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return false end

  if name == "hm-hatchery-close" then M.close(player); return true end
  if name == "hm-extractor-demolish" then
    local ref = refs()[player.index]
    local target = ref and ref.entity
    if target and target.valid and target.name == shared.entities.extractor then
      local refund = Cost.refund(shared.demolish.costs[target.name], shared.demolish.pct or 0.5)
      target.destroy({raise_destroy = true})
      player.print({"gui.hm-msg-demolished", {"entity-name." .. shared.entities.extractor}, Cost.format(refund)})
    end
    M.close(player)
    return true
  end
  local action = BUTTONS[name]
  if not action then return false end

  local ref = refs()[player.index]
  local hive = ref and ref.hive
  if not (hive and hive.valid) then
    player.print({"message.hm-drone-hatchery-not-ready"})
    return true
  end

  local ok, why, short
  if action.buy then ok, why, short = Economy.buy_drone(hive, action.buy)
  else ok, why = Economy.reassign(hive, action.move) end
  if not ok and why then
    if short then player.print({why, tostring(short.have), tostring(short.need)})
    else player.print({why}) end
  end
  local frame = player.gui.screen[GUI_NAME]
  if frame and frame.valid then refresh(frame, hive) end
  return true
end

function M.on_gui_closed(event)
  local element = event.element
  if not (element and element.valid and element.name == GUI_NAME) then return end
  local player = game.get_player(event.player_index)
  if player and player.valid then M.close(player) end
end

return M
