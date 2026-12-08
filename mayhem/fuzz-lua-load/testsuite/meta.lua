local mt = {__index = function(t, k) return k end, __add = function(a, b) return 1 end,
  __concat = function(a, b) return "c" end, __call = function(self, x) return x end,
  __len = function() return 3 end, __eq = function() return true end}
local a, b = setmetatable({}, mt), setmetatable({}, mt)
local x = a + b, a .. "x", a(5), a.foo, a == b
local t = setmetatable({}, {__mode = "k"})
for i = 1, 100 do t[{}] = i end
collectgarbage()
table.sort({5, 3, 1, 4, 2}, function(x, y) return x > y end)
local g = load("return 1 + 2")
