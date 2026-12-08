local t = {} for i = 1, 5000 do t[i] = i end
local function f(...) return select('#', ...), select(-1, ...) end
pcall(f, unpack(t))
pcall(string.char, unpack(t, 1, 300))
local function g(...) return g(..., ...) end
pcall(g, 1, 2, 3)
