#!/usr/bin/env bash
# Checks the evidence that the ledger beside this script names for each of its rows, and the
# table of reverts in the ledger. The ledger is the only place that says which evidence
# belongs to which row: this script reads it from there.
#
# Run it inside the nix shell, from any directory:
#   nix-shell --command 'docs/issues/20261202/confirm-defaults-chosen-on-behalf-of-owner-in-pr-170-and-after/check-the-evidence-of-every-row-of-the-ledger.sh'
#
# It needs two things that the nix shell does not give: a `clang` in PATH (shell.nix has none),
# and the history back to the commits of the table of reverts (a clone of depth 50 does not
# reach PR #170). Without them it says so and exits 2, before it checks anything.
#
# It prints one line per piece of evidence, `ok` or `DIFFERS`, and exits 1 if any differs.
# It builds the compiler and the tests of the standard library, and changes no file that git tracks.
# Its logs are in a temporary directory, which it keeps only when something differs.
#
# The ledger is a record of 2026-12-02. On a later master a line can differ because a
# default was changed on purpose: then the record is old, and this script is not wrong.

set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
cd "$here/../../../.."

ledger=$here/ledger-of-defaults-chosen-on-behalf-of-owner.adoc
zustral=$PWD/zustral
commit_the_reverts_were_tried_on=fe70987
work=$(mktemp -d)

some_evidence_differs=0
ok()      { echo "ok      $*"; }
differs() { echo "DIFFERS $*"; some_evidence_differs=1; }
remove_the_worktree_and_the_logs_of_a_run_without_differences() {
  git worktree remove --force "$work/reverts" > /dev/null 2>&1
  [[ $some_evidence_differs -ne 0 ]] || rm -rf "$work"
}
trap remove_the_worktree_and_the_logs_of_a_run_without_differences EXIT

command -v clang > /dev/null || { echo "CANNOT RUN: no clang in PATH"; exit 2; }
for commit in $commit_the_reverts_were_tried_on $(sed -n 's/^| #[0-9]* | `\([0-9a-f]\{7\}\)` | .*/\1/p' "$ledger"); do
  git cat-file -e "$commit^{commit}" 2> /dev/null || { echo "CANNOT RUN: this clone does not hold the commit $commit"; exit 2; }
done

status_before=$(git status --porcelain)
echo "#### commit $(git rev-parse --short HEAD), $(gcc --version | head -1), $(clang --version | head -1)"

# ---- One run of each kind of test. The `tested` lines of the ledger read these logs.

make > "$work/make.log" 2>&1 || { differs "make failed: $work/make.log"; exit 1; }

# The runner names `gcc`. A script of that name, first in PATH, counts its calls and runs the
# C compiler it is told to. Equal counts show that the second run did reach clang.
mkdir "$work/c-compiler-named-gcc"
cat > "$work/c-compiler-named-gcc/gcc" <<'EOF'
#!/bin/sh
echo call >> "$FILE_THAT_COUNTS_THE_CALLS"
exec "$C_COMPILER_TO_RUN" "$@"
EOF
chmod +x "$work/c-compiler-named-gcc/gcc"

for c_compiler in gcc clang; do
  : > "$work/calls-of-$c_compiler"
  if FILE_THAT_COUNTS_THE_CALLS=$work/calls-of-$c_compiler C_COMPILER_TO_RUN=$(command -v "$c_compiler") \
       PATH=$work/c-compiler-named-gcc:$PATH python3 test-programs/runner.py > "$work/suite-with-$c_compiler.log" 2>&1; then
    ok "the suite passes with $c_compiler: $(grep -c ' PASS$' "$work/suite-with-$c_compiler.log") tests"
  else
    differs "the suite fails with $c_compiler: $work/suite-with-$c_compiler.log"
  fi
done
calls="the suite called the C compiler $(wc -l < "$work/calls-of-gcc") times with gcc and $(wc -l < "$work/calls-of-clang") times with clang"
if [[ -s $work/calls-of-gcc ]] && cmp -s "$work/calls-of-gcc" "$work/calls-of-clang"; then ok "$calls"; else differs "$calls"; fi

python3 test-programs/cli-runner.py > "$work/command-line.log" 2>&1
make test > "$work/unit.log" 2>&1; unit_exit=$?
(make -C standard clean && make -C standard && ./standard/test_bin) > "$work/standard.log" 2>&1; standard_exit=$?

# ---- What holds a piece of evidence. Prints nothing and returns 0 when it holds; otherwise prints the reason.

suite_log_says_pass() {
  awk -v suite="${1%%/*}" -v test="${1#*/}" '$1 == suite && $2 == test && $3 == "PASS" { found = 1 } END { exit !found }' "$2"
}

reason_the_evidence_does_not_hold() {
  local kind=$1 rest=$2
  local first=${rest%% *} others=${rest#* }
  case $kind in
    "tested suite")
      [[ -d test-programs/suites/$rest ]] || { echo "no such test"; return 1; }
      suite_log_says_pass "$rest" "$work/suite-with-gcc.log" || { echo "not PASS with gcc"; return 1; }
      # A test that expects the compiler to fail never reaches the C compiler.
      [[ -e test-programs/suites/$rest/zustral-stderr.txt ]] || suite_log_says_pass "$rest" "$work/suite-with-clang.log" || { echo "not PASS with clang"; return 1; }
      ;;
    "tested cli")
      grep -qxF "PASS $rest" "$work/command-line.log" || { echo "not PASS"; return 1; }
      ;;
    "tested unit")
      [[ -x _build/default/test/$first.exe ]] || { echo "no such executable"; return 1; }
      # A line of the list is `<suite>:<number>:<name of the test>`.
      "_build/default/test/$first.exe" -list-test | awk -v name="$others" '{ sub(/^[^:]*:[0-9]+:/, "") } $0 == name { found = 1 } END { exit !found }' \
        || { echo "no test of that name is in the suite"; return 1; }
      [[ $unit_exit -eq 0 ]] || { echo "make test failed: $work/unit.log"; return 1; }
      ;;
    "tested stdlib")
      grep -qF "function $others()" "$first" || { echo "no such function"; return 1; }
      grep -qE "^ +$others\(\);" "$first" || { echo "nothing calls the function"; return 1; }
      [[ $standard_exit -eq 0 ]] || { echo "the tests of the standard library failed: $work/standard.log"; return 1; }
      ;;
    "observed")
      [[ -x $here/observations/$rest.sh ]] || { echo "no observation of that name"; return 1; }
      "$here/observations/$rest.sh" "$zustral" "$(mktemp -d -p "$work")"
      ;;
    "recorded")
      grep -qF -- "$others" "$first" || { echo "the file does not hold that sentence"; return 1; }
      ;;
  esac
}

# ---- The rows of the ledger: a heading `==== `<row>`` and, under it, lines `* `<kind> <what>``.

declare -A strongest_evidence_of_row
row=
while IFS= read -r line; do
  if [[ $line =~ ^====\ \`([^\`]+)\`$ ]]; then
    row=${BASH_REMATCH[1]}
    strongest_evidence_of_row[$row]=none
  elif [[ -n $row && $line =~ ^\*\ \`(tested\ suite|tested\ cli|tested\ unit|tested\ stdlib|observed|recorded)\ (.+)\`$ ]]; then
    kind=${BASH_REMATCH[1]} rest=${BASH_REMATCH[2]}
    case "${strongest_evidence_of_row[$row]}>${kind%% *}" in
      none\>*|recorded\>observed|recorded\>tested|observed\>tested) strongest_evidence_of_row[$row]=${kind%% *} ;;
    esac
    if reason=$(reason_the_evidence_does_not_hold "$kind" "$rest"); then ok "$row $kind $rest"; else differs "$row $kind $rest: $reason"; fi
  fi
done < "$ledger"

tested=0 observed=0 recorded=0
for row in "${!strongest_evidence_of_row[@]}"; do
  case ${strongest_evidence_of_row[$row]} in
    tested) tested=$((tested + 1)) ;;
    observed) observed=$((observed + 1)) ;;
    recorded) recorded=$((recorded + 1)) ;;
    none) differs "$row has no line of evidence" ;;
  esac
done

# ---- The overview table and its totals repeat the rows. The owner reads them first.

if reason=$(python3 "$here/differences-between-the-overview-table-and-the-rows.py" "$ledger"); then
  ok "the overview table and its totals agree with the rows"
else
  differs "the overview table: $reason"
fi

# ---- The table of reverts: lines `| #<PR> | `<commit>` | <rows> | <result>`.

reverts=0
git worktree add -q --detach "$work/reverts" "$commit_the_reverts_were_tried_on" 2> "$work/worktree.log" \
  || differs "no worktree of $commit_the_reverts_were_tried_on: $(cat "$work/worktree.log")"
while IFS= read -r line; do
  [[ $line =~ ^\|\ \#([0-9]+)\ \|\ \`([0-9a-f]{7})\`\ \|\ .*\ \|\ ([^|]+)$ ]] || continue
  reverts=$((reverts + 1))
  found=$("$here/result-of-reverting-one-commit.sh" "$work/reverts" "${BASH_REMATCH[2]}")
  if [[ $found == "${BASH_REMATCH[3]}" ]]; then
    ok "revert of PR #${BASH_REMATCH[1]} (${BASH_REMATCH[2]}): $found"
  else
    differs "revert of PR #${BASH_REMATCH[1]} (${BASH_REMATCH[2]}): the ledger says ${BASH_REMATCH[3]}, and it is: $found"
  fi
done < "$ledger"
[[ $reverts -gt 0 ]] || differs "the ledger has no table of reverts"

# ---- The end.

[[ $(git status --porcelain) == "$status_before" ]] || differs "git status changed during the run"

echo "#### ${#strongest_evidence_of_row[@]} rows: $tested tested, $observed observed only, $recorded recorded only. $reverts reverts."
if [[ $some_evidence_differs -eq 0 ]]; then
  echo "#### every piece of evidence is as the ledger says"
else
  echo "#### some evidence differs from the ledger. The logs are in $work"
fi
exit "$some_evidence_differs"
