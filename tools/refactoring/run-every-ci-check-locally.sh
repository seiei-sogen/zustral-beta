#!/usr/bin/env bash
# Runs, in order, every check that .github/workflows/build-and-test.yml runs, and prints one
# line per check: its exit status and its time. Exits 1 if any check failed.
#
# Run it inside the nix shell, from the root of the repository:
#   nix-shell --command 'tools/refactoring/run-every-ci-check-locally.sh'
# The output of each check is kept in $ZUSTRAL_CI_CHECK_LOG_DIR (default: a new temporary directory).
# The checks with clang enter a second nix shell, with clang 16 (shell.nix). The first time, that
# shell fetches clang 16.
#
# The equivalence check with the base branch is not here: it compares two commits, and a bug
# fix differs on purpose. The comparison of the plan with the open issues is not here either:
# those change without a commit, and it only warns.

set -uo pipefail
cd "$(dirname "$0")/../.."

LOG_DIR=${ZUSTRAL_CI_CHECK_LOG_DIR:-$(mktemp -d)}
mkdir -p "$LOG_DIR"
failed=0

run_one_check() {
  local name=$1; shift
  local started=$SECONDS
  if "$@" > "$LOG_DIR/$name.log" 2>&1; then
    echo "ok    $name ($((SECONDS - started))s)"
  else
    echo "FAIL  $name ($((SECONDS - started))s)  $LOG_DIR/$name.log"
    failed=1
  fi
}

run_one_check make                       make
run_one_check make-test                  make test
run_one_check end-to-end                 python3 test-programs/runner.py
run_one_check end-to-end-with-clang      nix-shell --arg withClang16ForChecksThatCompileCWithClang true --command test-programs/run-the-end-to-end-suite-with-the-clang-16-of-nix.sh
run_one_check command-line               python3 test-programs/cli-runner.py
run_one_check metrics-equal-the-record   tools/refactoring/measure.sh
run_one_check no-unused-exports          tools/refactoring/unused-exports.sh
run_one_check every-message-has-a-test   python3 tools/refactoring/unpinned-messages.py
run_one_check no-error-escapes-a-stage   python3 tools/refactoring/escape-check.py
run_one_check only-environment-makes-ids python3 tools/refactoring/id-makers.py
run_one_check every-wording-is-shown     tools/refactoring/coverage.sh --messages
run_one_check every-line-is-executed     tools/refactoring/coverage.sh --unexecuted --check
run_one_check examples                   bash run-examples.sh
run_one_check stdlib-build               bash -c 'make -C standard clean && make -C standard'
run_one_check stdlib-test                ./standard/test_bin

# The checks of the Decimal runtime (lib/decimal-runtime/).
in_shell_with_clang() { nix-shell --arg withClang16ForChecksThatCompileCWithClang true --command "$1"; }
COMPARE_DECIMAL="python3 test-decimal-runtime/compare-with-exact-arithmetic/compare-every-operation-and-its-mutants.py"
run_one_check unsupported-c-is-rejected  in_shell_with_clang test-decimal-runtime/check-that-unsupported-c-compilers-and-targets-are-rejected.sh
run_one_check decimal-calls-no-muloti4   in_shell_with_clang test-decimal-runtime/check-that-clang-calls-no-muloti4-on-aarch64.sh
run_one_check decimal-with-gcc           env CC=gcc $COMPARE_DECIMAL
run_one_check decimal-with-clang         in_shell_with_clang "CC=clang $COMPARE_DECIMAL"

# docs/decimal.md, compared with what can be computed and with the end-to-end tests.
run_one_check decimal-tables-are-right   python3 docs/check-decimal-tables.py
run_one_check decimal-errors-have-tests  python3 docs/check-that-every-compile-error-of-decimal-has-a-test.py
run_one_check decimal-gaps-are-reported  python3 docs/test-that-the-check-of-the-compile-errors-of-decimal-reports-every-gap.py

exit "$failed"
