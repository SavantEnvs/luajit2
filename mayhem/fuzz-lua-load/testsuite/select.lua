local s = 0
for i = 1, 200 do s = s + (select(i % 5 + 1, 1, 2, 3, 4, 5)) end
local function f(...) local n = 0 for i = 1, 100 do n = n + select('#', ...) + (select(3, ...) or 0) end return n end
f(1, 2, 3, 4)
f(1)
for i = 1, 100 do local x = {select(-1, i, i+1)} end
