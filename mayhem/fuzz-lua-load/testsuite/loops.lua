local t = {}
for i = 1, 1000 do t[i] = i * 2.5 end
local s = 0
for i = 1, #t do if t[i] % 3 > 1 then s = s + t[i] else s = s - 1 end end
local str = ""
for i = 1, 100 do str = str .. string.char(65 + i % 26) end
local function rec(n) if n == 0 then return 0 end return 1 + rec(n - 1) end
for i = 1, 50 do rec(100) end
for i = 1, 100 do local ok = pcall(error, i) end
