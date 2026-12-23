#!/usr/bin/env bash
# Checks with CBMC, for every input the compiler can pass, that the Decimal runtime
# never wraps a 128-bit or 64-bit intermediate, never runs into C undefined behaviour,
# and returns only coefficients that fit the result precision. What it covers and how
# to read a failure: .claude/skills/verify-decimal-runtime-128-bit-headroom/SKILL.md.
#
# CBMC comes from shell.nix, so run it inside nix-shell:
#   nix-shell --command 'tools/formal-verification/decimal-runtime-128-bit-headroom/check-decimal-runtime-headroom.sh'
# Options:
#   --runtime <dir>  the directory of the runtime (default: lib/decimal-runtime)
#   --mutants        also break the runtime on purpose, once per mutant in mutants/, and
#                    require the harness of the mutant to fail
#   --keep           keep the CBMC logs and print where they are
set -uo pipefail

headroom_check_directory=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
repository_root=$(cd "$headroom_check_directory/../../.." && pwd)
runtime=$repository_root/lib/decimal-runtime
run_mutants=0 keep=0
while (($#)); do
  case $1 in
    --runtime) runtime=$(cd "$2" && pwd); shift 2 ;;
    --mutants) run_mutants=1; shift ;;
    --keep) keep=1; shift ;;
    *) echo "unknown argument: $1" >&2; exit 2 ;;
  esac
done
for tool in cbmc goto-cc goto-instrument python3; do
  command -v "$tool" > /dev/null || { echo "$tool is not on PATH; run this inside nix-shell" >&2; exit 2; }
done

HARNESSES=("$headroom_check_directory"/harnesses/*.c)
HARNESSES=("${HARNESSES[@]##*/}")
HARNESSES=("${HARNESSES[@]%.c}")
CHECKS=(--bounds-check --pointer-check --div-by-zero-check --signed-overflow-check
        --unsigned-overflow-check --undefined-shift-check)

temporary_work_directory=$(mktemp -d)
if ((keep)); then echo "logs: $temporary_work_directory"; else trap 'rm -rf "$temporary_work_directory"' EXIT; fi
# Background jobs ignore SIGINT in a script, so stop the CBMC runs ourselves.
trap 'trap - INT TERM; kill 0; exit 130' INT TERM

# add_loop_invariants <include dir>: rewrites the long division and the Float64 conversions of
# <include dir>/decimal-runtime.
add_loop_invariants() {
  local division=$1/decimal-runtime/arithmetic/divide.h
  python3 "$headroom_check_directory/inject-long-division-loop-invariant.py" "$division" > "$1/divide.h" &&
  mv "$1/divide.h" "$division" &&
  python3 "$headroom_check_directory/inject-float64-conversion-loop-invariants.py" "$1/decimal-runtime"
}

copy_runtime_into() { mkdir -p "$1" && cp -r "$runtime" "$1/decimal-runtime"; }

# verify_harness <include dir> <harness> <log prefix>: 0 when CBMC proves every property.
# au_decimal_power_of_ten is unrolled before the invariants are applied, because
# au_decimal_divide calls it inside its digit loop.
verify_harness() {
  {
    goto-cc -I "$1" "$headroom_check_directory/harnesses/$2.c" -o "$3.source.gb" &&
      goto-instrument --unwindset au_decimal_power_of_ten.0:40 --unwinding-assertions "$3.source.gb" "$3.unrolled.gb" &&
      goto-instrument --apply-loop-contracts "$3.unrolled.gb" "$3.gb" &&
      cbmc "$3.gb" --unwind 41 --unwinding-assertions "${CHECKS[@]}"
  } > "$3.log" 2>&1 && grep -q '^VERIFICATION SUCCESSFUL$' "$3.log"
}

# The failed properties of a log, one per line, with the line of the runtime they guard.
failed_properties() {
  grep -E '^\[.*\] .*FAILURE$' "$1" | sed 's/^/    /'
}

copy_runtime_into "$temporary_work_directory/include" && add_loop_invariants "$temporary_work_directory/include" || exit 1
echo "== CBMC on $runtime"
for harness in "${HARNESSES[@]}"; do
  ( start=$SECONDS
    if verify_harness "$temporary_work_directory/include" "$harness" "$temporary_work_directory/$harness"; then status=verified; else status=FAILED; fi
    echo "$status $harness $((SECONDS - start))s" > "$temporary_work_directory/$harness.status" ) &
  while (($(jobs -rp | wc -l) >= $(nproc))); do wait -n; done
done
wait

failed=0
for harness in "${HARNESSES[@]}"; do
  cat "$temporary_work_directory/$harness.status" 2>/dev/null || echo "FAILED $harness: stopped before writing its status"
  if ! grep -q '^verified' "$temporary_work_directory/$harness.status" 2>/dev/null; then
    failed=$((failed + 1))
    failed_properties "$temporary_work_directory/$harness.log"
    # No failed property: CBMC or a step before it stopped. Show how it ended.
    grep -qE 'FAILURE$' "$temporary_work_directory/$harness.log" || tail -n 5 "$temporary_work_directory/$harness.log" | sed 's/^/    /'
  fi
done

# mutant <name> <file> <fragment> <replacement>, called from mutants/<harness>.sh: replaces one
# fragment of a file of the runtime, and the harness must then fail.
caught=0 missed=0
mutant() {
  local mutant_directory=$temporary_work_directory/mutant-$1
  copy_runtime_into "$mutant_directory"
  if ! python3 - "$mutant_directory/decimal-runtime/$2" "$3" "$4" <<'PY'
import sys
path, old, new = sys.argv[1:]
source = open(path).read()
if source.count(old) != 1: sys.exit(1)
open(path, "w").write(source.replace(old, new))
PY
  then
    echo "mutant $1: fragment not found exactly once in $2"; missed=$((missed + 1)); return
  fi
  if add_loop_invariants "$mutant_directory" && verify_harness "$mutant_directory" "$harness" "$mutant_directory/$harness"; then
    echo "mutant $1: NOT detected by $harness"; missed=$((missed + 1))
  elif grep -qE 'FAILURE$' "$mutant_directory/$harness.log" 2>/dev/null; then
    echo "mutant $1: detected by $harness"; caught=$((caught + 1))
    failed_properties "$mutant_directory/$harness.log" | head -3
  else
    # A mutant that does not compile, or that stops CBMC, has not shown that the check catches it.
    echo "mutant $1: $harness stopped before checking a property"; missed=$((missed + 1))
    tail -n 5 "$mutant_directory/$harness.log" 2>/dev/null | sed 's/^/    /'
  fi
}

if ((run_mutants)); then
  echo "== mutants: each must make its harness fail"
  for harness in "${HARNESSES[@]}"; do
    mutants_of_harness=$headroom_check_directory/mutants/$harness.sh
    [[ -e $mutants_of_harness ]] || { echo "$harness has no mutant: $mutants_of_harness"; missed=$((missed + 1)); continue; }
    source "$mutants_of_harness"
  done
  echo "mutants detected $caught / not detected $missed"
  failed=$((failed + missed))
fi

((failed == 0)) && echo "all checks as expected"
((failed == 0))
