/* string.buffer deserializer (lj_serialize.c) fed raw bytes, via the public Lua API. */
#include "fuzz_common.h"

static const char chunk[] =
  "local buf, s = require('string.buffer'), ...\n"
  "local ok, v = pcall(buf.decode, s)\n"
  "if ok then pcall(buf.encode, v) end\n"
  /* dict/metatable options take the other ser_decode paths (dict refs, metatable refs). */
  "local b = buf.new({ dict = { 'a', 'b', 'key', 'value' }, metatable = { {}, {} } })\n"
  "b:set(s)\n"
  "local ok2, v2 = pcall(b.decode, b)\n"
  "if ok2 then pcall(b.encode, b, v2) end\n";

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
  lua_State *L = fuzz_newstate();
  luaJIT_setmode(L, 0, LUAJIT_MODE_ENGINE | LUAJIT_MODE_OFF);
  if (luaL_loadbuffer(L, chunk, sizeof(chunk) - 1, "=decode")) abort();
  lua_pushlstring(L, (const char *)data, size);
  lua_pcall(L, 1, 0, 0);
  lua_close(L);
  return 0;
}
