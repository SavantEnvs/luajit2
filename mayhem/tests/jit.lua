jit.on(); jit.opt.start('hotloop=1')
local s = 0
for i = 1, 100000 do s = s + select(2, i, i % 7) end
print(s)
local acc = {}
for i = 1, 1000 do acc[#acc + 1] = tostring(i % 10) end
print(#table.concat(acc))
local x = 0
for i = 1, 1e6 do x = bit.bxor(x, i) end
print(x)
