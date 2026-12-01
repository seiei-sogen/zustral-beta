#!/usr/bin/env bash
# Reruns the observations that fix-plan.adoc cites (issue #68). Throwaway probes, not production code.
#   reproduce-the-observations-of-this-plan.sh [c-compiler ...]      default: gcc clang
# Environment:
#   OBSERVATIONS  the numbers of the observations to rerun (default: "1 2 3 4 5").
#                 Observations 3 and 4 describe glibc and the targets of the Ubuntu gcc and clang;
#                 inside the nix shell, rerun "1 2 5".
# Writes nothing into the working tree. Exits 1 when an observation differs from the plan.
set -uo pipefail

HERE=$(cd "$(dirname "${BASH_SOURCE[0]}")" && pwd)
RUNTIME=$(cd "$HERE/../../../research/decimal-prototype/runtime" && pwd)
COMPILERS=("$@")
((${#COMPILERS[@]})) || COMPILERS=(gcc clang)
# Traps instead of calling the UBSan runtime library, which some clang installations lack.
# gcc 12 does not know the newer spelling -fsanitize-trap=undefined.
TRAPPING_SANITIZER="-fsanitize=undefined -fsanitize-undefined-trap-on-error"
# The compiler wrappers of nix add -fno-strict-overflow, which defines signed overflow as
# wrapping and so hides it from the sanitizer. -fstrict-overflow after it brings the check back.
SANITIZER_FLAGS="$TRAPPING_SANITIZER -fstrict-overflow"
T=$(mktemp -d)
trap 'rm -rf "$T"' EXIT
differs=0
wanted() { [[ " ${OBSERVATIONS:-1 2 3 4 5} " == *" $1 "* ]]; }
expect() { # description actual expected
  [[ $2 == "$3" ]] || { echo "DIFFERS: $1: got [$2], expected [$3]"; differs=1; }
}

# A copy of a runtime directory whose decimal.c has one fragment replaced.
runtime_with() { # new-directory runtime-directory old new
  mkdir -p "$1"
  cp "$2/decimal.h" "$2/harness.c" "$1/"
  python3 - "$2/decimal.c" "$3" "$4" > "$1/decimal.c" <<'PY' || { echo "DIFFERS: $1: fragment not found exactly once"; differs=1; }
import sys
source, old, new = open(sys.argv[1]).read(), sys.argv[2], sys.argv[3]
sys.exit(1) if source.count(old) != 1 else sys.stdout.write(source.replace(old, new))
PY
}
STRTOD_CONVERSION='double zd_to_double(au_decimal_t x, int s) {
  extern double strtod(const char *text, char **end);
  char buf[48];
  zd_format(x, s, buf);
  return strtod(buf, 0);
}'

if wanted 1; then
echo "== 1. the prototype's differential test and its nine mutants, with each compiler"
sed -e "s|^HERE=.*|HERE=$RUNTIME|" \
    -e "s|^cc -O1 -Wall -Wextra -fsanitize=undefined -fno-sanitize-recover=undefined|\${CC} -O1 -Wall -Wextra $SANITIZER_FLAGS|" \
    -e 's|^  cc -O1 -w|  ${CC} -O1 -w|' "$RUNTIME/run.sh" > "$T/run-with-chosen-compiler.sh"
expect "run.sh has two compiler invocations to replace" "$(grep -c '\${CC} -O1' "$T/run-with-chosen-compiler.sh")" 2
for cc in "${COMPILERS[@]}"; do
  echo "-- $($cc --version | head -n 1)"
  CC=$cc bash "$T/run-with-chosen-compiler.sh" > "$T/run.log" 2>&1
  grep -E '^(match|mutants)' "$T/run.log"
  expect "$cc: differential test" "$(grep '^match' "$T/run.log")" "match 276642 / mismatch 0"
  expect "$cc: mutants" "$(grep '^mutants' "$T/run.log")" "mutants detected 9 / not detected 0"
done
fi

if wanted 2; then
echo "== 2. an addition that wraps: the sanitizer stops the harness (signal 4), the comparison alone does not notice"
runtime_with "$T/wrapping-add" "$RUNTIME" 'if (__builtin_add_overflow(a, b, &r)) return 0;' 'r = a + b;'
for cc in "${COMPILERS[@]}"; do
  $cc -O1 -w $SANITIZER_FLAGS -o "$T/wrapping-add/sanitized" "$T/wrapping-add/harness.c"
  $cc -O1 -w $TRAPPING_SANITIZER -o "$T/wrapping-add/no-strict-overflow" "$T/wrapping-add/harness.c"
  $cc -O1 -w -o "$T/wrapping-add/plain" "$T/wrapping-add/harness.c"
  sanitized=$(python3 "$RUNTIME/check.py" "$T/wrapping-add/sanitized" | tail -n 1)
  no_strict_overflow=$(python3 "$RUNTIME/check.py" "$T/wrapping-add/no-strict-overflow" | tail -n 1)
  plain=$(python3 "$RUNTIME/check.py" "$T/wrapping-add/plain" | tail -n 1)
  echo "-- $cc: with the sanitizer [$sanitized], without -fstrict-overflow [$no_strict_overflow], without the sanitizer [$plain]"
  expect "$cc: sanitizer stops the harness" "${sanitized%%:*}" "harness exited with -4"
  if [[ " ${NIX_HARDENING_ENABLE:-} " == *" strictoverflow "* ]]; then
    expect "$cc: the nix wrapper hides the wrap from the sanitizer" "$no_strict_overflow" "match 276642 / mismatch 0"
  else
    expect "$cc: no wrapper, so -fstrict-overflow is not needed" "${no_strict_overflow%%:*}" "harness exited with -4"
  fi
  expect "$cc: comparison alone" "$plain" "match 276642 / mismatch 0"
done
fi

if wanted 3; then
echo "== 3. the prototype's conversion to Float64 (libc strtod) under each floating-point rounding mode"
"${COMPILERS[0]}" -O1 -w -frounding-math -I"$RUNTIME" -o "$T/strtod-modes" "$HERE/print-float64-conversions-under-each-rounding-mode.c" -lm
"$T/strtod-modes" | tee "$T/strtod-modes.txt"
expect "strtod follows the rounding mode" "$(awk '{print $4}' "$T/strtod-modes.txt" | sort -u | wc -l)" 2
fi

if wanted 4; then
echo "== 4. the candidate check of the supported environment, on each target"
printf '#include "%s"\n#include "decimal.h"\nunsigned char au_abort_internal(const char *message);\nstatic void zd_write_line(const char *text);\n#include "decimal.c"\n' \
  "$HERE/candidate-check-of-supported-environment.h" > "$T/guarded.c"
target() { # expected compiler-and-flags...
  local expected=$1 actual=accepted first
  shift
  first=$("$@" -fsyntax-only -w -I"$RUNTIME" "$T/guarded.c" 2>&1 | grep -m 1 error) && actual=other-error
  [[ $first == *"Zustral supports gcc 5 or later, and clang except on its MSVC-compatible targets"* ]] && actual=rejected
  printf '%-9s %s\n' "$actual" "$*"
  expect "$*" "$actual" "$expected"
}
target accepted gcc
target rejected gcc -m32
# No gcc before 5 is installed here: tell gcc to say that it is gcc 4. clang always says 4.
target rejected gcc -U__GNUC__ -D__GNUC__=4
target accepted clang
target accepted clang -U__GNUC__ -D__GNUC__=4
for t in aarch64-linux-gnu x86_64-apple-darwin aarch64-apple-darwin riscv64-linux-gnu s390x-linux-gnu x86_64-w64-mingw32 wasm32; do target accepted clang --target=$t; done
for t in i386-linux-gnu arm-linux-gnueabihf x86_64-pc-windows-msvc aarch64-pc-windows-msvc; do target rejected clang --target=$t; done
echo "-- without the check, gcc -m32 says: $(printf '#include "decimal.h"\n' | gcc -m32 -fsyntax-only -I"$RUNTIME" -x c - 2>&1 | grep -m 1 error | sed 's|.*error: ||')"
echo "-- on aarch64, clang calls for a checked 128-bit multiplication: $(printf 'typedef __int128 i;\ni checked_mul(i a, i b) { i r; if (__builtin_mul_overflow(a, b, &r)) return 0; return r; }\n' | clang --target=aarch64-linux-gnu -O1 -fwrapv -S -x c - -o - 2>/dev/null | grep -o '__muloti4' | head -n 1)"
echo "-- on the MSVC target, clang calls for a 128-bit division: $(printf 'unsigned __int128 f(unsigned __int128 a, unsigned __int128 b) { return a / b; }\n' | clang --target=x86_64-pc-windows-msvc -O1 -S -x c - -o - 2>/dev/null | grep -o '__udivti3' | head -n 1)"
fi

if wanted 5; then
echo "== 5. the candidate conversion to Float64 with integers only"
runtime_with "$T/integers-only" "$RUNTIME" "$STRTOD_CONVERSION" "$(sed '1,/^   arithmetic/d' "$HERE/candidate-nearest-float64-with-integers-only.c")"
for cc in "${COMPILERS[@]}"; do
  $cc -O1 -Wall -Wextra $SANITIZER_FLAGS -o "$T/integers-only/harness" "$T/integers-only/harness.c"
  python3 "$RUNTIME/check.py" "$T/integers-only/harness" > "$T/integers-only.log"
  echo "-- $cc: $(grep '^todouble' "$T/integers-only.log"); $(tail -n 1 "$T/integers-only.log")"
  expect "$cc: candidate conversion" "$(tail -n 1 "$T/integers-only.log")" "match 276642 / mismatch 0"
done
"${COMPILERS[0]}" -O1 -w -frounding-math -I"$T/integers-only" -o "$T/integer-modes" "$HERE/print-float64-conversions-under-each-rounding-mode.c" -lm
"$T/integer-modes" | tee "$T/integer-modes.txt"
expect "the candidate ignores the rounding mode" "$(awk '{print $4, $7}' "$T/integer-modes.txt" | sort -u)" "3fb999999999999a bfb999999999999a"
echo "-- mutants of the candidate, against the prototype's 20000 todouble cases"
candidate_mutant() { # name old new
  runtime_with "$T/$1" "$T/integers-only" "$2" "$3"
  "${COMPILERS[0]}" -O1 -w -o "$T/$1/harness" "$T/$1/harness.c"
  local line
  line=$(python3 "$RUNTIME/check.py" "$T/$1/harness" | grep '^todouble')
  echo "$1: ${line##*, }"
  [[ $line == *mismatches && $line != *", 0 mismatches" ]] || { echo "DIFFERS: mutant $1 is not detected"; differs=1; }
}
candidate_mutant tie-to-odd-significand '(sticky || (m & 1))' '(sticky || !(m & 1))'
candidate_mutant half-ignores-lower-bits 'if ((q & 1) && (sticky || (m & 1))) m++;' 'if ((q & 1) && (m & 1)) m++;'
candidate_mutant shifted-out-bits-ignored 'sticky |= (int)(q & 1); q >>= 1;' 'q >>= 1;'
candidate_mutant remainder-ignored 'sticky |= r != 0;' ''
candidate_mutant carry-into-next-power-of-two-ignored 'if (m >> 53) { m >>= 1; e++; }' ''
fi

((differs == 0)) && echo "all observations as the plan says" || echo "SOME OBSERVATIONS DIFFER"
exit "$differs"
