goto done
do local x = 0x1p4 + 1e-3 + 0xffULL + 12LL + 3i end
::done::
local s = [==[long [[string]] ]==] .. "\x41\u{48}\z
   continued" .. '\065'
local t = {[1]=1, 2, x=3; 4,}
local f = function(...) local a, b = ... return #{...}, a and b or nil, not a, -b, a % 1 end
while false do break end repeat until true
for k, v in pairs(t) do end
