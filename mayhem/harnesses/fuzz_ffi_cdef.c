/* FFI C declaration parser (lj_cparse.c, lj_ctype.c): ffi.cdef / ffi.typeof / ffi.sizeof on
 * fuzzed declarations. Declarations only: no symbol is resolved or called, no cdata touched. */
#include "fuzz_common.h"

static const char chunk[] =
  "local ffi, s = require('ffi'), ...\n"
  "pcall(ffi.cdef, s)\n"
  "local ok, ct = pcall(ffi.typeof, s)\n"
  "if ok then pcall(ffi.sizeof, ct); pcall(ffi.alignof, ct); pcall(tostring, ct) end\n";

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
  lua_State *L = fuzz_newstate();
  luaJIT_setmode(L, 0, LUAJIT_MODE_ENGINE | LUAJIT_MODE_OFF);
  if (luaL_loadbuffer(L, chunk, sizeof(chunk) - 1, "=cdef")) abort();
  lua_pushlstring(L, (const char *)data, size);
  lua_pcall(L, 1, 0, 0);
  lua_close(L);
  return 0;
}
