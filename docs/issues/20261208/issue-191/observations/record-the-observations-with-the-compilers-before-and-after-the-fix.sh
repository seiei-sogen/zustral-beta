#!/usr/bin/env bash
# 計画の観察の表を、直す前のコンパイラと、この木のコンパイラで確かめて、
# 同じディレクトリの recorded-observations.txt に書く。
#
# 使い方（リポジトリのルートで、nix-shell の外で）:
#   docs/issues/20261208/issue-191/observations/record-the-observations-with-the-compilers-before-and-after-the-fix.sh 直す前のコンパイラ
#
# 直す前のコンパイラは、origin/master のコミットでビルドした zustral を渡す。
# この木のコンパイラ（./zustral）は、先に nix-shell --command 'make' でビルドしておく。
# コミットした後の、変更のない木でだけ実行できる。記録が、どのコミットのものかを言えるようにである。
set -uo pipefail
cd "$(dirname "$0")/../../../../.."

compiler_before_the_fix=${1:?使い方: $0 直す前のコンパイラ}
check=docs/issues/20261208/issue-191/observations/check-the-table-of-observations-of-the-plan.py
record=docs/issues/20261208/issue-191/observations/recorded-observations.txt

changed=$(git status --short | grep -v " $record\$")
if [ -n "$changed" ]; then
  echo "変更のある木では記録しない:" >&2
  echo "$changed" >&2
  exit 2
fi

failed=0
run() { # run <実行する場所の説明> <コマンド...>
  local where=$1; shift
  echo "#### $where: $*"
  "$@" 2>&1 | grep -v '^warning: '
  local status=${PIPESTATUS[0]}
  echo "#### 終了コード $status"
  echo
  [ "$status" -eq 0 ] || failed=1
}

{
  echo "#### $(date -u +%Y-%m-%d)、コミット $(git rev-parse --short=8 HEAD)、$(uname -sm)"
  echo
  run "nix-shell の中" nix-shell --command "python3 $check --compiler $compiler_before_the_fix --column before-the-fix"
  run "nix-shell の中" nix-shell --command "python3 $check --compiler ./zustral --column after-the-fix"
  run "nix-shell の中" nix-shell --command "python3 $check --compiler ./zustral --column after-the-fix --c-compiler clang"
  run "nix-shell の外" python3 "$check" --compiler ./zustral --column after-the-fix
} > "$record"

tail -n 3 "$record"
exit "$failed"
