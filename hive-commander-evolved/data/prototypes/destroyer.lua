-- Три тира управляемого червя улья на спрайтах Lavaslug.
-- Добавлено: звуки, смерть с дымом, плавание в воде/лаве, разрушение ландшафта.

local shared = require("shared")

if not data.raw["unit"]["small-biter"] then return end
local base_unit = data.raw["unit"]["small-biter"]

local LAYOUT = {
  small  = { segments = 5, tails = 1 },
  medium = { segments = 7, tails = 1 },
  big    = { segments = 9, tails = 2 },
}

local TIERS = {
  { tier = "small",  scale_mult = 1.0, hp = 5000,  speed = 0.075, attack_range = 15, attack_cd = 30 },
  { tier = "medium", scale_mult = 1.5, hp = 15000, speed = 0.09,  attack_range = 22, attack_cd = 25 },
  { tier = "big",    scale_mult = 2.0, hp = 30000, speed = 0.11,  attack_range = 30, attack_cd = 20 },
}

local FILES = {
  head           = { "__space-age__/graphics/entity/lavaslug/lavaslug-head-1.png",
                     "__space-age__/graphics/entity/lavaslug/lavaslug-head-2.png",
                     "__space-age__/graphics/entity/lavaslug/lavaslug-head-3.png",
                     "__space-age__/graphics/entity/lavaslug/lavaslug-head-4.png",
                     "__space-age__/graphics/entity/lavaslug/lavaslug-head-5.png" },
  head_shadow    = { "__space-age__/graphics/entity/lavaslug/lavaslug-head-shadow-1.png",
                     "__space-age__/graphics/entity/lavaslug/lavaslug-head-shadow-2.png",
                     "__space-age__/graphics/entity/lavaslug/lavaslug-head-shadow-3.png",
                     "__space-age__/graphics/entity/lavaslug/lavaslug-head-shadow-4.png" },
  segment        = { "__space-age__/graphics/entity/lavaslug/lavaslug-segment-1.png",
                     "__space-age__/graphics/entity/lavaslug/lavaslug-segment-2.png",
                     "__space-age__/graphics/entity/lavaslug/lavaslug-segment-3.png",
                     "__space-age__/graphics/entity/lavaslug/lavaslug-segment-4.png",
                     "__space-age__/graphics/entity/lavaslug/lavaslug-segment-5.png" },
  segment_shadow = { "__space-age__/graphics/entity/lavaslug/lavaslug-segment-shadow-1.png",
                     "__space-age__/graphics/entity/lavaslug/lavaslug-segment-shadow-2.png",
                     "__space-age__/graphics/entity/lavaslug/lavaslug-segment-shadow-3.png",
                     "__space-age__/graphics/entity/lavaslug/lavaslug-segment-shadow-4.png" },
  tail           = { "__space-age__/graphics/entity/lavaslug/lavaslug-tail-1.png",
                     "__space-age__/graphics/entity/lavaslug/lavaslug-tail-2.png",
                     "__space-age__/graphics/entity/lavaslug/lavaslug-tail-3.png",
                     "__space-age__/graphics/entity/lavaslug/lavaslug-tail-4.png",
                     "__space-age__/graphics/entity/lavaslug/lavaslug-tail-5.png",
                     "__space-age__/graphics/entity/lavaslug/lavaslug-tail-6.png" },
  tail_shadow    = { "__space-age__/graphics/entity/lavaslug/lavaslug-tail-shadow-1.png",
                     "__space-age__/graphics/entity/lavaslug/lavaslug-tail-shadow-2.png",
                     "__space-age__/graphics/entity/lavaslug/lavaslug-tail-shadow-3.png",
                     "__space-age__/graphics/entity/lavaslug/lavaslug-tail-shadow-4.png",
                     "__space-age__/graphics/entity/lavaslug/lavaslug-tail-shadow-5.png" },
}

-- ── Хелперы ──
local function lavaslug_layer(files, width, height, line_length, lines_per_file, shift, is_shadow, scale_mult, order)
  return {
    direction_count      = 128,
    filenames            = files,
    width                = width,
    height               = height,
    line_length          = line_length,
    lines_per_file       = lines_per_file,
    shift                = shift,
    scale                = 0.25 * (scale_mult or 1.0),
    draw_as_shadow       = is_shadow or false,
    secondary_draw_order = order or 0,
  }
end

local function head_layers(scale_mult, order)
  return {
    lavaslug_layer(FILES.head,        610, 582, 4, 7, {0, -0.421875},       false, scale_mult, order),
    lavaslug_layer(FILES.head_shadow, 806, 462, 4, 8, {0.78125, 0.0390625}, true,  scale_mult, order),
  }
end

local function segment_layers(scale_mult, order)
  return {
    lavaslug_layer(FILES.segment,        558, 550, 4, 7, {0, -0.53125},         false, scale_mult, order),
    lavaslug_layer(FILES.segment_shadow, 774, 394, 4, 8, {0.8828125, 0.09375},  true,  scale_mult, order),
  }
end

local function tail_layers(scale_mult, order)
  return {
    lavaslug_layer(FILES.tail,        780, 594, 4, 6, {0, -0.1015625},        false, scale_mult, order),
    lavaslug_layer(FILES.tail_shadow, 838, 550, 4, 7, {0.265625, 0.0859375},  true,  scale_mult, order),
  }
end

local function dummy_attack(scale_mult, kind, order)
  local anim_layers
  if kind == "segment" then anim_layers = segment_layers(scale_mult, order)
  else                     anim_layers = tail_layers(scale_mult, order) end
  return {
    type                = "projectile",
    ammo_category       = "seismic",
    cooldown            = 999999,
    range               = 0.1,
    min_attack_distance = 0.05,
    range_mode          = "center-to-center",
    animation           = { layers = anim_layers },
    ammo_type = {
      action = {
        type = "direct",
        action_delivery = {
          type = "instant",
          target_effects = {
            {type = "damage", damage = {amount = 0, type = "physical"}},
          },
        },
      },
    },
  }
end

-- ============================================
-- ГЕНЕРАЦИЯ ТИРОВ
-- ============================================
for _, t in ipairs(TIERS) do
  local suffix = "-" .. t.tier
  local layout = LAYOUT[t.tier]
  local STEP   = 10

  -- ГОЛОВА
  local head = table.deepcopy(base_unit)
  head.name                  = "hm-destroyer" .. suffix
  head.localised_name        = {"entity-name.hm-destroyer" .. suffix}
  head.localised_description = {"entity-description.hm-destroyer" .. suffix}
  head.max_health            = t.hp
  head.speed                 = t.speed
  head.vision_distance       = 0
  head.distraction_cooldown  = 9999999
  head.run_animation         = { layers = head_layers(t.scale_mult, 0) }
  head.icon                  = "__space-age__/graphics/icons/small-demolisher.png"
  head.icon_size             = 64
  head.collision_mask        = {layers = {player = true, object = true}}

  -- Звуки.
  head.working_sound = {
    sound = {
      filename = "__space-age__/sound/enemies/demolisher/demolisher-moves.ogg",
      volume   = 0.5,
    },
    probability              = 1 / (20 * 60),
    max_sounds_per_prototype = 1,
  }
  head.dying_sound = {
    variations = {
      { filename = "__space-age__/sound/enemies/demolisher/demolisher-death-1.ogg", volume = 1.0 },
      { filename = "__space-age__/sound/enemies/demolisher/demolisher-death-2.ogg", volume = 1.0 },
    },
    aggregation = { max_count = 1, remove = true, count_already_playing = true },
  }

  -- Смерть: облако дыма из ванильной базы (гарантированно существует).
  head.dying_trigger_effect = {
    {
      type                        = "create-trivial-smoke",
      smoke_name                  = "smoke-fast",
      offset_deviation            = {{-3, -3}, {3, 3}},
      initial_height              = 1.0,
      speed_from_center           = 0.2,
      speed_from_center_deviation = 0.1,
      repeat_count                = 30,
    },
  }

  head.attack_parameters = {
    type                = "projectile",
    ammo_category       = "seismic",
    cooldown            = t.attack_cd,
    range               = t.attack_range,
    min_attack_distance = 2,
    range_mode          = "center-to-center",
    animation           = { layers = head_layers(t.scale_mult, 0) },
    sound               = {
      filename = "__space-age__/sound/enemies/demolisher/demolisher-roar-1.ogg",
      volume   = 0.7,
    },
    ammo_type = {
      action = {
        type = "direct",
        action_delivery = {
          type = "instant",
          target_effects = {
            {type = "create-entity", entity_name = "small-demolisher-fissure",
             offset_deviation = {{-3, -5}, {3, 5}}, probability = 0.3},
            {type = "create-entity", entity_name = "small-demolisher-fissure",
             offset_deviation = {{-5, -3}, {5, 3}}, probability = 0.3},
            {type = "create-entity", entity_name = "small-demolisher-fissure",
             offset_deviation = {{-4, -4}, {4, 4}}, probability = 0.3},
          },
        },
      },
    },
  }
  data:extend{head}

  -- СЕГМЕНТЫ
  for i = 1, layout.segments do
    local order = -i * STEP
    local seg = table.deepcopy(base_unit)
    seg.name                  = "hm-destroyer-segment" .. suffix .. "-" .. i
    seg.localised_name        = {"entity-name.hm-destroyer-segment" .. suffix}
    seg.max_health            = 1
    seg.speed                 = 0
    seg.vision_distance       = 1
    seg.distraction_cooldown  = 999999
    seg.selectable_in_game    = false
    seg.not_controllable      = true  -- <-- ДОБАВИТЬ ЭТО
    seg.flags                 = {"not-blueprintable", "not-deconstructable", "hide-alt-info"}
    seg.run_animation         = { layers = segment_layers(t.scale_mult, order) }
    seg.icon                  = "__base__/graphics/icons/small-biter.png"
    seg.icon_size             = 64
    seg.collision_mask        = {layers = {player = true, object = true}}
    seg.ai_settings = {
      do_separation            = false,
      path_resolution_modifier = -8,
    }
    seg.attack_parameters = dummy_attack(t.scale_mult, "segment", order)
    data:extend{seg}
  end

  -- ХВОСТЫ
  for i = 1, layout.tails do
    local order = -(layout.segments + i) * STEP
    local tail = table.deepcopy(base_unit)
    tail.name                  = "hm-destroyer-tail" .. suffix .. "-" .. i
    tail.localised_name        = {"entity-name.hm-destroyer-tail" .. suffix}
    tail.max_health            = 1
    tail.speed                 = 0
    tail.vision_distance       = 1
    tail.distraction_cooldown  = 999999
    tail.selectable_in_game    = false
    tail.not_controllable      = true  -- <-- ДОБАВИТЬ ЭТО
    tail.flags                 = {"not-blueprintable", "not-deconstructable", "hide-alt-info"}
    tail.run_animation         = { layers = tail_layers(t.scale_mult, order) }
    tail.icon                  = "__base__/graphics/icons/small-biter.png"
    tail.icon_size             = 64
    tail.collision_mask        = {layers = {player = true, object = true}}
    tail.ai_settings = {
      do_separation            = false,
      path_resolution_modifier = -8,
    }
    tail.attack_parameters = dummy_attack(t.scale_mult, "tail", order)
    data:extend{tail}
  end
end
