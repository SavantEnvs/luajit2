#!/usr/bin/env bash
# mayhem/build.sh — build LuaJIT (openresty/luajit2) fuzz harnesses + the functional-test luajit.
#
#  1) A plain luajit (upstream's normal flags) in a copy of the tree under mayhem/build/plain,
#     installed to mayhem/build/plain/install; used only by mayhem/test.sh as the functional oracle.
#  2) The sanitized static libluajit.a, built in-tree in src/ (so backtraces show /mayhem/src/...),
#     with ASan+UBSan, libFuzzer coverage, DWARF 3, and:
#       LUAJIT_USE_SYSMALLOC   allocations go through the harness allocator / malloc so ASan sees them
#       LUAJIT_USE_ASAN        LuaJIT's own ASan annotations
#       LUA_USE_ASSERT         LuaJIT's internal assertions (abort on a broken VM invariant)
#       LUAJIT_ENABLE_CHECKHOOK  the instruction-count hook also fires in JIT-compiled code
#     Six UBSan checks are relaxed for the library only, because each fires inside
#     luaL_openlibs/lua_close or on every parse, i.e. on EVERY input, from intentional upstream idioms:
#       shift-base        lj_buf_ruleb128(): `(b & 0x7f) << 28` on int (built-in library bytecode)
#       alignment         lib_jit.c CPU detection reads unaligned uint32_t (x86-only code)
#       pointer-overflow  lj_parse.c and others: `NULL + 0` on empty buffers
#       function          lj_gc.c frees objects through a generic `void (*)(global_State*, GCobj*)`
#       null              strref()/obj2gco() take `&((GCobj*)NULL)->field` addresses for NULL refs
#       nonnull-attribute lj_buf.h and others: memcpy(dst, NULL, 0) on empty buffers
#     ASan, LuaJIT's own assertions and every other UBSan check (shift-exponent, signed overflow,
#     float-cast-overflow, bounds, ...) stay on and halting; real NULL dereferences still SEGV.
#     Host build tools (minilua, buildvm) are built with HOST_CC and no sanitizer flags.
#  3) Each harness linked twice: libFuzzer binary + run-once *-standalone reproducer.
set -euo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH
: "${SANITIZER_FLAGS=-fsanitize=address,undefined -fno-sanitize-recover=all -fno-omit-frame-pointer}"
: "${DEBUG_FLAGS:=-g -gdwarf-3}"
: "${CC:=clang}" ; : "${CXX:=clang++}" ; : "${LIB_FUZZING_ENGINE:=-fsanitize=fuzzer}"
: "${MAYHEM_JOBS:=$(nproc)}"
: "${COVERAGE_FLAGS=}"
: "${STANDALONE_FUZZ_MAIN:?STANDALONE_FUZZ_MAIN must be set (provided by the base image)}"
cd "$SRC"

HOST_TOOLCC="${CC%% *}"   # plain compiler, no sanitizers, for minilua/buildvm
LIB_UBSAN_RELAX="-fno-sanitize=shift-base,alignment,pointer-overflow,function,null,nonnull-attribute"

# 1) Functional-test build (normal flags) in a private copy of the tree.
PLAIN="$SRC/mayhem/build/plain"
rm -rf "$PLAIN" && mkdir -p "$PLAIN"
cp -r "$SRC/Makefile" "$SRC/src" "$SRC/dynasm" "$SRC/etc" "$PLAIN/"
make -C "$PLAIN/src" clean >/dev/null
# PREFIX is compiled in as LUA_ROOT, so the installed `luajit -jv` (used by upstream's t/*.t via
# prove) finds jit/v.lua under $PLAIN/install/share. Installed under the gitignored build dir.
make -C "$PLAIN" -j"$MAYHEM_JOBS" PREFIX="$PLAIN/install" CC="$CC" HOST_CC="$HOST_TOOLCC" \
  BUILDMODE=static TARGET_CFLAGS="$COVERAGE_FLAGS" TARGET_LDFLAGS="$COVERAGE_FLAGS"
make -C "$PLAIN" install PREFIX="$PLAIN/install" >/dev/null
test -x "$PLAIN/install/bin/luajit"

# 2) Sanitized, coverage-instrumented library, in-tree. Always from clean so flag changes apply.
make -C "$SRC/src" clean >/dev/null
make -C "$SRC/src" -j"$MAYHEM_JOBS" libluajit.a CC="$CC" HOST_CC="$HOST_TOOLCC" BUILDMODE=static \
  CCDEBUG="$DEBUG_FLAGS" \
  XCFLAGS="-DLUAJIT_USE_SYSMALLOC -DLUAJIT_USE_ASAN -DLUA_USE_ASSERT -DLUAJIT_ENABLE_CHECKHOOK" \
  TARGET_CFLAGS="$SANITIZER_FLAGS ${SANITIZER_FLAGS:+$LIB_UBSAN_RELAX} $DEBUG_FLAGS -fsanitize=fuzzer-no-link" \
  TARGET_LDFLAGS="$SANITIZER_FLAGS"
LIB="$SRC/src/libluajit.a"

# 3) Harnesses.
OBJ="$SRC/mayhem/build/obj"
mkdir -p "$OBJ"
$CXX $SANITIZER_FLAGS $DEBUG_FLAGS -c "$SRC/mayhem/lsan_off.cc" -o "$OBJ/lsan_off.o"
$CC $SANITIZER_FLAGS $DEBUG_FLAGS -c "$STANDALONE_FUZZ_MAIN" -o "$OBJ/standalone_main.o"
for h in fuzz_lua_exec fuzz_lua_jit fuzz_serialize_decode fuzz_ffi_cdef fuzz_lua_load \
         fuzz_bytecode_load fuzz_string_pattern fuzz_strscan; do
  $CC $SANITIZER_FLAGS $DEBUG_FLAGS -fsanitize=fuzzer-no-link -I"$SRC/src" \
    -c "$SRC/mayhem/harnesses/$h.c" -o "$OBJ/$h.o"
  $CXX $SANITIZER_FLAGS $DEBUG_FLAGS $LIB_FUZZING_ENGINE "$OBJ/$h.o" "$OBJ/lsan_off.o" \
    "$LIB" -lm -ldl -o "$SRC/$h"
  $CXX $SANITIZER_FLAGS $DEBUG_FLAGS "$OBJ/standalone_main.o" "$OBJ/$h.o" "$OBJ/lsan_off.o" \
    "$LIB" -lm -ldl -o "$SRC/$h-standalone"
done
