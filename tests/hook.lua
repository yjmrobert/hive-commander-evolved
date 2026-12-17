
-- Test-only code, appended to a throwaway copy of the mod's control.lua.
local test_modules = {}
for _, m in pairs({"director", "force", "production_queue", "bonuses_panel", "cheats", "promote", "summon_demolisher", "toxic_growth_gui"}) do
  test_modules[m] = require("script." .. m)
end
local function buttons(el, out)
  for _, c in pairs(el.children) do
    if c.type:find("button") then out[#out + 1] = c end
    buttons(c, out)
  end
  return out
end
remote.add_interface("hm_test", {
  call = function(module, fn, ...)
    local r = test_modules[module][fn](...)
    if type(r) ~= "table" and type(r) ~= "function" then return r end
  end,
  -- Click every button of this mod that is on screen, except `skip`.
  click_all = function(player_index, skip)
    local p, n = game.get_player(player_index), 0
    for _, root in pairs({"top", "left", "center", "screen", "relative"}) do
      for _, b in pairs(buttons(p.gui[root], {})) do
        if b.valid and not skip[b.name] then
          n = n + 1
          script.get_event_handler(defines.events.on_gui_click)({player_index = player_index, element = b, button = defines.mouse_button_type.left, tick = game.tick})
        end
      end
    end
    return n
  end,
})
