#!/usr/bin/env bash
# 計画（../implementation-plan.adoc）の「計画を書く前に試した観察」を、base のコミットに
# variants-tried-before-the-plan/ のパッチを当てた木で実行して、同じディレクトリの
# recorded-observations.txt に書く。
#
# 使い方（リポジトリのルートで、nix-shell の外で）:
#   docs/issues/20261215/issue-247/observations/record-the-observations-with-the-variants-tried-before-the-plan.sh [base のコミット]
#
# base の既定は d19e4bc1（この作業の base の master）。木は、一時ディレクトリに git archive で作り、
# パッチを当てて、木ごとにビルドする。この作業ツリーは、記録のほかは変えない。
# 観察のディレクトリがコミットした後の形のときだけ実行する。記録が、どのコミットのものかを言えるようにである。
# CI の 14 個の検査と、行の検査 2 回を含むので、長くかかる。
set -uo pipefail
cd "$(dirname "$0")/../../../../.."

base=${1:-d19e4bc1}
here=docs/issues/20261215/issue-247/observations
variants=$PWD/$here/variants-tried-before-the-plan
say_what_happened=$PWD/$here/compile-and-run-a-program-and-say-what-happened.py
record=$here/recorded-observations.txt

fix=$variants/the-expression-check-finds-each-row-with-the-lookup-that-fails-shared-with-get-entry-or-fail.patch
own_internal_error=$variants/the-expression-check-raises-its-own-internal-error-where-it-skipped-the-name.patch
unit_test=$variants/the-unit-test-that-an-expression-using-a-variable-missing-from-the-table-stops-the-check.patch
forgotten_binding=$variants/a-mutation-that-forgets-to-add-the-variable-of-a-for-loop-to-the-table-as-before-issue-191.patch

changed=$(git status --short -- "$here" | grep -v " $record\$")
if [ -n "$changed" ]; then
  echo "観察のディレクトリに、コミットしていない変更がある:" >&2
  echo "$changed" >&2
  exit 2
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

failed=0
# expect <期待する終了コード: 0 か nonzero> <説明> <コマンド...>。出力の warning の行は捨てる。
expect() {
  local expected=$1 what=$2; shift 2
  echo "#### $what"
  "$@" 2>&1 | grep -v '^warning: '
  local status=${PIPESTATUS[0]}
  local verdict=ok
  if { [ "$expected" = 0 ] && [ "$status" -ne 0 ]; } || { [ "$expected" = nonzero ] && [ "$status" -eq 0 ]; }; then
    verdict=NG; failed=1
  fi
  echo "#### 終了コード $status（期待 $expected、$verdict）"
  echo
}

# tree <名前> <パッチ...>: base の木にパッチを当てて、ビルドする。
tree() {
  local name=$1; shift
  mkdir -p "$work/$name"
  git archive "$base" | tar -x -C "$work/$name"
  local patch
  for patch in "$@"; do
    patch --quiet -p1 -d "$work/$name" < "$patch" || { echo "当たらない: $patch" >&2; exit 2; }
  done
  (cd "$work/$name" && nix-shell --command 'make' > build.log 2>&1) || { echo "ビルドできない: $name" >&2; tail -n 20 "$work/$name/build.log" >&2; exit 2; }
}

in_tree() { # in_tree <名前> <nix-shell で実行するコマンド>
  (cd "$work/$1" && nix-shell --command "$2")
}

{
  echo "#### $(date -u +%Y-%m-%d)、コミット $(git rev-parse --short=8 HEAD)、base $(git rev-parse --short=8 "$base")、$(uname -sm)"
  echo

  echo "### 観察 1: 新しい単体テストは、base の木で落ちる"
  tree test-only "$unit_test"
  expect nonzero "base + テスト: dune runtest（落ちたテストの行だけ）" \
    in_tree test-only "dune runtest --root . --force 2>&1 | grep -E '^Error: Unexecuted checker lines:[0-9]+:[^(]*\$|did not fail|^FAILED'; exit \${PIPESTATUS[0]}"

  echo "### 観察 2: 試作（共有する引き）とテストの木で、計測値と CI の 14 個の検査"
  tree fix-and-test "$fix" "$unit_test"
  expect nonzero "試作 + テスト: measure.sh（記録し直す前。違う行だけ）" \
    in_tree fix-and-test "tools/refactoring/measure.sh | grep -E '^[-+][a-z]|MISMATCH|^match'; exit \${PIPESTATUS[0]}"
  in_tree fix-and-test "tools/refactoring/measure.sh --record" > /dev/null 2>&1
  expect 0 "試作 + テスト: run-every-ci-check-locally.sh（measure.sh --record の後）" \
    in_tree fix-and-test "ZUSTRAL_CI_CHECK_LOG_DIR=$work/ci-logs tools/refactoring/run-every-ci-check-locally.sh | sed -E 's/ \\([0-9]+s\\)//; s|  /.*||'; exit \${PIPESTATUS[0]}"

  echo "### 観察 3: base と試作で、リポジトリのすべてのプログラムの結果が同じ"
  tree base
  expect 0 "equivalence.py: base と、試作 + テストのコンパイラ" \
    in_tree fix-and-test "python3 tools/refactoring/equivalence.py snapshot $work/base/zustral $work/snapshot-base > /dev/null && python3 tools/refactoring/equivalence.py snapshot ./zustral $work/snapshot-fix > /dev/null && python3 tools/refactoring/equivalence.py compare $work/snapshot-base $work/snapshot-fix | tail -n 1; exit \${PIPESTATUS[0]}"

  echo "### 観察 4: 試作（共有する引き）だけの木では、テストを足さなくても、行の検査が通る"
  tree fix-only "$fix"
  expect 0 "試作だけ: coverage.sh --unexecuted --check" \
    in_tree fix-only "tools/refactoring/coverage.sh --unexecuted --check 2>&1 | tail -n 3; exit \${PIPESTATUS[0]}"

  echo "### 観察 5: 式の検査に内部エラーを1つ足す形は、計測値の raise と internal を増やし、テストがなければ行の検査で落ちる"
  tree own-internal-error "$own_internal_error"
  expect nonzero "内部エラーを足す形: measure.sh（違う行だけ）" \
    in_tree own-internal-error "tools/refactoring/measure.sh | grep -E '^[-+][a-z]|MISMATCH|^match'; exit \${PIPESTATUS[0]}"
  expect nonzero "内部エラーを足す形: coverage.sh --unexecuted --check" \
    in_tree own-internal-error "tools/refactoring/coverage.sh --unexecuted --check 2>&1 | tail -n 5; exit \${PIPESTATUS[0]}"

  echo "### 観察 6: for の変数を表に入れ忘れると、直す前は借用でだけ、直した後はどの使用でも止まる"
  tree forgets-the-loop-variable "$forgotten_binding"
  tree forgets-the-loop-variable-with-the-fix "$fix" "$forgotten_binding"
  for tree_name in forgets-the-loop-variable forgets-the-loop-variable-with-the-fix; do
    for program in ReadsTheVariableOfAForLoop BorrowsTheVariableOfAForLoop; do
      expect 0 "$tree_name: $program" python3 "$say_what_happened" "$work/$tree_name/zustral" "$program"
    done
    expect nonzero "$tree_name: runner.py（PASS と FAIL の数と、少ない方の一覧）" \
      in_tree "$tree_name" "python3 test-programs/runner.py > runner.out 2>&1; status=\$?; pass=\$(grep -c ' PASS\$' runner.out); fail=\$(grep -c ' FAIL\$' runner.out); echo \"PASS \$pass、FAIL \$fail\"; if [ \$pass -lt \$fail ]; then grep ' PASS\$' runner.out; else grep ' FAIL\$' runner.out; fi | sed -E 's/  +/ /g'; exit \$status"
  done
} > "$record"

grep -E '^#### 終了コード' "$record" | grep -c '、ok）' | sed 's/^/期待どおりの手順: /'
grep -E '^#### 終了コード' "$record" | grep '、NG）' && echo "期待と違う手順がある: $record"
exit "$failed"
