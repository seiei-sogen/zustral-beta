#!/usr/bin/env bash
# Observation of row 5.0-2: in the generated C, the literal on the right side of `x := 20;` has a cast.
# Arguments: the compiler, an empty directory to work in. Run from the root of the repository.
zustral=$1 work=$2
cp "$(dirname "$0")/programs/assignment-of-a-literal-and-a-for-with-literal-bounds/Test.zum" "$work"
cd "$work"
"$zustral" compile Test.zum --entrypoint=Test:main --target-type=c --output=out.c > output 2>&1 || { echo "the compiler failed"; exit 1; }
# The compiler numbers its temporaries, and the number moves when a builtin module changes.
grep -qE '^ +au_int32_t _t[0-9]+ = \(\(au_int32_t\) 20\);$' out.c || { echo "no cast on the literal 20"; exit 1; }
