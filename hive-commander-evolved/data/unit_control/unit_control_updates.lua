local util = require("data/util/tf_util")
local tools = require("shared").unit_tools
local path = util.path("data/unit_control/")

-- Strict filter by TYPE, not by name.
-- This reliably excludes assembling-machine (Spawning Pool, Altar),
-- unit-spawner (nests), lab (Evolution Chamber), roboport and so on.
local selection_filter = {"unit", "spider-unit"}

local unit_tool = data.raw["selection-tool"][tools.unit_selection_tool]
unit_tool.entity_filters     = selection_filter
unit_tool.alt_entity_filters = selection_filter

-- To be safe, narrow selection_mode once more: no entity-with-health,
-- so buildings with health (assembling-machine, roboport) do not pass.
unit_tool.selection_mode       = {"same-force"}
unit_tool.alt_selection_mode   = {"same-force"}
unit_tool.reverse_selection_mode = {"same-force"}
