#!/usr/bin/env bash
# Observation of row 5.0-3: `-n` is a type error for a value of the type Index and of the type ByteSize.
# Arguments: the compiler, an empty directory to work in. Run from the root of the repository.
zustral=$1 work=$2
programs=$(cd "$(dirname "$0")/programs" && pwd)
for program in index:Index byte-size:ByteSize; do
  cp "$programs/negation-of-${program%%:*}/Test.zum" "$work"
  (cd "$work" && "$zustral" compile Test.zum --entrypoint=Test:main --target-type=c --output=out.c > output 2>&1) && { echo "-n compiles for ${program##*:}"; exit 1; }
  grep -qF "can be negated, but this value has the type \`${program##*:}\`" "$work/output" || { echo "another error for ${program##*:}"; exit 1; }
done
