#!/usr/bin/env bash
# Observation of row 2.2-#34: `!(ref) := 5;` is a parse error at its own line.
# Arguments: the compiler, an empty directory to work in. Run from the root of the repository.
zustral=$1 work=$2
cp "$(dirname "$0")/programs/dereference-on-the-left-side-of-an-assignment/Test.zum" "$work"
cd "$work"
"$zustral" compile Test.zum --entrypoint=Test:main --target-type=c --output=out.c > output 2>&1 && { echo "the program compiles"; exit 1; }
grep -qF "Error during parse." output || { echo "another error"; exit 1; }
grep -qF "From: line 4, column" output || { echo "the error is not at the line of the assignment"; exit 1; }
