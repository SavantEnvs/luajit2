local function r(n) return r(n + 1) + 1 end
print = print or function() end
local ok, e = pcall(r, 1)
local function h(e) return h(e) end
xpcall(r, h, 1)
local co = coroutine.create(function() return r(1) end)
coroutine.resume(co)
