/*
 * Shared setup for the LuaJIT fuzz harnesses (mayhem/harnesses/fuzz_*.c).
 *
 * Every input gets a FRESH lua_State (nothing carries over between inputs: ffi.cdef
 * declarations, globals, the JIT trace cache and the allocator budget are all per state).
 * The state uses a capped allocator so a script that builds huge tables gets LuaJIT's own
 * "not enough memory" error instead of exhausting the fuzzer's RSS limit.
 *
 * For targets that execute Lua, a deterministic instruction-count hook raises a Lua error
 * once a budget of VM instructions is used up (a script language can legitimately loop
 * forever; that is not a bug). It counts instructions, not wall-clock time. The library is
 * built with -DLUAJIT_ENABLE_CHECKHOOK so the hook also fires inside JIT-compiled traces.
 */
#ifndef FUZZ_COMMON_H
#define FUZZ_COMMON_H

#include <stddef.h>
#include <stdint.h>
#include <stdlib.h>
#include <string.h>

#include "lua.h"
#include "lauxlib.h"
#include "lualib.h"
#include "luajit.h"

#define FUZZ_MEM_LIMIT ((size_t)128 << 20)   /* 128 MiB of Lua heap per input */
#define FUZZ_HOOK_EVERY 1000                  /* hook granularity (VM instructions) */
#define FUZZ_HOOK_BUDGET 200                  /* x FUZZ_HOOK_EVERY instructions per input */

typedef struct { size_t used; int hooks; } FuzzState;
static FuzzState fuzz_st;

static void *fuzz_alloc(void *ud, void *ptr, size_t osize, size_t nsize)
{
  FuzzState *st = (FuzzState *)ud;
  if (nsize == 0) {
    free(ptr);
    st->used -= (ptr ? osize : 0);
    return NULL;
  }
  if (nsize > (ptr ? osize : 0) &&
      st->used - (ptr ? osize : 0) + nsize > FUZZ_MEM_LIMIT)
    return NULL;  /* LuaJIT turns this into a catchable memory error. */
  void *np = realloc(ptr, nsize);
  if (np) st->used = st->used - (ptr ? osize : 0) + nsize;
  return np;
}

static void fuzz_hook(lua_State *L, lua_Debug *ar)
{
  (void)ar;
  if (++fuzz_st.hooks > FUZZ_HOOK_BUDGET)
    luaL_error(L, "fuzz: instruction budget exhausted");
}

/* Lua run once per state to remove everything that touches the host (files, processes,
 * dynamic loading, the debug library, FFI) and to force text mode on load()/loadstring()
 * so an input cannot execute crafted bytecode (LuaJIT does not verify bytecode by design). */
static const char fuzz_sandbox_lua[] =
  "local _load = load\n"
  "load = function(c, n, m, e) return _load(c, n, 't', e) end\n"
  "loadstring = function(s, n) return _load(s, n, 't') end\n"
  "io = nil; package = nil; require = nil; debug = nil; ffi = nil\n"
  "dofile = nil; loadfile = nil; print = nil; module = nil\n"
  "os.execute = nil; os.exit = nil; os.remove = nil; os.rename = nil\n"
  "os.tmpname = nil; os.getenv = nil; os.setlocale = nil\n"
  "if jit then jit.attach = nil end\n";

static lua_State *fuzz_newstate(void)
{
  memset(&fuzz_st, 0, sizeof(fuzz_st));
  lua_State *L = lua_newstate(fuzz_alloc, &fuzz_st);
  if (!L) abort();  /* cannot happen with a fresh 128 MiB budget */
  luaL_openlibs(L);
  return L;
}

/* Run a trusted setup chunk; abort if it fails (that is a harness bug, not an input bug). */
static void fuzz_setup(lua_State *L, const char *chunk)
{
  if (luaL_loadbuffer(L, chunk, strlen(chunk), "=setup") || lua_pcall(L, 0, 0, 0))
    abort();
}

static void fuzz_sandbox(lua_State *L)
{
  /* string.buffer and ffi are loaded via require; the sandbox removed require/package, and
   * _PRELOAD is dropped too. registry._LOADED is deliberately LEFT IN PLACE (Lua code cannot
   * reach the registry: no debug library, no C API): a 1LL/1ULL/1i literal makes the lexer
   * load the ffi module lazily (ctype_loadffi -> luaopen_ffi, lj_ctype.h), and the module,
   * the only reference to cts->miscmap, is rooted solely by ffi_register_module storing it
   * in registry._LOADED. Removing _LOADED left miscmap unreferenced, so the GC freed it while
   * cdata arithmetic still read it (a harness-made use-after-free in lj_ctype_meta). */
  fuzz_setup(L, fuzz_sandbox_lua);
  lua_pushnil(L); lua_setfield(L, LUA_REGISTRYINDEX, "_PRELOAD");
}

static void fuzz_sethook(lua_State *L)
{
  fuzz_st.hooks = 0;
  lua_sethook(L, fuzz_hook, LUA_MASKCOUNT, FUZZ_HOOK_EVERY);
}

#endif
