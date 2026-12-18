local util = require("util")

local assets = {}

-- Space Age is a required dependency, so its files are used in place.
local mod_prefix = "__space-age__/"
local entity_path = mod_prefix .. "graphics/entity/"
local sound_path = mod_prefix .. "sound/enemies/wriggler/"

assets.gleba_spawner_icon = mod_prefix .. "graphics/icons/gleba-spawner.png"
assets.gleba_spawner_small_icon = mod_prefix .. "graphics/icons/gleba-spawner-small.png"
assets.biolab_icon = mod_prefix .. "graphics/icons/biolab.png"
assets.small_wriggler_icon = mod_prefix .. "graphics/icons/small-wriggler.png"
assets.icon_size = 64

local function sprite(path, options)
  return util.sprite_load(entity_path .. path, options)
end

local function sound_variations(prefix, count, volume)
  local variations = {}
  for i = 1, count do
    variations[i] =
    {
      filename = sound_path .. prefix .. "-" .. i .. ".ogg",
      volume = volume
    }
  end
  return variations
end

local function lerp_color(a, b, amount)
  return
  {
    a[1] + amount * (b[1] - a[1]),
    a[2] + amount * (b[2] - a[2]),
    a[3] + amount * (b[3] - a[3]),
    a[4] + amount * (b[4] - a[4])
  }
end

local function fade(tint, amount)
  return lerp_color(tint, {1, 1, 1, 2}, amount)
end

local function grey_overlay(tint, amount)
  return lerp_color(tint, {127, 127, 127, 255}, amount)
end

local gleba_small_mask_tint = {103, 151, 11, 255}
local gleba_small_body_tint = {125, 124, 111, 255}
local small_wriggler_mask_tint = fade(lerp_color(gleba_small_mask_tint, {255, 200, 0, 255}, 0.1), 0.2)
local small_wriggler_body_tint = grey_overlay(lerp_color(gleba_small_body_tint, {255, 0, 0, 255}, 0.1), 0.2)

function assets.gleba_spawner_animation()
  return
  {
    layers =
    {
      sprite("gleba-spawner/spawner-upper-1",
      {
        frame_count = 16,
        scale = 0.5,
        animation_speed = 0.1,
        run_mode = "forward-then-backward",
        shift = util.by_pixel(12, -20)
      }),
      sprite("gleba-spawner/spawner-shadow-1",
      {
        frame_count = 16,
        scale = 0.5,
        animation_speed = 0.1,
        run_mode = "forward-then-backward",
        draw_as_shadow = true,
        shift = util.by_pixel(12, -20)
      })
    }
  }
end

function assets.gleba_spawner_small_animation()
  return
  {
    layers =
    {
      sprite("gleba-spawner/small/spawner-upper-small-1",
      {
        frame_count = 16,
        scale = 0.5,
        animation_speed = 0.1,
        run_mode = "forward-then-backward",
        shift = util.by_pixel(8, 0)
      }),
      sprite("gleba-spawner/small/spawner-shadow-small-1",
      {
        frame_count = 16,
        scale = 0.5,
        animation_speed = 0.1,
        run_mode = "forward-then-backward",
        draw_as_shadow = true,
        shift = util.by_pixel(8, 0)
      })
    }
  }
end

function assets.biolab_on_animation()
  return
  {
    layers =
    {
      sprite("biolab/biolab-anim",
      {
        frame_count = 32,
        scale = 0.5,
        animation_speed = 0.2
      }),
      sprite("biolab/biolab-lights",
      {
        frame_count = 32,
        draw_as_glow = true,
        blend_mode = "additive",
        scale = 0.5,
        animation_speed = 0.2
      }),
      sprite("biolab/biolab-shadow",
      {
        frame_count = 32,
        scale = 0.5,
        animation_speed = 0.2,
        draw_as_shadow = true
      })
    }
  }
end

function assets.biolab_off_animation()
  return
  {
    layers =
    {
      sprite("biolab/biolab-anim",
      {
        frame_count = 32,
        scale = 0.5,
        animation_speed = 0.2
      }),
      sprite("biolab/biolab-shadow",
      {
        frame_count = 32,
        scale = 0.5,
        animation_speed = 0.2,
        draw_as_shadow = true
      })
    }
  }
end

function assets.wriggler_run_animation()
  local scale = 0.6
  return
  {
    layers =
    {
      sprite("wriggler/wriggler-run",
      {
        slice = 5,
        frame_count = 21,
        direction_count = 16,
        scale = 0.5 * 1.2 * scale,
        animation_speed = 0.48,
        tint_as_overlay = true,
        tint = small_wriggler_body_tint
      }),
      sprite("wriggler/wriggler-run-tint",
      {
        slice = 5,
        frame_count = 21,
        direction_count = 16,
        scale = 0.5 * 1.2 * scale,
        animation_speed = 0.48,
        tint_as_overlay = true,
        tint = small_wriggler_mask_tint
      }),
      sprite("wriggler/wriggler-run-shadow",
      {
        slice = 5,
        frame_count = 21,
        direction_count = 16,
        scale = 0.5 * 1.2 * scale,
        animation_speed = 0.48,
        draw_as_shadow = true
      })
    }
  }
end

local function wriggler_sounds()
  return
  {
    working_sound =
    {
      sound =
      {
        category = "enemy",
        variations = sound_variations("wriggler-idle", 9, 0.5)
      },
      probability = 1 / (10 * 60),
      max_sounds_per_prototype = 2
    },
    walking_sound =
    {
      variations = sound_variations("wriggler-walk", 6, 0.2),
      aggregation = {max_count = 3, remove = true, count_already_playing = true}
    },
    dying_sound =
    {
      variations = sound_variations("wriggler-death", 8, 1.0),
      aggregation = {max_count = 2, remove = true, count_already_playing = true}
    },
    warcry =
    {
      variations = sound_variations("wriggler-warcry", 6, 0.6),
      aggregation = {max_count = 2, remove = true, count_already_playing = true}
    },
    attack_sound =
    {
      variations = sound_variations("wriggler-attack", 9, 0.25),
      aggregation = {max_count = 2, remove = true, count_already_playing = true}
    }
  }
end

function assets.apply_wriggler_unit(unit)
  local run_animation = assets.wriggler_run_animation()
  local sounds = wriggler_sounds()

  unit.icon = assets.small_wriggler_icon
  unit.icon_size = assets.icon_size
  unit.icons = nil
  unit.run_animation = run_animation
  unit.walking_sound = sounds.walking_sound
  unit.working_sound = sounds.working_sound
  unit.dying_sound = sounds.dying_sound
  unit.warcry = sounds.warcry
  unit.water_reflection =
  {
    pictures =
    {
      filename = entity_path .. "wriggler/wriggler-effect-map.png",
      height = 21,
      width = 32,
      scale = 2.5 * 0.6,
      variation_count = 1
    }
  }

  if unit.attack_parameters then
    unit.attack_parameters.animation = table.deepcopy(run_animation)
    unit.attack_parameters.sound = sounds.attack_sound
  end
end

-- ── Art borrowed from the game's own prototypes ──
-- Everything below copies sprite definitions out of data.raw, so sizes and
-- file names always match the installed game.

assets.icons =
{
  hatchery          = mod_prefix .. "graphics/icons/gleba-spawner-small.png",
  creep_tumor       = mod_prefix .. "graphics/icons/copper-stromatolite.png",
  evolution_chamber = mod_prefix .. "graphics/icons/biolab.png",
  extractor         = mod_prefix .. "graphics/icons/vulcanus-chimney.png",
  minerals          = mod_prefix .. "graphics/icons/calcite.png",
  gas               = "__base__/graphics/icons/fluid/petroleum-gas.png",
  spawning_pool     = mod_prefix .. "graphics/icons/biochamber.png",
  mutation_altar    = mod_prefix .. "graphics/icons/yumako-tree.png",
  spore_bloom       = mod_prefix .. "graphics/icons/sunnycomb.png"
}

local function is_sprite(t)
  return t.filename ~= nil or t.filenames ~= nil or t.stripes ~= nil
end

local function scaled_shift(shift, factor)
  if type(shift) ~= "table" then return shift end
  if shift.x or shift.y then return {x = (shift.x or 0) * factor, y = (shift.y or 0) * factor} end
  return {(shift[1] or 0) * factor, (shift[2] or 0) * factor}
end

-- Scales every sprite in a graphics table, shifts included.
function assets.rescale(t, factor)
  if type(t) ~= "table" or factor == 1 then return t end
  if is_sprite(t) then
    t.scale = (t.scale or 1) * factor
    if t.shift then t.shift = scaled_shift(t.shift, factor) end
  end
  if t.light and type(t.light) == "table" and t.light.shift then
    t.light.shift = scaled_shift(t.light.shift, factor)
  end
  for _, child in pairs(t) do
    if type(child) == "table" then assets.rescale(child, factor) end
  end
  return t
end

-- One still frame from a sprite definition that may list several files.
local function still(source, file_index, extra)
  if not source then return nil end
  if source.layers then
    local out = {}
    for _, layer in pairs(source.layers) do
      local s = still(layer, file_index, extra)
      if s then out[#out + 1] = s end
    end
    return out
  end
  local s = table.deepcopy(source)
  if s.filenames then
    s.filename = s.filenames[math.min(file_index or 1, #s.filenames)]
    s.filenames = nil
  end
  s.lines_per_file = nil
  s.slice = nil
  s.variation_count = nil
  s.frame_count = 1
  s.line_length = 1
  s.surface = nil
  s.usage = nil
  -- Atlas hints meant for trees; a plain sprite is the safest thing to load.
  s.flags = nil
  s.mipmap_count = nil
  if extra then for k, v in pairs(extra) do s[k] = v end end
  return {s}
end

local function append(layers, sprites)
  for _, s in pairs(sprites or {}) do layers[#layers + 1] = s end
end

-- A Gleba plant as a still building sprite: shadow, trunk, then leaves.
function assets.plant_sprite(name, variation, factor)
  local proto = (data.raw["tree"] and data.raw["tree"][name]) or (data.raw["plant"] and data.raw["plant"][name])
  if not (proto and proto.variations) then return nil end
  local v = proto.variations[variation or 1] or proto.variations[1]
  local layers = {}
  if v.shadow then
    local files = v.shadow.filenames and #v.shadow.filenames or 1
    for i = 1, files do append(layers, still(v.shadow, i, {draw_as_shadow = true})) end
  end
  append(layers, still(v.trunk, 1))
  append(layers, still(v.leaves, 1))
  return assets.rescale({layers = layers}, factor or 1)
end

-- A rock-like simple entity (stromatolite, chimney) as a still building sprite.
function assets.simple_entity_sprite(name, variation, factor)
  local proto = data.raw["simple-entity"] and data.raw["simple-entity"][name]
  if not proto then return nil end
  local layers = {}
  if proto.lower_pictures then append(layers, still(proto.lower_pictures, variation or 1)) end
  local shadows, bodies = {}, {}
  local pictures = proto.pictures or proto.picture
  for _, layer in pairs(pictures.layers or {pictures}) do
    if layer.draw_as_shadow then append(shadows, still(layer, variation or 1))
    else append(bodies, still(layer, variation or 1)) end
  end
  append(layers, shadows)
  append(layers, bodies)
  return assets.rescale({layers = layers}, factor or 1)
end

function assets.gleba_spawner_small_sprite(factor)
  return assets.rescale(assets.gleba_spawner_small_animation(), factor or 1)
end

function assets.biochamber_graphics_set(factor)
  local proto = data.raw["assembling-machine"]["biochamber"]
  local set = table.deepcopy(proto.graphics_set)
  set.frozen_patch = nil
  set.reset_animation_when_frozen = nil
  return assets.rescale(set, factor or 1)
end

return assets
