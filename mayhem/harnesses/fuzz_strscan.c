/* Number parsing and formatting (lj_strscan.c, lj_strfmt_num.c): lua_tonumber on the raw
 * string, tostring() round trip, tonumber(s, base), and the lexer's numeric-literal path
 * (including the FFI 64-bit integer / imaginary suffixes 'LL', 'ULL', 'i'). */
#include "fuzz_common.h"

static const char chunk[] =
  "local s, base = ...\n"
  "local n = tonumber(s)\n"
  "if n then tonumber(tostring(n)) end\n"
  "pcall(tonumber, s, base)\n"
  "pcall(string.format, '%.17g %a %d', tonumber(s) or 0, tonumber(s) or 0, 1)\n"
  "if not s:find('[^%w%.%+%-]') then\n"
  "  local f = loadstring('return ' .. s)\n"
  "  if f then pcall(f) end\n"
  "end\n";

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
  lua_State *L = fuzz_newstate();
  luaJIT_setmode(L, 0, LUAJIT_MODE_ENGINE | LUAJIT_MODE_OFF);
  lua_pushlstring(L, (const char *)data, size);
  (void)lua_tonumber(L, -1);
  lua_pop(L, 1);
  if (luaL_loadbuffer(L, chunk, sizeof(chunk) - 1, "=strscan")) abort();
  lua_pushlstring(L, (const char *)data, size);
  lua_pushinteger(L, size ? (data[0] % 35) + 2 : 10);
  lua_pcall(L, 2, 0, 0);
  lua_close(L);
  return 0;
}
