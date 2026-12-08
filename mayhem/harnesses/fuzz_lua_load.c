/* Lua lexer + parser + bytecode emitter (lj_lex.c, lj_parse.c), then the bytecode writer
 * (lj_bcwrite.c via lua_dump) and reader (lj_bcread.c) on the parser's own output.
 * Nothing is executed. */
#include "fuzz_common.h"

typedef struct { char *p; size_t n, cap; } Dump;

static int dump_writer(lua_State *L, const void *p, size_t sz, void *ud)
{
  Dump *d = (Dump *)ud;
  (void)L;
  if (d->n + sz > d->cap) {
    size_t cap = (d->n + sz) * 2;
    char *np = (char *)realloc(d->p, cap);
    if (!np) return 1;
    d->p = np; d->cap = cap;
  }
  memcpy(d->p + d->n, p, sz);
  d->n += sz;
  return 0;
}

int LLVMFuzzerTestOneInput(const uint8_t *data, size_t size)
{
  lua_State *L = fuzz_newstate();
  if (luaL_loadbufferx(L, (const char *)data, size, "=fuzz", "t") == 0) {
    Dump d = { NULL, 0, 0 };
    if (lua_dump(L, dump_writer, &d) == 0 && d.n)
      luaL_loadbufferx(L, d.p, d.n, "=dump", "b");
    free(d.p);
  }
  lua_close(L);
  return 0;
}
