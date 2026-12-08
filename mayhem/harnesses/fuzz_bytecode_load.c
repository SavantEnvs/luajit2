/* LuaJIT bytecode loader (lj_bcread.c) on raw bytes. Load only: LuaJIT does not verify
 * bytecode, and upstream documents that RUNNING crafted bytecode can crash by design, so the
 * loaded function is never called. Inputs without the "\x1bLJ" signature are rejected by the
 * library itself (mode "b"). */
#include "fuzz_common.h"

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
  lua_State *L = fuzz_newstate();
  luaL_loadbufferx(L, (const char *)data, size, "=bc", "b");
  lua_close(L);
  return 0;
}
