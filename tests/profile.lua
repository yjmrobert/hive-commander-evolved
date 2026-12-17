-- Test-only: times every module function and event handler, and logs the totals.
-- Times include whatever a function calls.
do
  local profs, calls, order = {}, {}, {}
  local function wrap(name, f)
    return function(...)
      local p = profs[name]
      if not p then p = helpers.create_profiler(true); profs[name] = p; calls[name] = 0; order[#order + 1] = name end
      calls[name] = calls[name] + 1
      p.restart()
      local r = table.pack(f(...))
      p.stop()
      return table.unpack(r, 1, r.n)
    end
  end
  local real_require, seen = require, {}
  function require(path)
    local m = real_require(path)
    if type(m) == "table" and not seen[m] and tostring(path):find("^script") then
      seen[m] = true
      for k, v in pairs(m) do if type(v) == "function" then m[k] = wrap(path:gsub("^script[./]", "") .. "." .. tostring(k), v) end end
    end
    return m
  end
  local function report()
    for _, name in ipairs(order) do log({"", "[hm-prof] ", name, " calls=", calls[name], " ", profs[name]}) end
  end
  -- script.on_event cannot be replaced, so the mod sees a stand-in for script.
  local real, ticks = script, 0
  local function on_event(id, h, ...)
    if not h then return real.on_event(id, h, ...) end
    local n = "EVENT." .. tostring(id); for k, v in pairs(defines.events) do if v == id then n = "EVENT." .. k end end
    local w = wrap(n, h)
    if id == defines.events.on_tick then
      local inner = w
      w = function(e) inner(e); ticks = ticks + 1; if ticks == (PROFILE_TICKS or 600) then report() end end
    end
    return real.on_event(id, w, ...)
  end
  script = setmetatable({on_event = on_event}, {__index = function(_, k) return real[k] end})
end
