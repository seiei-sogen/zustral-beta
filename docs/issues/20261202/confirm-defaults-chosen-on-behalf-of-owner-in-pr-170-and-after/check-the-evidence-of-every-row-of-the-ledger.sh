#!/usr/bin/env bash
# Checks the evidence that the ledger beside this script names for each of its rows, and the
# table of reverts in the ledger. The ledger is the only place that says which evidence
# belongs to which row: this script reads it from there.
#
# Run it inside the nix shell, from any directory:
#   nix-shell --command 'docs/issues/20261202/confirm-defaults-chosen-on-behalf-of-owner-in-pr-170-and-after/check-the-evidence-of-every-row-of-the-ledger.sh'
#
# It prints one line per piece of evidence, `ok` or `DIFFERS`, and exits 1 if any differs.
# It builds the compiler and the tests of the standard library, and changes no file that git tracks.
#
# The ledger is a record of 2026-12-02. On a later master a line can differ because a
# default was changed on purpose: then the record is old, and this script is not wrong.

set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../../.." && pwd)
cd "$root"

ledger=$here/ledger-of-defaults-chosen-on-behalf-of-owner.adoc
commit_the_reverts_were_tried_on=fe70987
work=$(mktemp -d)
trap 'git worktree remove --force "$work/reverts" > /dev/null 2>&1; rm -rf "$work"' EXIT

some_evidence_differs=0
ok()      { echo "ok      $*"; }
differs() { echo "DIFFERS $*"; some_evidence_differs=1; }

status_before=$(git status --porcelain)

# ---- What every `tested` line needs: the compiler, and one run of each kind of test.

echo "#### commit $(git rev-parse --short HEAD), $(gcc --version | head -1), $(clang --version | head -1)"

make > "$work/make.log" 2>&1 || { echo "DIFFERS make failed: $work/make.log"; trap - EXIT; exit 1; }
zustral=$root/zustral

# The runner names `gcc`. A script of that name, first in PATH, counts its calls and runs the
# real C compiler. The count shows that the second run did reach clang.
mkdir "$work/c-compiler-named-gcc"
cat > "$work/c-compiler-named-gcc/gcc" <<'EOF'
#!/bin/sh
echo call >> "$FILE_THAT_COUNTS_THE_CALLS"
exec "$C_COMPILER_TO_RUN" "$@"
EOF
chmod +x "$work/c-compiler-named-gcc/gcc"

run_the_suite_with() {
  local name=$1 compiler=$2
  : > "$work/calls-of-$name"
  FILE_THAT_COUNTS_THE_CALLS=$work/calls-of-$name C_COMPILER_TO_RUN=$compiler \
    PATH=$work/c-compiler-named-gcc:$PATH python3 test-programs/runner.py > "$work/suite-with-$name.log" 2>&1
  echo $? > "$work/suite-with-$name.exit"
}
run_the_suite_with gcc "$(command -v gcc)"
run_the_suite_with clang "$(command -v clang)"
calls_of_gcc=$(wc -l < "$work/calls-of-gcc")
calls_of_clang=$(wc -l < "$work/calls-of-clang")
if [[ $calls_of_gcc -gt 0 && $calls_of_gcc -eq $calls_of_clang ]]; then
  ok "the suite called the C compiler $calls_of_gcc times with gcc and $calls_of_clang times with clang"
else
  differs "the suite called the C compiler $calls_of_gcc times with gcc and $calls_of_clang times with clang"
fi
for name in gcc clang; do
  passed=$(grep -c ' PASS$' "$work/suite-with-$name.log")
  if [[ $(cat "$work/suite-with-$name.exit") -eq 0 ]]; then
    ok "the suite passes with $name: $passed tests"
  else
    differs "the suite fails with $name: $work/suite-with-$name.log"
  fi
done

python3 test-programs/cli-runner.py > "$work/command-line.log" 2>&1
make test > "$work/unit.log" 2>&1; unit_exit=$?
(make -C standard clean && make -C standard && ./standard/test_bin) > "$work/standard.log" 2>&1; standard_exit=$?

# ---- One function per kind of evidence. Each prints nothing and returns 0 when the evidence holds;
# ---- otherwise it prints the reason.

tested_suite() {
  local test=$1 dir=test-programs/suites/$1
  [[ -d $dir ]] || { echo "no such test"; return 1; }
  local passes="\$1 == \"${test%%/*}\" && \$2 == \"${test#*/}\" && \$3 == \"PASS\""
  awk "$passes { found = 1 } END { exit !found }" "$work/suite-with-gcc.log" || { echo "not PASS with gcc"; return 1; }
  # A test that expects the compiler to fail never reaches the C compiler.
  if [[ ! -e $dir/zustral-stderr.txt ]]; then
    awk "$passes { found = 1 } END { exit !found }" "$work/suite-with-clang.log" || { echo "not PASS with clang"; return 1; }
  fi
}

tested_cli() {
  grep -qxF "PASS $1" "$work/command-line.log" || { echo "not PASS"; return 1; }
}

tested_unit() {
  local executable=_build/default/test/${1%% *}.exe label=${1#* }
  [[ -x $executable ]] || { echo "no such executable"; return 1; }
  grep -qF ":$label" <<< "$("$executable" -list-test)" || { echo "no test of that name is in the suite"; return 1; }
  [[ $unit_exit -eq 0 ]] || { echo "make test failed: $work/unit.log"; return 1; }
}

tested_stdlib() {
  local file=${1%% *} function=${1#* }
  grep -qF "function $function()" "$file" || { echo "no such function"; return 1; }
  grep -qE "^ +$function\(\);" "$file" || { echo "nothing calls the function"; return 1; }
  [[ $standard_exit -eq 0 ]] || { echo "the tests of the standard library failed: $work/standard.log"; return 1; }
}

recorded() {
  local file=${1%% *} sentence=${1#* }
  grep -qF -- "$sentence" "$file" || { echo "the file does not hold that sentence"; return 1; }
}

# Compiles the module `Test` of a directory to `out.c`. stdout and stderr go to the file `output`.
compile_test_module() {
  (cd "$1" && "$zustral" compile Test.zum --entrypoint=Test:main --target-type=c --output=out.c > output 2>&1)
}

observed_tilde-and-dollar-in-the-output-path() {
  local dir; dir=$(mktemp -d -p "$work")
  cp test-programs/cli/059-output-path-with-shell-characters-issue-194/Hello.zum "$dir"
  (cd "$dir" && "$zustral" compile Hello.zum --entrypoint=Hello:main '--output=~' > output 2>&1 \
     && "$zustral" compile Hello.zum --entrypoint=Hello:main '--output=$HOME' >> output 2>&1) || { echo "the compiler failed"; return 1; }
  [[ -f $dir/'~' && -f $dir/'$HOME' ]] || { echo "the files named ~ and \$HOME are not there"; return 1; }
}

observed_negation-of-index-and-byte-size() {
  local type dir
  for type in Index ByteSize; do
    dir=$(mktemp -d -p "$work")
    cat > "$dir/Test.zum" <<EOF
module body Test is
    function main(): ExitCode is
        let n: $type := 5;
        printLn(-n);
        return ExitSuccess();
    end;
end module body.
EOF
    compile_test_module "$dir" && { echo "-n compiles for $type"; return 1; }
    grep -qF "can be negated, but this value has the type \`$type\`" "$dir/output" || { echo "another error for $type"; return 1; }
  done
}

# The C of one function with an assignment of a literal and a `for` with literal bounds.
generated_c_of_an_assignment_and_a_for() {
  local dir; dir=$(mktemp -d -p "$work")
  cat > "$dir/Test.zum" <<'EOF'
module body Test is
    function main(): ExitCode is
        var x: Int32 := 0;
        x := 20;
        for i from 0 to 3 do
            printLn(i);
        end for;
        printLn(x);
        return ExitSuccess();
    end;
end module body.
EOF
  compile_test_module "$dir" || return 1
  echo "$dir/out.c"
}

observed_cast-on-the-literal-assigned() {
  local c; c=$(generated_c_of_an_assignment_and_a_for) || { echo "the compiler failed"; return 1; }
  grep -qE '^ +au_int32_t _t[0-9]+ = \(\(au_int32_t\) 20\);$' "$c" || { echo "no cast on the literal 20"; return 1; }
}

observed_no-size-t-cast-on-the-bounds-of-a-for() {
  local c; c=$(generated_c_of_an_assignment_and_a_for) || { echo "the compiler failed"; return 1; }
  grep -qE '^ +au_index_t _t[0-9]+ = 0;$' "$c" && grep -qE '^ +au_index_t _t[0-9]+ = 3;$' "$c" || { echo "the bounds are not plain literals"; return 1; }
}

observed_dereference-on-the-left-side-of-an-assignment() {
  local dir; dir=$(mktemp -d -p "$work")
  cat > "$dir/Test.zum" <<'EOF'
module body Test is
    generic [R: Region]
    function store(ref: &![Int32, R]): Unit is
        !(ref) := 5;
        return nil;
    end;

    function main(): ExitCode is
        var x: Int32 := 0;
        store(&!x);
        return ExitSuccess();
    end;
end module body.
EOF
  compile_test_module "$dir" && { echo "the program compiles"; return 1; }
  grep -qF "Error during parse." "$dir/output" || { echo "another error"; return 1; }
  grep -qF "From: line 4, column" "$dir/output" || { echo "the error is not on the line of the assignment"; return 1; }
}

observed_names-and-files-that-are-gone() {
  local path
  grep -rqF empty_args lib cli test && { echo "empty_args is back"; return 1; }
  for path in lib/HtmlError.ml test-programs/make.py test-programs/Makefile; do
    [[ ! -e $path ]] || { echo "$path is back"; return 1; }
  done
  grep -qiE 'html|temporary' <<< "$("$zustral" compile --help)" && { echo "compile --help names an option for error.html or the temporary files"; return 1; }
  grep -rqF Decimal standard/src && { echo "standard/src names Decimal"; return 1; }
  return 0
}

observed_script-that-fetches-the-pinned-nixpkgs() {
  [[ -x tools/coding-agent-setup/fetch-pinned-nixpkgs-with-git.sh ]] || { echo "the script is not there"; return 1; }
  grep -qF nixpkgsCheckoutMadeWithGit shell.nix || { echo "shell.nix does not read the checkout"; return 1; }
  grep -qF 'git+https' flake.nix && { echo "the inputs of the flake changed"; return 1; }
  return 0
}

# ---- The rows of the ledger.

declare -A strongest_evidence_of_row
row=
check_one_evidence() {
  local kind=$1 rest=$2 reason
  case $kind in
    "tested suite")  reason=$(tested_suite "$rest") ;;
    "tested cli")    reason=$(tested_cli "$rest") ;;
    "tested unit")   reason=$(tested_unit "$rest") ;;
    "tested stdlib") reason=$(tested_stdlib "$rest") ;;
    "recorded")      reason=$(recorded "$rest") ;;
    "observed")
      if declare -F "observed_$rest" > /dev/null; then reason=$("observed_$rest"); else reason="no observation of that name"; false; fi ;;
  esac
  if [[ $? -eq 0 ]]; then ok "$row $kind $rest"; else differs "$row $kind $rest: $reason"; fi
}

note_strength() {
  local word=$1 now=${strongest_evidence_of_row[$row]}
  case "$now>$word" in
    "none>"*|"recorded>observed"|"recorded>tested"|"observed>tested") strongest_evidence_of_row[$row]=$word ;;
  esac
}

while IFS= read -r line; do
  if [[ $line =~ ^====\ \`([^\`]+)\`$ ]]; then
    row=${BASH_REMATCH[1]}
    strongest_evidence_of_row[$row]=none
  elif [[ -n $row && $line =~ ^\*\ \`(tested\ suite|tested\ cli|tested\ unit|tested\ stdlib|observed|recorded)\ (.+)\`$ ]]; then
    note_strength "${BASH_REMATCH[1]%% *}"
    check_one_evidence "${BASH_REMATCH[1]}" "${BASH_REMATCH[2]}"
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

# ---- The table of reverts.

classify_the_revert_of() {
  local conflicts
  git -C "$work/reverts" revert --no-commit "$1" > /dev/null 2>&1 && conflicts="" || conflicts=$(git -C "$work/reverts" diff --name-only --diff-filter=U)
  git -C "$work/reverts" revert --abort > /dev/null 2>&1
  git -C "$work/reverts" reset -q --hard HEAD
  git -C "$work/reverts" clean -qfd
  if [[ -z $conflicts ]]; then
    echo "衝突しない"
  elif grep -qvE '^(README\.md|CONTEXT\.md|docs/|tools/refactoring/expected/)' <<< "$conflicts"; then
    echo "コード、テスト、検査の道具で衝突する"
  else
    echo "文書と記録だけで衝突する"
  fi
}

reverts=0
if git worktree add -q --detach "$work/reverts" "$commit_the_reverts_were_tried_on" 2> "$work/worktree.log"; then
  while IFS= read -r line; do
    if [[ $line =~ ^\|\ \#([0-9]+)\ \|\ \`([0-9a-f]{7})\`\ \|\ .*\ \|\ ([^|]+)$ ]]; then
      reverts=$((reverts + 1))
      found=$(classify_the_revert_of "${BASH_REMATCH[2]}")
      if [[ $found == "${BASH_REMATCH[3]}" ]]; then
        ok "revert of PR #${BASH_REMATCH[1]} (${BASH_REMATCH[2]}): $found"
      else
        differs "revert of PR #${BASH_REMATCH[1]} (${BASH_REMATCH[2]}): the ledger says ${BASH_REMATCH[3]}, and it is: $found"
      fi
    fi
  done < "$ledger"
else
  differs "no worktree of $commit_the_reverts_were_tried_on: $(cat "$work/worktree.log")"
fi
[[ $reverts -gt 0 ]] || differs "the ledger has no table of reverts"

# ---- The end.

[[ $(git status --porcelain) == "$status_before" ]] || differs "git status changed during the run"

echo "#### ${#strongest_evidence_of_row[@]} rows: $tested tested, $observed observed only, $recorded recorded only. $reverts reverts."
if [[ $some_evidence_differs -eq 0 ]]; then
  echo "#### every piece of evidence is as the ledger says"
else
  echo "#### some evidence differs from the ledger"
fi
exit "$some_evidence_differs"
