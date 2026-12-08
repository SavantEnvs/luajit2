#!/usr/bin/env bash
#
# mayhem/test.sh — RUN this repo's OWN functional test suite (already built by mayhem/build.sh).
# exit 0 = pass. EDIT per repo. PATCH-grade oracle: after an agent patches the source, the grader
# rebuilds (build.sh) then runs this. DELETE this file if the repo has no meaningful tests.
#
# IMPORTANT:
#  * Must assert BEHAVIOR/OUTPUT, not just exit status. The oracle has to check asserted values /
#    golden-output diffs / known-answer results — so a PATCH that "fixes" a bug by making the program
#    exit(0) (or any no-op) FAILS here. Running inputs and checking only "exit 0 / didn't crash" is
#    NOT a functional test (it's trivially reward-hackable) — use the project's real assertion suite.
#  * Do NOT build here — mayhem/build.sh already compiled the test suite (with the project's normal
#    flags). This script only RUNS the pre-built tests and reports counts. If the test runner is
#    missing, that's a build.sh bug — fail loudly rather than silently rebuilding.
#  * REQUIRED OUTPUT — a CTRF (https://ctrf.io) summary so Mayhem/the PATCH grader reads the counts:
#      - writes a CTRF JSON report to ${CTRF_REPORT:-$SRC/ctrf-report.json}, and
#      - prints a one-line `CTRF {...}` marker to stdout (same JSON, compact).
#    Only `results.summary` (with tests/passed/failed/pending/skipped/other) is required.
#    Use the emit_ctrf helper below; it computes tests = passed+failed+skipped and sets the exit
#    code (0 iff failed==0). Map your framework's output to passed/failed/skipped.
set -uo pipefail
[ -n "${SOURCE_DATE_EPOCH:-}" ] || unset SOURCE_DATE_EPOCH
: "${MAYHEM_JOBS:=$(nproc)}"   # build parallelism; env-overridable, falls back to nproc (use -j"$MAYHEM_JOBS")
cd "$SRC"

# emit_ctrf <tool> <passed> <failed> [skipped] [pending] [other]
# Writes a CTRF report (file + stdout `CTRF {...}` marker) and returns non-zero iff failed>0.
emit_ctrf() {
  local tool="$1" passed="$2" failed="$3" skipped="${4:-0}" pending="${5:-0}" other="${6:-0}"
  local tests=$(( passed + failed + skipped + pending + other ))
  cat > "${CTRF_REPORT:-$SRC/ctrf-report.json}" <<JSON
{
  "results": {
    "tool": { "name": "$tool" },
    "summary": {
      "tests": $tests,
      "passed": $passed,
      "failed": $failed,
      "pending": $pending,
      "skipped": $skipped,
      "other": $other
    }
  }
}
JSON
  printf 'CTRF {"results":{"tool":{"name":"%s"},"summary":{"tests":%d,"passed":%d,"failed":%d,"pending":%d,"skipped":%d,"other":%d}}}\n' \
    "$tool" "$tests" "$passed" "$failed" "$pending" "$skipped" "$other"
  [ "$failed" -eq 0 ]
}

# 1) Upstream's own suite: t/*.t (Test::Base via t/TestLJ.pm, which runs `luajit` from PATH and
#    asserts exit code, stdout and stderr per block), run the way upstream's .travis.yml does:
#    `PATH=<prefix>/bin:$PATH prove -I. t`, against the plain luajit build.sh installed.
# 2) Known-answer scripts: mayhem/tests/*.lua, stdout+stderr diffed against the committed golden *.out.
# Each TAP assertion and each golden script is one CTRF test.
INST="$SRC/mayhem/build/plain/install"
LJ="$INST/bin/luajit"
[ -x "$LJ" ] || { echo "missing $LJ — mayhem/build.sh must build it" >&2; emit_ctrf "luajit-prove+golden" 0 1 0; exit 1; }
passed=0; failed=0

tap=$(PATH="$INST/bin:$PATH" prove -I. -v t 2>&1); prove_rc=$?
printf '%s\n' "$tap" | grep -E '^(not ok|t/.*\.t \.|Files=|Result:)' || true
tp=$(printf '%s\n' "$tap" | grep -cE '^ok [0-9]')
tf=$(printf '%s\n' "$tap" | grep -cE '^not ok [0-9]')
passed=$((passed+tp)); failed=$((failed+tf))
# A crashed/aborted .t file or a plan mismatch fails prove without a `not ok` line: count it.
if [ "$prove_rc" -ne 0 ] && [ "$tf" -eq 0 ]; then failed=$((failed+1)); echo "FAIL prove exited $prove_rc"; fi
[ "$tp" -gt 0 ] || { failed=$((failed+1)); echo "FAIL prove ran no assertions"; }
echo "prove: $tp ok, $tf not ok"

cd "$SRC/mayhem/tests"
for t in *.lua; do
  exp="${t%.lua}.out"
  if out=$("$LJ" "$t" 2>&1) && [ "$out" == "$(cat "$exp")" ]; then
    passed=$((passed+1)); echo "PASS $t"
  else
    failed=$((failed+1)); echo "FAIL $t"; diff <(printf '%s\n' "$out") "$exp" | head -20
  fi
done
cd "$SRC"
emit_ctrf "luajit-prove+golden" "$passed" "$failed" 0
