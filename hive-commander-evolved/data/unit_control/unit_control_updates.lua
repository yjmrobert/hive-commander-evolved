local util = require("data/util/tf_util")
local tools = require("shared").unit_tools
local path = util.path("data/unit_control/")

-- Жёсткий фильтр по ТИПАМ, а не по именам.
-- Это гарантированно отсекает assembling-machine (Бараки, Алтарь),
-- unit-spawner (Инкубаторы), lab (Лаборатория), roboport и т.д.
local selection_filter = {"unit", "spider-unit"}

local unit_tool = data.raw["selection-tool"][tools.unit_selection_tool]
unit_tool.entity_filters     = selection_filter
unit_tool.alt_entity_filters = selection_filter

-- На всякий случай ещё раз уточняем selection_mode: без entity-with-health,
-- чтобы здания-с-health (assembling-machine, roboport) не проходили.
unit_tool.selection_mode       = {"same-force"}
unit_tool.alt_selection_mode   = {"same-force"}
unit_tool.reverse_selection_mode = {"same-force"}
