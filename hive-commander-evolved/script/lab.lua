-- Lab supply tick.
local shared  = require("shared")
local State   = require("script.state")
local Cost    = require("script.cost")
local Hive    = require("script.hive")
local Network = require("script.network")
local SurfaceActivity = require("script.surface_activity")
local Find = require("script.find")

local M = {}

local function find_storage_chest()
  for _, surface in pairs(game.surfaces) do
    local chests = Find.by_name(surface, shared.entities.hive_storage)
    if chests and chests[1] then return chests[1] end
  end
  return nil
end

local SCIENCE_PACK_THRESHOLD = 10

function M.tick_supply()
  local chest = find_storage_chest()
  if not chest then return end
  local chest_inv = chest.get_inventory(defines.inventory.chest)
  if not chest_inv then return end

  for _, lab in pairs(Hive.labs()) do
    if lab and lab.valid and SurfaceActivity.is_active(lab.surface) then
      local s = State.get()
      local paused = s.hm_paused and s.hm_paused[lab.unit_number]
      if not paused then
        local lab_inv = lab.get_inventory(defines.inventory.lab_input)
        if lab_inv and lab_inv.get_item_count(shared.items.pollution_science_pack) < SCIENCE_PACK_THRESHOLD then
          if chest_inv.get_item_count(shared.items.pollution_science_pack) > 0 then
            chest_inv.remove{name = shared.items.pollution_science_pack, count = 1}
            lab_inv.insert{name = shared.items.pollution_science_pack, count = 1}
          end
        end
      end
    end
  end
end

return M
