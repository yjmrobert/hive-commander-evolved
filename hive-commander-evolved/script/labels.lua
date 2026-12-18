-- The readout at the top of the screen: minerals, gas, drones and enemy evolution.
local shared  = require("shared")
local State   = require("script.state")
local Safe    = require("script.safe")
local Economy = require("script.economy")

local M = {}
local FLOW_NAME     = "hm-pollution-flow"
local MINERALS_NAME = "hm-minerals-readout"
local GAS_NAME      = "hm-gas-readout"
local DRONES_NAME   = "hm-drones-readout"
local EVO_LABEL     = "hm-evolution-readout"
local EVO_BAR       = "hm-evolution-bar"

-- Evolution gates in rising order, each with the units it unlocks.
local GATES = {}
do
  local by_gate = {}
  for name, evolution in pairs(shared.unit_evolution) do
    if evolution > 0 then
      by_gate[evolution] = by_gate[evolution] or {}
      table.insert(by_gate[evolution], name)
    end
  end
  for evolution, names in pairs(by_gate) do
    table.sort(names)
    GATES[#GATES + 1] = {evolution = evolution, names = names}
  end
  table.sort(GATES, function(a, b) return a.evolution < b.evolution end)
end

-- What the next gate unlocks, as text for the tooltip.
local function next_unlock(evolution)
  for _, gate in ipairs(GATES) do
    if evolution + 1e-9 < gate.evolution then
      local list = {""}
      for i, name in ipairs(gate.names) do
        if prototypes.entity[name] then
          if #list > 1 then list[#list + 1] = ", " end
          list[#list + 1] = {"entity-name." .. name}
        end
      end
      return {"gui.hm-evolution-next", string.format("%d", math.floor(gate.evolution * 100 + 0.5)), list}
    end
  end
  return {"gui.hm-evolution-all"}
end

local THRESHOLD_LOW = 50
local COLOR_HEALTHY = {r = 0.65, g = 1.00, b = 0.40, a = 1}
local COLOR_LOW     = {r = 1.00, g = 0.65, b = 0.20, a = 1}
local COLOR_EMPTY   = {r = 1.00, g = 0.35, b = 0.35, a = 1}

local function color_band(amount)
  if amount <= 0 then return COLOR_EMPTY
  elseif amount < THRESHOLD_LOW then return COLOR_LOW end
  return COLOR_HEALTHY
end

local function label(flow, name, margin)
  local l = flow[name]
  if l and l.valid then return l end
  l = flow.add{type = "label", name = name, caption = ""}
  Safe.call("labels.heading_font", function() l.style.font = "heading-1" end)
  if margin then l.style.left_margin = margin end
  return l
end

local function tick_player(player, t)
  if not (player and player.valid and player.connected) then return end
  if not State.get().joined_players[player.index] then return end

  local flow = player.gui.top[FLOW_NAME]
  if not flow then flow = player.gui.top.add{type = "flow", name = FLOW_NAME, direction = "horizontal"} end
  -- Readouts from before 2.0.
  for _, old in pairs({"hm-pollution-readout", "hm-science-readout", "hm-creature-readout"}) do
    if flow[old] then flow[old].destroy() end
  end

  local minerals = label(flow, MINERALS_NAME)
  local gas      = label(flow, GAS_NAME, 10)
  local drones   = label(flow, DRONES_NAME, 10)

  minerals.caption = "[item=" .. shared.items.minerals .. "] " .. tostring(t.minerals)
  minerals.style.font_color = color_band(t.minerals)
  minerals.tooltip = {"gui.hm-minerals-tip", tostring(t.minerals), string.format("%.0f", t.minerals_per_minute),
                      tostring(t.mineral_drones), tostring(shared.economy.drones_per_hatchery)}

  gas.caption = "[item=" .. shared.items.gas .. "] " .. tostring(t.gas)
  gas.style.font_color = color_band(t.gas)
  gas.tooltip = {"gui.hm-gas-tip", tostring(t.gas), string.format("%.0f", t.gas_per_minute),
                 tostring(t.gas_drones), tostring(shared.economy.drones_per_extractor)}

  drones.caption = "[entity=" .. shared.entities.drone .. "] " .. tostring(t.mineral_drones + t.gas_drones)
  drones.tooltip = {"gui.hm-drones-tip", tostring(t.mineral_drones), tostring(t.gas_drones)}

  -- Evolution on the player's surface decides which units and how many Creep Tumors the hive may grow.
  local evolution = game.forces.enemy.get_evolution_factor(player.surface)
  local tip = {"gui.hm-evolution-tip", string.format("%.1f", evolution * 100), next_unlock(evolution)}
  local evo = label(flow, EVO_LABEL, 16)
  evo.caption = {"gui.hm-evolution-readout", string.format("%.1f", evolution * 100)}
  evo.tooltip = tip
  local bar = flow[EVO_BAR]
  if not (bar and bar.valid) then
    bar = flow.add{type = "progressbar", name = EVO_BAR, value = 0}
    bar.style.width = 140
    bar.style.height = 14
    bar.style.top_margin = 10
    bar.style.left_margin = 6
    bar.style.color = {r = 0.75, g = 0.30, b = 0.85}
  end
  bar.value = evolution
  bar.tooltip = tip
end

function M.tick()
  local t = Economy.totals()
  for _, player in pairs(game.connected_players) do
    tick_player(player, t)
  end
end

function M.cleanup_legacy_labels() end
return M
