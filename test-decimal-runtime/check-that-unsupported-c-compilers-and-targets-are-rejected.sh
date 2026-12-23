#!/usr/bin/env bash
# Compiles the check of the supported environment (docs/decimal.md, section 2) with each C
# compiler and target. A supported one accepts it. An unsupported one stops, and its first
# error is the wording of the check.
#   nix-shell --arg withClang16ForChecksThatCompileCWithClang true --command 'test-decimal-runtime/check-that-unsupported-c-compilers-and-targets-are-rejected.sh'
set -uo pipefail
cd "$(dirname "$0")/.."
source test-decimal-runtime/stop-unless-clang-is-the-one-of-nix.sh

WORDING="Zustral supports gcc 5 or later, and clang except on its MSVC-compatible targets, and only targets that have __int128."
failed=0

expect() { # accepted|rejected file compiler-and-flags...
  local expected=$1 file=$2 errors actual
  shift 2
  if errors=$("$@" -fsyntax-only -w "$file" 2>&1); then
    actual=accepted
  elif [[ $(grep -m 1 error <<< "$errors") == *"$WORDING"* ]]; then
    actual=rejected
  else
    actual="another error: $(head -n 1 <<< "$errors")"
  fi
  if [[ $actual == "$expected" ]]; then echo "ok    $actual  $* $file"; else echo "FAIL  $* $file: expected $expected, got $actual"; failed=1; fi
}

# The check alone: with a libc header after it, nix has no headers for the other targets.
check=lib/check-that-the-c-compiler-and-target-are-supported.h
expect accepted $check gcc
expect accepted $check clang
# clang always says that it is gcc 4.
expect accepted $check clang -U__GNUC__ -D__GNUC__=4
for target in aarch64-linux-gnu x86_64-apple-darwin aarch64-apple-darwin riscv64-linux-gnu s390x-linux-gnu x86_64-w64-mingw32 wasm32; do
  expect accepted $check clang --target=$target
done
expect rejected $check gcc -m32
# There is no gcc before 5 here, so gcc is told to say that it is gcc 4.
expect rejected $check gcc -U__GNUC__ -D__GNUC__=4
for target in i386-linux-gnu arm-linux-gnueabihf; do expect rejected $check clang --target=$target; done
# The wrapper of nix adds -fPIC, which these targets do not have.
for target in x86_64-pc-windows-msvc aarch64-pc-windows-msvc; do expect rejected $check clang --target=$target -fno-pic; done

# The check stands before everything else in each test program of the runtime.
comparison=test-decimal-runtime/compare-with-exact-arithmetic
for test_program in "$comparison"/operations/*.c; do
  expect rejected "$test_program" gcc -m32 -I lib -I "$comparison"
done

exit "$failed"
