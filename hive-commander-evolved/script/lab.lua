-- Evolution Chambers turn gas into the packs they research with.
local shared  = require("shared")
local State   = require("script.state")
local Economy = require("script.economy")
local Hive    = require("script.hive")
local SurfaceActivity = require("script.surface_activity")

local M = {}

local SCIENCE_PACK_THRESHOLD = 10

function M.tick_supply()
  local s = State.get()
  local price = shared.price(0, shared.economy.gas_per_science_pack)
  for _, lab in pairs(Hive.labs()) do
    -- Gas is only drawn while something is being researched.
    if lab and lab.valid and SurfaceActivity.is_active(lab.surface) and lab.force.current_research then
      local paused = s.hm_paused and s.hm_paused[lab.unit_number]
      if not paused then
        local lab_inv = lab.get_inventory(defines.inventory.lab_input)
        if lab_inv and lab_inv.get_item_count(shared.items.pollution_science_pack) < SCIENCE_PACK_THRESHOLD then
          if not Economy.spend(price) then return end
          lab_inv.insert{name = shared.items.pollution_science_pack, count = 1}
        end
      end
    end
  end
end

return M
