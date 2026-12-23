#!/usr/bin/env bash
# Runs the end-to-end suite with clang 16 of the pinned nixpkgs (issue #243). The generated C
# compiles with gcc and with clang (docs/decimal.md, section 2). Run it in the shell that has it:
#   nix-shell --arg withClang16ForChecksThatCompileCWithClang true --command 'test-programs/run-the-end-to-end-suite-with-the-clang-16-of-nix.sh'
set -euo pipefail
cd "$(dirname "$0")/.."

# A clang from outside /nix/store/ fails the run: its version is not pinned. nix-shell ignores a
# misspelled argument, and the clang of the system is then the first in PATH (issue #68).
clang=$(command -v clang) || { echo "no clang in PATH"; exit 1; }
[[ $clang == /nix/store/* ]] || { echo "the clang in PATH is not from nix: $clang"; exit 1; }
"$clang" --version | head -1

# A runner.py that ignores CC would run the suite with gcc, and pass. So CC names a script that
# leaves a mark and runs clang, and the mark must be there after the suite.
work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
printf '#!/bin/sh\n: > "%s/clang-was-called"\nexec "%s" "$@"\n' "$work" "$clang" > "$work/clang"
chmod +x "$work/clang"
CC=$work/clang python3 test-programs/runner.py
[[ -e $work/clang-was-called ]] || { echo "runner.py did not call the C compiler that CC names"; exit 1; }
