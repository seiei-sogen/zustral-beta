#!/usr/bin/env bash
# 計画の「計画を書く前に試した観察」を取り直して、同じディレクトリの recorded-observations.txt に書く。
#
# 使い方（リポジトリのルートで、nix-shell の中で）:
#   nix-shell --command docs/issues/20261215/issue-245/observations/record-the-observations-with-the-compilers-before-and-after-the-fix.sh
#
# 直す前の木（BASE、d19e4bc1）を git archive で一時ディレクトリに取り出し、そのままの木と、
# variants-tried-before-the-plan/ のパッチを1つずつ当てた木で、コンパイラをビルドする。
# この木の作業ツリーは、変えない。
#   1. 観察の表を、列ごとのコンパイラで確かめる（check-the-tables-of-observations-of-the-plan.py）。
#   2. 直す前と、計画の直し方のコンパイラで、直す前の木のすべてのプログラムを比べる
#      （tools/refactoring/equivalence.py）。差の出たプログラムの名前を書く。この木のプログラムは、
#      修正に合わせて直してあるので、比べない。
#   3. 計画の直し方の木で、単体テスト（make test）を通す。
# コミットした後の、変更のない木でだけ実行できる。記録が、どのコミットのものかを言えるようにである。
set -uo pipefail
cd "$(dirname "$0")/../../../../.."

BASE=d19e4bc1
here=docs/issues/20261215/issue-245/observations
check=$here/check-the-tables-of-observations-of-the-plan.py
record=$here/recorded-observations.txt
patches=$here/variants-tried-before-the-plan
planned=the-fix-as-planned-checks-at-the-head-of-augment-for-and-of-augment-case
# 表の列の見出しと、その列を確かめるコンパイラの木（none は、パッチを当てない木）。
columns_and_trees=(
  "いまのコンパイラ:none"
  "直した後:$planned"
  "when の頭に置く形:the-check-of-the-bindings-at-the-head-of-augment-when"
  "push_vars の直前に置く形:the-check-of-the-bindings-just-before-push-vars-in-augment-when"
  "slot の名前を検査する形:a-wrong-fix-that-checks-the-name-of-the-slot-instead-of-the-name-of-the-binding"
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

build_tree() { # build_tree <パッチの名前か none>
  local tree=$work/tree-$1
  mkdir -p "$tree"
  git archive "$BASE" | tar -x -C "$tree"
  if [ "$1" != none ]; then
    (cd "$tree" && patch -p1 --quiet < "$OLDPWD/$patches/$1.patch") || exit 2
  fi
  make -C "$tree" > "$work/build-$1.log" 2>&1 || { cat "$work/build-$1.log" >&2; exit 2; }
}

failed=0
run() { # run <コマンド...>
  echo "#### $*"
  "$@" 2>&1 | grep -v '^warning: '
  local status=${PIPESTATUS[0]}
  echo "#### 終了コード $status"
  echo
  [ "$status" -eq 0 ] || failed=1
}

compare_every_program() {
  # equivalence.py は、自分の置かれた木のプログラムを比べる。
  local equivalence=$work/tree-none/tools/refactoring/equivalence.py
  python3 "$equivalence" snapshot "$work/tree-none/zustral" "$work/snapshot-before" > /dev/null &&
  python3 "$equivalence" snapshot "$work/tree-$planned/zustral" "$work/snapshot-after" > /dev/null
  # compare は、差があれば終了コード 1 で終わる。差のあるプログラムの名前の行だけを残す。
  python3 "$equivalence" compare "$work/snapshot-before" "$work/snapshot-after" | grep -v '^[-+@ ]'
  return 0
}

for column_and_tree in "${columns_and_trees[@]}"; do
  build_tree "${column_and_tree#*:}"
done

{
  echo "#### $(date -u +%Y-%m-%d)、コミット $(git rev-parse --short=8 HEAD)、直す前の木 $BASE、$(uname -sm)、$(cc --version | head -n 1)"
  echo
  for column_and_tree in "${columns_and_trees[@]}"; do
    column=${column_and_tree%%:*}
    # The table of another placement lists only the rows where it differs from 直した後.
    others=()
    case $column in いまのコンパイラ|直した後) ;; *) others=(--other-rows-as 直した後) ;; esac
    run python3 "$check" --compiler "$work/tree-${column_and_tree#*:}/zustral" --column "$column" "${others[@]}"
  done
  run compare_every_program
  run make -C "$work/tree-$planned" test
} > "$record"

grep '^#### 終了コード\|件のうち' "$record"
exit "$failed"
