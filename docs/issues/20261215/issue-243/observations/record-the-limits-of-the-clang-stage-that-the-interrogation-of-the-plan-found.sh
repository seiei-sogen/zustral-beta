#!/usr/bin/env bash
# 計画の「現状」の観察 11 から 13 を実行し直して、記録の行を出す。記録は、同じディレクトリの
# recorded-limits-of-the-clang-stage-that-the-interrogation-of-the-plan-found.txt にある。
# 3つとも、計画の敵対的な検証（計画の「レビュー」の節）の指摘と報告を、確かめるためのものである。
#
# どのディレクトリからでも、nix-shell の外で実行する。シェルには、このスクリプトが入る。
#   docs/issues/20261215/issue-243/observations/record-the-limits-of-the-clang-stage-that-the-interrogation-of-the-plan-found.sh
# 写しの作り方と、gcc という名前のスクリプトで呼び出しを数える形は、
# record-the-c-compilers-and-the-suite-in-each-shell-before-and-after-the-change.sh と同じである。
# 作業ツリーの、git が追うファイルは変えない。
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../../../.." && pwd)
commit_before_the_change=d19e4bc1
patch_of_the_whole_change=$here/variants-tried-before-the-plan/the-whole-change-as-first-tried.patch
argument_that_adds_clang_16=withClang16ForChecksThatCompileCWithClang
script_of_the_prototype=test-programs/run-the-end-to-end-suite-with-the-clang-16-of-nix.sh
cd "$root"

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

for tree in prototype prototype-naming-gcc-in-one-place prototype-with-a-c-compiler-that-does-not-exist; do
  mkdir "$work/$tree"
  git archive "$commit_before_the_change" shell.nix test-programs standard | tar -x -C "$work/$tree"
  (cd "$work/$tree" && git apply --include=shell.nix --include='test-programs/*' "$patch_of_the_whole_change") ||
    { echo "the patch does not apply to $commit_before_the_change"; exit 2; }
done

echo "#### 変える前のコミット $commit_before_the_change に試作を当てた写し。作業ツリーの HEAD $(git rev-parse --short HEAD) でビルドしたコンパイラ。$(date -u +%FT%TZ)。"
nix-shell --command make > "$work/make.log" 2>&1 || { echo "make failed"; cat "$work/make.log"; exit 2; }
export ZUSTRAL=$root/zustral

mkdir "$work/c-compiler-named-gcc"
cat > "$work/c-compiler-named-gcc/gcc" <<'EOF'
#!/bin/sh
echo call >> "$FILE_THAT_COUNTS_THE_CALLS"
exec "$C_COMPILER_TO_RUN" "$@"
EOF
chmod +x "$work/c-compiler-named-gcc/gcc"

# clang の段を1回走らせて、1行で言う。PATH の先頭の gcc という名前のスクリプトが、gcc を名指す呼び出しを数える。
run_the_clang_stage() { # 名前 写し
  local label=$1 tree=$2
  local calls=$work/gcc-calls-of-$label log=$work/clang-stage-$label.log
  : > "$calls"
  (cd "$work/$tree" && nix-shell shell.nix --arg "$argument_that_adds_clang_16" true --command "FILE_THAT_COUNTS_THE_CALLS=$calls C_COMPILER_TO_RUN=\$(command -v gcc) PATH=$work/c-compiler-named-gcc:\$PATH $script_of_the_prototype") > "$log" 2>&1
  echo "clang の段 $label: 終了コード $?、1行目「$(head -1 "$log")」、最後の行「$(tail -1 "$log")」、PASS $(grep -c ' PASS$' "$log")、FAIL $(grep -c ' FAIL$' "$log")、gcc という名前の呼び出し $(wc -l < "$calls") 回"
}

# 木の頭の FAILURES.txt の「C compiler command:」が、どの C コンパイラを指すかを言う。
say_the_c_compilers_in_failures_txt() { # 写し
  local failures=$work/$1/FAILURES.txt
  [[ -e $failures ]] || { echo "FAILURES.txt はない"; return; }
  grep -h '^C compiler command:' "$failures" | awk '{ print $4 }' | sort | uniq -c | while read -r count c_compiler; do
    if [[ $c_compiler == /* ]]; then
      echo "FAILURES.txt の C コンパイラ: $count 件が ${c_compiler#"$work"/}（$([[ -e $c_compiler ]] && echo いまもある || echo もうない)）"
    else
      echo "FAILURES.txt の C コンパイラ: $count 件が $c_compiler"
    fi
  done
}

echo
echo "## 観察 11. 2か所のうち1か所だけが gcc を名指す runner.py で、clang の段を走らせる"
python3 - "$work/prototype-naming-gcc-in-one-place/test-programs/runner.py" <<'EOF'
import sys
path = sys.argv[1]
text = open(path).read()
line = "    c_compiler_cmd: list[str] = _c_compiler_cmd(test)\n"
assert text.count(line) == 2, "the prototype no longer builds the command in two places"
head, _, tail = text.rpartition(line)
assert "def _run_program_failure_test" in head and "def _run_program_failure_test" not in tail
# 後ろの1か所（_run_program_failure_test）だけ、C コンパイラを gcc と名指す。CC は1語のパスである。
open(path, "w").write(head + '    c_compiler_cmd: list[str] = ["gcc", *_c_compiler_cmd(test)[1:]]\n' + tail)
EOF
diff "$work/prototype/test-programs/runner.py" "$work/prototype-naming-gcc-in-one-place/test-programs/runner.py"
tests_run_by_run_program_failure_test=0
for test_dir in "$work"/prototype/test-programs/suites/*/*/; do
  # collect_tests の分け方。program-stderr.txt があって zustral-stderr.txt がなければ、TestProgramFailure である。
  [[ -e $test_dir/program-stderr.txt && ! -e $test_dir/zustral-stderr.txt ]] && tests_run_by_run_program_failure_test=$((tests_run_by_run_program_failure_test + 1))
done
echo "program-stderr.txt があって zustral-stderr.txt がないテスト（_run_program_failure_test が走らせる）: $tests_run_by_run_program_failure_test 件"
run_the_clang_stage naming-gcc-in-one-place prototype-naming-gcc-in-one-place

echo
echo "## 観察 12. gcc の段が FAILURES.txt を残した後に、clang の段を走らせる"
echo "### gcc の段だけが落ちる（落ちる gcc の段の代わりに、CC=false で 001-trivial を走らせる）"
(cd "$work/prototype" && nix-shell shell.nix --command 'CC=false python3 test-programs/runner.py 001-trivial') > "$work/gcc-stage-with-cc-false.log" 2>&1
echo "gcc の段の代わり: 終了コード $?"
say_the_c_compilers_in_failures_txt prototype
run_the_clang_stage after-a-failed-gcc-stage prototype
say_the_c_compilers_in_failures_txt prototype
echo "### 両方の段が落ちる（001-trivial/004-for-loop の期待の出力に、プログラムが出さない行を足す）"
echo "a line that the program does not print" >> "$work/prototype/test-programs/suites/001-trivial/004-for-loop/program-stdout.txt"
(cd "$work/prototype" && nix-shell shell.nix --command 'python3 test-programs/runner.py 001-trivial') > "$work/gcc-stage-with-a-broken-expectation.log" 2>&1
echo "gcc の段（001-trivial）: 終了コード $?、FAIL $(grep -c ' FAIL$' "$work/gcc-stage-with-a-broken-expectation.log")"
say_the_c_compilers_in_failures_txt prototype
run_the_clang_stage with-a-broken-expectation prototype
say_the_c_compilers_in_failures_txt prototype

echo
echo "## 観察 13. CC に、ない実行ファイルの名前を書く"
(cd "$work/prototype-with-a-c-compiler-that-does-not-exist" && nix-shell shell.nix --command 'CC=no-such-c-compiler python3 test-programs/runner.py 001-trivial') > "$work/cc-that-does-not-exist.log" 2>&1
echo "終了コード $?、「[Errno 2] No such file or directory」の行 $(grep -c 'Errno 2' "$work/cc-that-does-not-exist.log")、最後の行「$(tail -1 "$work/cc-that-does-not-exist.log")」、PASS $(grep -c ' PASS$' "$work/cc-that-does-not-exist.log")、FAILURES.txt $([[ -e $work/prototype-with-a-c-compiler-that-does-not-exist/FAILURES.txt ]] && echo がある || echo はない)"
