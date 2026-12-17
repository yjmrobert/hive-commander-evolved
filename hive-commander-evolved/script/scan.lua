-- Unified per-member scan with work-spread.

local shared    = require("shared")
local State     = require("script.state")
local Force     = require("script.force")
local Hive      = require("script.hive")
local Creatures = require("script.creatures")
local Telemetry = require("script.telemetry")
local Network   = require("script.network")
local Anchor    = require("script.anchor")
local SurfaceActivity = require("script.surface_activity")

local M = {}

local cached_members = nil

function M.invalidate_members_cache()
  cached_members = nil
end

Hive.on_topology_change(function() cached_members = nil end)

local function rebuild_members()
  local s = State.get()
  local list = {}

  for _, hive in pairs(Hive.all()) do
    if hive and hive.valid then
      list[#list + 1] = { entity = hive, kind = "hive" }
    end
  end
  for _, node_data in pairs(s.hive_nodes) do
    local node = node_data and node_data.entity
    if node and node.valid then
      list[#list + 1] = { entity = node, kind = "hive_node" }
    end
  end

  table.sort(list, function(a, b)
    return a.entity.unit_number < b.entity.unit_number
  end)
  return list
end

local function all_members()
  if cached_members then
    local fresh = {}
    for _, m in ipairs(cached_members) do
      if m and m.entity and m.entity.valid then fresh[#fresh + 1] = m end
    end
    cached_members = fresh
    return cached_members
  end
  cached_members = rebuild_members()
  return cached_members
end

function M.peek_members()
  return all_members()
end

function M.tick(tick)
  local members = Telemetry.measure("scan.members", all_members)
  local N = #members
  if N == 0 then return end

  local T = shared.intervals.scan
  if T <= 0 then T = 1 end
  local per_tick = math.ceil(N / T)

  local s = State.get()
  s.scan_cursor = s.scan_cursor or 0

  local ctx = Telemetry.measure("scan.setup", Creatures.recruit_setup_tick)
  if not ctx then return end

  local bursts_by_network = ctx.bursts_by_network

  Telemetry.measure("scan.loop", function()
    for i = 0, per_tick - 1 do
      local idx = (s.scan_cursor + i) % N + 1
      local m = members[idx]
      if m and m.entity and m.entity.valid
         and SurfaceActivity.is_active(m.entity.surface) then
        local skip_for_construction = false
        if m.kind == "hive" then
          local record = Hive.get_storage(m.entity)
          if Anchor.is_building(record) then skip_for_construction = true end
        end

        if not skip_for_construction then
          Telemetry.bump_scanned(1)
          Telemetry.measure("recruit", function()
            Creatures.recruit_at_member(m.entity, m.kind, ctx)
          end)
          local network = Network.cached_for_member(m.entity)
          local paused = network and network.key
                         and bursts_by_network
                         and bursts_by_network[network.key] ~= nil
          if not paused then
            if m.kind == "hive" then
              Telemetry.measure("absorb", function()
                Creatures.absorb_at_hive(m.entity)
              end)
            elseif m.kind == "hive_node" then
              Telemetry.measure("absorb", function()
                Creatures.absorb_at_node(m.entity, ctx)
              end)
            end
          end
        end
      end
    end
  end)

  s.scan_cursor = (s.scan_cursor + per_tick) % N
end

return M
