#!/usr/bin/env bash
# 計画の観察を取り直して、同じディレクトリの recorded-observations.txt に書く。
#
# 使い方（リポジトリのルートで、nix-shell の外で）:
#   docs/issues/20261215/issue-246/observations/record-the-observations-with-a-probe-and-the-comment-variants.sh
#
# 直す前のコミット（d19e4bc1）の木を、一時ディレクトリに4つ取り出す。コンパイラは、variant-a のほかの3つで作る。
#   base          そのまま。表の「C の行」と、比べる元にする。
#   probe         探りのパッチを当てる。表の「探りの記録」と、スイートの数え上げに使う。
#   variant-a     句を消すだけの案（only-the-clause-...）を当てる。計測値を比べるためだけに使う。
#   variant-b     計画のコメント（the-comment-names-the-assignment-...）を当てる。比べる先にする。
# base と variant-b のコンパイラで、リポジトリのすべてのプログラムを比べる（equivalence.py）。
# コメントの2つの案の木で、計測値を記録と比べる（measure.sh）。
# コンパイラを3回ビルドするので、長くかかる。コミットした後の、変更のない木でだけ実行できる。
set -uo pipefail
cd "$(dirname "$0")/../../../../.."
repository=$(pwd)

base=d19e4bc1
here=docs/issues/20261215/issue-246/observations
variants=$here/variants-tried-before-the-plan
record=$here/recorded-observations.txt

changed=$(git status --short | grep -v " $record\$")
if [ -n "$changed" ]; then
  echo "変更のある木では記録しない:" >&2
  echo "$changed" >&2
  exit 2
fi

work=$(mktemp -d)
trap 'rm -rf "$work"' EXIT

failed=0
run() { # run <期待する終了コード> <説明> <コマンド...>
  local expected=$1 what=$2; shift 2
  echo "#### $what: $*"
  "$@" 2>&1 | grep -v '^warning: '
  local status=${PIPESTATUS[0]}
  echo "#### 終了コード $status（期待 $expected）"
  echo
  [ "$status" -eq "$expected" ] || failed=1
}

tree_of_the_base_with() { # tree_of_the_base_with <名前> [パッチ]
  local tree=$work/$1
  mkdir -p "$tree"
  git archive "$base" | tar -x -C "$tree"
  if [ -n "${2:-}" ]; then (cd "$tree" && git apply "$repository/$2") || exit 2; fi
}

build() { # build <名前>
  (cd "$work/$1" && nix-shell --command make > "$work/$1.build.log" 2>&1) || { cat "$work/$1.build.log" >&2; exit 2; }
}

tree_of_the_base_with base
tree_of_the_base_with probe "$variants/a-probe-that-logs-which-annotation-site-made-a-tcast.patch"
tree_of_the_base_with variant-a "$variants/only-the-clause-about-the-for-bounds-is-removed.patch"
tree_of_the_base_with variant-b "$variants/the-comment-names-the-assignment-in-place-of-the-for-bounds.patch"
for name in base probe variant-b; do build "$name"; done

{
  echo "#### $(date -u +%Y-%m-%d)、コミット $(git rev-parse --short=8 HEAD)、コンパイラの木 $base、$(uname -sm)"
  echo
  run 0 "観察 1。表" nix-shell --command "python3 $here/check-the-table-of-observations-of-the-plan.py --compiler $work/base/zustral --probe-compiler $work/probe/zustral"
  run 0 "観察 2。探りのコンパイラでスイートを実行する" env ZUSTRAL="$work/probe/zustral" ZUSTRAL_PROBE_TCAST_LOG="$work/probe.log" nix-shell --command "set -o pipefail; python3 test-programs/runner.py | tail -n 1"
  run 0 "観察 2。探りの記録を数える" python3 "$here/tally-the-probe-log-by-annotation-site.py" "$work/probe.log"
  run 1 "観察 3。句を消すだけの案の計測値" bash -o pipefail -c "cd $work/variant-a && nix-shell --command tools/refactoring/measure.sh | grep -v '^ '"
  run 0 "観察 3。代入を挙げる案の計測値" bash -c "cd $work/variant-b && nix-shell --command tools/refactoring/measure.sh"
  run 0 "観察 4。代入を挙げる案のコンパイラを、リポジトリのすべてのプログラムで比べる" nix-shell --command "python3 tools/refactoring/equivalence.py snapshot $work/base/zustral $work/snapshot-base && python3 tools/refactoring/equivalence.py snapshot $work/variant-b/zustral $work/snapshot-variant-b && python3 tools/refactoring/equivalence.py compare $work/snapshot-base $work/snapshot-variant-b"
  run 0 "観察 5。句を足したコミット" bash -o pipefail -c "git show fb0dac4a -- lib/Stages.ml | grep '^+.*LiftControlPass\\|^+.*puts around'"
  run 0 "観察 5。範囲のキャストを消したコミット" bash -o pipefail -c "git show cc47cbd0 -- lib/LiftControlPass.ml | grep '^-.*Typecast (transform\\|^+.*AstLC.LetLoopBound'"
  run 1 "観察 5。同じコミットは、TCast のコメントを変えていない" bash -o pipefail -c "git show cc47cbd0 -- lib/Stages.ml | grep '^[-+].*puts around'"
} > "$record"

grep '^#### 終了コード' "$record"
exit "$failed"
