#!/usr/bin/env bash
# Observation of row 5.0-5: in the generated C, the literal bounds of `for i from 0 to 3` have no cast to size_t.
# Arguments: the compiler, an empty directory to work in. Run from the root of the repository.
zustral=$1 work=$2
cp "$(dirname "$0")/programs/assignment-of-a-literal-and-a-for-with-literal-bounds/Test.zum" "$work"
cd "$work"
"$zustral" compile Test.zum --entrypoint=Test:main --target-type=c --output=out.c > output 2>&1 || { echo "the compiler failed"; exit 1; }
# A builtin module also holds a line `au_index_t _tN = 0;`. Only the line right before the upper bound is the lower bound of this `for`.
bounds=$(grep -B1 -E '^ +au_index_t _t[0-9]+ = 3;$' out.c)
[[ $(wc -l <<< "$bounds") -eq 2 ]] || { echo "the upper bound is not the plain literal 3, once"; exit 1; }
grep -qE '^ +au_index_t _t[0-9]+ = 0;$' <<< "$(head -1 <<< "$bounds")" || { echo "the lower bound is not the plain literal 0"; exit 1; }
