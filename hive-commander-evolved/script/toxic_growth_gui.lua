-- Экранный GUI для Токсичного нароста.

local shared = require("shared")
local TG     = require("script.toxic_growth")

local M = {}

local GUI_NAME = "hm-toxic-growth-gui"

local function get_refs()
  storage.hm_toxic_growth_gui = storage.hm_toxic_growth_gui or {}
  return storage.hm_toxic_growth_gui
end

function M.build(player, entity)
  if not (player and player.valid) then return end
  if not (entity and entity.valid) then return end

  local old = player.gui.screen[GUI_NAME]
  if old and old.valid then old.destroy() end

  get_refs()[player.index] = entity

  local frame = player.gui.screen.add{
    type      = "frame",
    name      = GUI_NAME,
    caption   = {"gui.hm-tg-caption"},
    direction = "vertical",
  }
  frame.force_auto_center()
  frame.style.minimal_width = 360

  local header = frame.add{type = "label", name = "hm-tg-header",
                           caption = {"gui.hm-tg-emission-header"}}
  header.style.font = "default-bold"

  frame.add{type = "label", name = "hm-tg-rate",
            caption = {"gui.hm-tg-rate", tostring(TG.EMIT_AMOUNT)}}

  frame.add{type = "label", name = "hm-tg-bar-label",
            caption = {"gui.hm-tg-bar-label"}}
  local bar = frame.add{type = "progressbar", name = "hm-tg-bar", value = 0}
  bar.style.width  = 340
  bar.style.height = 14

  local timer = frame.add{type = "label", name = "hm-tg-timer", caption = "..."}
  timer.style.font = "default-bold"

  frame.add{type = "line"}

  frame.add{type = "label", name = "hm-tg-summary",
            caption = {"gui.hm-tg-summary"}}
  frame.add{type = "label", name = "hm-tg-count",  caption = "..."}
  frame.add{type = "label", name = "hm-tg-world",  caption = "..."}
  frame.add{type = "label", name = "hm-tg-hive",   caption = "..."}

  frame.add{type = "line"}

  local nests = entity.surface.count_entities_filtered{
    area = {{entity.position.x - shared.ranges.hive, entity.position.y - shared.ranges.hive},
            {entity.position.x + shared.ranges.hive, entity.position.y + shared.ranges.hive}},
    type = "unit-spawner",
  }
  frame.add{type = "label", name = "hm-tg-nests",
            caption = {"gui.hm-tg-nests", tostring(nests)}}

  frame.add{type = "line"}

  frame.add{type = "button", name = "hm-tg-close", caption = {"gui.hm-tg-close"}}
end

function M.tick()
  for _, player in pairs(game.connected_players) do
    local frame = player.gui.screen[GUI_NAME]
    if frame and frame.valid then
      local growth = get_refs()[player.index]
      if not (growth and growth.valid) then
        frame.destroy()
        get_refs()[player.index] = nil
      else
        local interval = TG.EMIT_INTERVAL_TICKS
        local phase    = game.tick % interval
        local progress = phase / interval
        local secs     = (interval - phase) / 60

        local bar = frame["hm-tg-bar"]
        if bar and bar.valid then bar.value = progress end

        local timer = frame["hm-tg-timer"]
        if timer and timer.valid then
          timer.caption = {"gui.hm-tg-timer", string.format("%.1f", secs)}
        end

        if game.tick % 6 == 0 then
          local stats = TG.get_stats()
          local c = frame["hm-tg-count"]
          if c and c.valid then
            c.caption = {"gui.hm-tg-count", tostring(stats.count)}
          end
          local w = frame["hm-tg-world"]
          if w and w.valid then
            w.caption = {"gui.hm-tg-world", tostring(stats.world_per_min)}
          end
          local h = frame["hm-tg-hive"]
          if h and h.valid then
            h.caption = {"gui.hm-tg-hive", tostring(stats.hive_per_min)}
          end
        end
      end
    end
  end
end

function M.on_gui_click(event)
  local element = event.element
  if not (element and element.valid) then return false end
  if element.name ~= "hm-tg-close" then return false end

  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return false end
  local f = player.gui.screen[GUI_NAME]
  if f and f.valid then f.destroy() end
  get_refs()[player.index] = nil
  return true
end

function M.on_gui_closed(event)
  local player = game.get_player(event.player_index)
  if not (player and player.valid) then return end
  get_refs()[player.index] = nil
end

return M
