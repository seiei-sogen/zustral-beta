#!/usr/bin/env bash
# 計画を書く前に試した観察を、もう一度実行して、同じディレクトリの
# recorded-observations-before-the-plan.txt に書く。
#
# 使い方（リポジトリのルートで、nix-shell の外で）:
#   docs/issues/20261215/issue-250/observations/record-the-observations-before-the-plan.sh 作業用のディレクトリ
#
# 作業用のディレクトリに、base（d19e4bc1）の木と、variants-tried-before-the-plan/ のパッチを
# 1つずつ当てた木を作り、それぞれでコンパイラをビルドする。リポジトリの木は変えない。
# コミットした後の、変更のない木でだけ実行できる。記録が、どのコミットのものかを言えるようにである。
set -uo pipefail
cd "$(dirname "$0")/../../../../.."

work=${1:?使い方: $0 作業用のディレクトリ}
here=docs/issues/20261215/issue-250/observations
check=$here/check-the-table-of-observations-of-the-plan.py
compare=$here/compare-every-program-with-the-base-after-renaming-the-references.py
record=$here/recorded-observations-before-the-plan.txt
# The commit the patches are made against.
base_commit=d19e4bc1
chosen=the-reference-is-named-tmp-ref-and-its-number-after-an-underscore
other_names=(an-underscore-is-put-before-the-name-of-the-variable
             the-reference-is-named-tmp-ref-its-number-and-the-name-of-the-variable-after-an-underscore)
scope=anonymous-borrows-get-a-scope-in-c-as-written-borrows-do
probe=the-fix-plus-a-probe-that-stops-when-a-number-is-given-out-twice

changed=$(git status --short | grep -v " $record\$")
if [ -n "$changed" ]; then
  echo "変更のある木では記録しない:" >&2
  echo "$changed" >&2
  exit 2
fi

build_tree() { # build_tree <名前> [パッチの名前]
  local tree=$work/$1
  rm -rf "$tree" && mkdir -p "$tree"
  git archive "$base_commit" | tar -x -C "$tree"
  # Only to build faster: dune rebuilds what differs.
  if [ -d _build ]; then cp -a _build "$tree/"; fi
  if [ -n "${2:-}" ]; then patch -d "$tree" -p1 --quiet < "$here/variants-tried-before-the-plan/$2.patch" || exit 2; fi
  (cd "$tree" && nix-shell --command make > build.log 2>&1) || { echo "$1 をビルドできない: $tree/build.log" >&2; exit 2; }
}

run() { # run <実行する場所の説明> <コマンド...>
  local where=$1; shift
  echo "#### $where: $*"
  "$@" 2>&1 | grep -v '^warning: '
  echo "#### 終了コード ${PIPESTATUS[0]}"
  echo
}

suite_of() { # suite_of <木>: the failing tests, the last line of the end-to-end suite, and the C errors of the failures
  ZUSTRAL="$work/$1/zustral" python3 test-programs/runner.py | grep -E ' FAIL$|^All tests passed|^Some tests failed'
  if [ -f FAILURES.txt ]; then
    echo "落ちたテストの C コンパイラのエラー（番号を <n> にして数える）:"
    grep -ho 'error: .*' FAILURES.txt | sed -E 's/_t[0-9]+/_t<n>/g' | sort | uniq -c
  fi
  rm -f FAILURES.txt
}

unit_tests_of() { # unit_tests_of <木>: the unit tests that fail. nix-shell sets pipefail, so no `||` after a pipe.
  local failed
  failed=$( (cd "$work/$1" && make test 2>&1) | grep -E '^Error: |^FAILED')
  echo "${failed:-落ちた単体テストはない}"
}

reserved_names_in_the_c_of() { # reserved_names_in_the_c_of <木>
  local name=D01BorrowOfAVariableWhoseNameStartsWithACapital
  (cd "$here/programs" && "$work/$1/zustral" compile $name.zum --entrypoint=$name:main --output="$work/$1.c" --target-type=c) || return 1
  echo "参照の名前: $(grep -o '[A-Za-z0-9_]*tmp_ref[A-Za-z0-9_]*' "$work/$1.c" | sort -u | tr '\n' ' ')"
  echo "予約された名前だという警告: $(clang -fsyntax-only -Wreserved-identifier "$work/$1.c" 2>&1 | grep "warning: identifier '[^']*tmp_ref[^']*' is reserved" || echo なし)"
}

numbers_given_out_twice() { # numbers_given_out_twice <木>: every program of the repository, as CI's comparison runs them
  python3 tools/refactoring/equivalence.py snapshot "$work/$1/zustral" "$work/$1-snapshot"
  local twice
  twice=$(grep -rl 'given out twice' "$work/$1-snapshot" | sed "s|$work/$1-snapshot/||" | tr '\n' ' ')
  echo "番号を2回出したプログラム: ${twice:-なし}"
}

renumbered_by_the_normalizer() { # renumbered_by_the_normalizer <木>
  python3 -c "import sys; sys.path.insert(0, '$work/$1/tools/refactoring'); import equivalence
for line in ['au_int32_t* i_tmp_ref7 = &(i);', 'au_int32_t* _tmp_ref7 = &(i);', 'mono_15(_t130, tmp4);']:
    print(line, '->', equivalence.normalize_ids(line))"
}

mkdir -p "$work"
build_tree base
for variant in "$chosen" "${other_names[@]}" "$scope" "$probe"; do build_tree "$variant" "$variant"; done

{
  echo "#### $(date -u +%Y-%m-%d)、コミット $(git rev-parse --short=8 HEAD)、base $base_commit、$(uname -sm)"
  echo
  echo "### 観察 1。表の「いまのコンパイラ」の列"
  run "nix-shell の中" nix-shell --command "python3 $check --compiler $work/base/zustral --column before-the-fix"
  run "nix-shell の外" python3 "$check" --compiler "$work/base/zustral" --column before-the-fix
  echo "### 観察 1。表の「直した後」の列（選んだ案）"
  run "nix-shell の中" nix-shell --command "python3 $check --compiler $work/$chosen/zustral --column after-the-fix"
  run "nix-shell の外" python3 "$check" --compiler "$work/$chosen/zustral" --column after-the-fix
  run "nix-shell の外" python3 "$check" --compiler "$work/$chosen/zustral" --column after-the-fix --c-compiler clang
  echo "### 観察 2。名前の形のほかの案と、C でスコープを作る案（表の「直した後」の列と比べる）"
  for variant in "${other_names[@]}" "$scope"; do
    run "nix-shell の中、$variant" nix-shell --command "python3 $check --compiler $work/$variant/zustral --column after-the-fix"
  done
  echo "### 観察 3。end-to-end のスイート"
  for variant in base "$chosen" "${other_names[@]}" "$scope"; do
    run "nix-shell の中、$variant" nix-shell --command "$(declare -f suite_of); work=$work; suite_of $variant"
  done
  echo "### 観察 3。単体テスト（名前の形だけを変え、単体テストを変えない試作）"
  for variant in "${other_names[@]}"; do
    run "nix-shell の中、$variant" nix-shell --command "$(declare -f unit_tests_of); work=$work; unit_tests_of $variant"
  done
  echo "### 観察 4。大文字で始まる変数を借用したときの、C の参照の名前（clang -Wreserved-identifier）"
  for variant in base "$chosen" "${other_names[@]}"; do
    run "nix-shell の外、$variant" bash -c "$(declare -f reserved_names_in_the_c_of); here=$here; work=$work; reserved_names_in_the_c_of $variant"
  done
  echo "### 観察 5。番号が1回のコンパイルで2回出ないこと（仕掛けを足した試作で、リポジトリのすべてのプログラム）"
  run "nix-shell の中、$probe" nix-shell --command "$(declare -f numbers_given_out_twice); work=$work; numbers_given_out_twice $probe"
  echo "### 観察 6。base との比較（参照の名前を置き換える前と後）"
  run "nix-shell の中" nix-shell --command "python3 $compare $work/base/zustral $work/$chosen/zustral"
  echo "### 観察 7。--normalize-ids が振り直す名前"
  for variant in base "$chosen"; do
    run "$variant の tools/refactoring/equivalence.py" bash -c "$(declare -f renumbered_by_the_normalizer); work=$work; renumbered_by_the_normalizer $variant"
  done
  echo "### 観察 8。選んだ案の木で、CI と同じ 14 個の検査（計測値の違いも出す）"
  run "nix-shell の中、$chosen" nix-shell --command "cd $work/$chosen && ZUSTRAL_CI_CHECK_LOG_DIR=$work/$chosen-ci-logs tools/refactoring/run-every-ci-check-locally.sh"
  run "計測値の違い" grep -E '^[-+]lib/' "$work/$chosen-ci-logs/metrics-equal-the-record.log"
} > "$record"

grep -c '^#### 終了コード' "$record"
