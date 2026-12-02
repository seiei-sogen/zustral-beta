#!/usr/bin/env bash
# Observation of row 1-#194: `--output=~` and `--output=$HOME` make files of those names.
# Arguments: the compiler, an empty directory to work in. Run from the root of the repository.
zustral=$1 work=$2
cp test-programs/cli/059-output-path-with-shell-characters-issue-194/Hello.zum "$work"
cd "$work"
"$zustral" compile Hello.zum --entrypoint=Hello:main '--output=~' > output 2>&1 || { echo "the compiler failed with --output=~"; exit 1; }
"$zustral" compile Hello.zum --entrypoint=Hello:main '--output=$HOME' > output 2>&1 || { echo "the compiler failed with --output=\$HOME"; exit 1; }
[[ -f '~' && -f '$HOME' ]] || { echo "the files named ~ and \$HOME are not there"; exit 1; }
