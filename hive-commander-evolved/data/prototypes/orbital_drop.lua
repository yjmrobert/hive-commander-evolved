-- Orbital drop: an engineer shortcut that drops four gun turrets inside a ring
-- of walls, on a cooldown. The item places an invisible marker whose footprint
-- is the whole drop, so the game itself shows where it fits. script/orbital_drop.lua
-- swaps the marker for the turrets and walls.
local shared = require("shared")
local D = shared.orbital_drop
local ICON = "__base__/graphics/icons/gun-turret.png"

data:extend(
{
  {
    type = "simple-entity-with-owner",
    name = D.marker,
    localised_name = {"entity-name." .. D.marker},
    icon = ICON, icon_size = 64,
    flags = {"placeable-player", "player-creation", "not-on-map", "not-blueprintable", "not-deconstructable", "hide-alt-info"},
    max_health = 1,
    collision_box = {{-2.9, -2.9}, {2.9, 2.9}},
    selection_box = {{-3, -3}, {3, 3}},
    selectable_in_game = false,
    picture = {filename = ICON, width = 64, height = 64, scale = 1.5},
  },
  {
    type = "item",
    name = D.item,
    localised_name = {"item-name." .. D.item},
    localised_description = {"item-description." .. D.item},
    icon = ICON, icon_size = 64,
    flags = {"only-in-cursor", "not-stackable", "spawnable"},
    hidden = true,
    subgroup = "defensive-structure", order = "z[hm-orbital-drop]",
    stack_size = 1,
    place_result = D.marker,
  },
  {
    type = "shortcut",
    name = D.shortcut,
    localised_name = {"shortcut-name." .. D.shortcut},
    localised_description = {"shortcut-description." .. D.shortcut},
    order = "z[hm-orbital-drop]",
    action = "lua",
    style = "red",
    icon = ICON, icon_size = 64,
    small_icon = ICON, small_icon_size = 64,
  },
})
