#!/usr/bin/env bash
# 計画の直し方と、計画のテストを入れた木で、CI と同じ 14 個の検査と、base との比較を行い、
# 同じディレクトリの recorded-ci-checks-on-the-fix-and-the-tests-as-planned.txt に書く。
#
# 使い方（リポジトリのルートで、nix-shell の中で）:
#   nix-shell --command docs/issues/20261215/issue-245/observations/record-the-ci-checks-on-the-fix-and-the-tests-as-planned.sh
#
# 直す前の木（BASE、d19e4bc1）を git archive で一時ディレクトリに取り出し、
# variants-tried-before-the-plan/ の2つのパッチ（計画の直し方と、計画のテスト）を当てる。
# この木の作業ツリーは、変えない。
#   1. その木で tools/refactoring/run-every-ci-check-locally.sh を実行する。落ちた検査は、ログを書く。
#   2. BASE のコンパイラと、その木のコンパイラで、その木のすべてのプログラムを比べる
#      （tools/refactoring/equivalence.py）。CI の「equivalence with the base branch」と同じ比べ方である。
# コミットした後の、変更のない木でだけ実行できる。
set -uo pipefail
cd "$(dirname "$0")/../../../../.."

BASE=d19e4bc1
here=docs/issues/20261215/issue-245/observations
record=$here/recorded-ci-checks-on-the-fix-and-the-tests-as-planned.txt
patches=(
  "$here/variants-tried-before-the-plan/the-fix-as-planned-checks-at-the-head-of-augment-for-and-of-augment-case.patch"
  "$here/variants-tried-before-the-plan/the-tests-as-planned-016-017-and-the-binding-of-029-renamed.patch"
)

# The records of the observations may change; nothing else may.
changed=$(git status --short | grep -v " $here/recorded-[a-z-]*\.txt\$")
if [ -n "$changed" ]; then
  echo "変更のある木では記録しない:" >&2
  echo "$changed" >&2
  exit 2
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT
mkdir -p "$work/base" "$work/planned" "$work/logs"
git archive "$BASE" | tar -x -C "$work/base"
git archive "$BASE" | tar -x -C "$work/planned"
for patch in "${patches[@]}"; do
  (cd "$work/planned" && patch -p1 --quiet < "$OLDPWD/$patch") || exit 2
done
make -C "$work/base" > "$work/build-base.log" 2>&1 || { cat "$work/build-base.log" >&2; exit 2; }

{
  echo "#### $(date -u +%Y-%m-%d)、コミット $(git rev-parse --short=8 HEAD)、直す前の木 $BASE、$(uname -sm)、$(cc --version | head -n 1)"
  echo
  echo "#### 計画の直し方と、計画のテストの木で: tools/refactoring/run-every-ci-check-locally.sh"
  (cd "$work/planned" && ZUSTRAL_CI_CHECK_LOG_DIR="$work/logs" tools/refactoring/run-every-ci-check-locally.sh) > "$work/summary.txt"
  echo "#### 終了コード $?"
  sed "s|$work|\$WORK|g" "$work/summary.txt"
  for name in $(awk '$1 == "FAIL" { print $2 }' "$work/summary.txt"); do
    echo
    echo "#### 落ちた検査 $name のログ"
    grep -v '^warning: ' "$work/logs/$name.log" | sed "s|$work|\$WORK|g"
  done
  echo
  echo "#### 直す前のコンパイラと、計画の直し方のコンパイラで、計画のテストの木のすべてのプログラムを比べる"
  # compare は、差があれば終了コード 1 で終わる。差のあるプログラムの名前の行だけを残す。
  (cd "$work/planned" &&
     python3 tools/refactoring/equivalence.py snapshot "$work/base/zustral" "$work/snapshot-before" > /dev/null &&
     python3 tools/refactoring/equivalence.py snapshot ./zustral "$work/snapshot-after" > /dev/null &&
     python3 tools/refactoring/equivalence.py compare "$work/snapshot-before" "$work/snapshot-after") 2>&1 |
    grep -v '^[-+@ ]' | grep -v '^warning: '
} > "$record"

grep '^ok\|^FAIL\|^DIFFERS\|^programs' "$record"
