/* Lua string library pattern matcher and formatter (lib_string.c, lj_strfmt*.c).
 * Input = pattern '\0' subject (no NUL: the whole input is both pattern and subject). */
#include "fuzz_common.h"

static const char chunk[] =
  "local p, s = ...\n"
  "pcall(string.find, s, p)\n"
  "pcall(string.find, s, p, 1, true)\n"
  "pcall(string.match, s, p)\n"
  "pcall(string.gsub, s, p, '%1%0')\n"
  "pcall(string.gsub, s, p, function(...) return ... end)\n"
  "pcall(string.gsub, s, p, { a = 'b' })\n"
  "pcall(function() local n = 0; for a, b in string.gmatch(s, p) do n = n + 1; if n > 64 then break end end end)\n"
  "pcall(string.format, p, s, tonumber(s) or #s, #s)\n"
  "pcall(string.format, '%q', s)\n"
  "pcall(string.rep, s, #p % 8, p)\n";

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
  const uint8_t *nul = memchr(data, 0, size);
  size_t plen = nul ? (size_t)(nul - data) : size;
  const uint8_t *subj = nul ? nul + 1 : data;
  size_t slen = nul ? size - plen - 1 : size;
  lua_State *L = fuzz_newstate();
  luaJIT_setmode(L, 0, LUAJIT_MODE_ENGINE | LUAJIT_MODE_OFF);
  fuzz_sandbox(L);
  if (luaL_loadbuffer(L, chunk, sizeof(chunk) - 1, "=pattern")) abort();
  lua_pushlstring(L, (const char *)data, plen);
  lua_pushlstring(L, (const char *)subj, slen);
  fuzz_sethook(L);
  lua_pcall(L, 2, 0, 0);
  lua_close(L);
  return 0;
}
