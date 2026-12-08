/* Body shared by fuzz_lua_exec.c (interpreter only) and fuzz_lua_jit.c (tracing JIT on). */
#include "fuzz_common.h"

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
  lua_State *L = fuzz_newstate();
#if FUZZ_USE_JIT
  /* Compile as eagerly as possible so short inputs reach the recorder/optimizer/assembler. */
  fuzz_setup(L, "jit.on(); jit.opt.start(3, 'hotloop=1', 'hotexit=1', 'tryside=1')");
#else
  luaJIT_setmode(L, 0, LUAJIT_MODE_ENGINE | LUAJIT_MODE_OFF);
#endif
  fuzz_sandbox(L);
  /* Mode "t": text only; the top-level chunk can never be bytecode. */
  if (luaL_loadbufferx(L, (const char *)data, size, "=fuzz", "t") == 0) {
    fuzz_sethook(L);
    lua_pcall(L, 0, 0, 0);
    lua_sethook(L, NULL, 0, 0);
  }
  lua_close(L);
  return 0;
}
