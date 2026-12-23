#!/usr/bin/env bash
# On aarch64, clang turns some checked 128-bit multiplications into calls of __muloti4, which
# libgcc does not have, so the program would not link (issue #68). x86-64 does not show it.
# Compiles every file of the Decimal runtime for aarch64 and looks for the call.
#   nix-shell --arg withClang16ForChecksThatCompileCWithClang true --command 'test-decimal-runtime/check-that-clang-calls-no-muloti4-on-aarch64.sh'
set -euo pipefail
cd "$(dirname "$0")/.."
source test-decimal-runtime/stop-unless-clang-is-the-one-of-nix.sh

# -nostdinc: the runtime includes no header of libc.
assembly_for_aarch64() { clang --target=aarch64-linux-gnu -fwrapv -O1 -nostdinc -S -o - -x c -; }

checked_multiplication='int f(__int128 a, __int128 b, __int128 *r) { return __builtin_mul_overflow(a, b, r); }'
[[ $(assembly_for_aarch64 <<< "$checked_multiplication") == *__muloti4* ]] ||
  { echo "this clang calls no __muloti4 for a checked multiplication either, so this check shows nothing"; exit 1; }

runtime=$(find lib/decimal-runtime -name '*.h' -printf '#include "%p"\n' | assembly_for_aarch64)
[[ $runtime == *au_decimal_multiply* ]] || { echo "the assembly does not hold the runtime"; exit 1; }
if grep __muloti4 <<< "$runtime"; then exit 1; fi
echo "ok: the Decimal runtime calls no __muloti4 on aarch64"
