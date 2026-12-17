-- Test-only: log errors the mod would otherwise hide behind pcall.
do local real = pcall
  function pcall(f, ...)
    local r = table.pack(real(f, ...))
    if not r[1] then log("[hm-test] SWALLOWED " .. tostring(r[2])) end
    return table.unpack(r, 1, r.n)
  end
end
