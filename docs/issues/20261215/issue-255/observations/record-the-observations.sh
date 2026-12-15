#!/usr/bin/env bash
# 計画の観察を実行して、同じディレクトリの recorded-observations.txt に書く。
#
# 使い方（リポジトリのルートで、nix-shell の外で）:
#   docs/issues/20261215/issue-255/observations/record-the-observations.sh 一時ディレクトリ
#
# コミットした後の、変更のない木でだけ実行できる。記録が、どのコミットのものかを言えるようにである。
# coverage.sh を使う観察だけは、nix-shell の中で実行する。計装したビルドがあるので、十数分かかる。
set -uo pipefail
cd "$(dirname "$0")/../../../../.."

work=${1:?使い方: $0 一時ディレクトリ}
observations=docs/issues/20261215/issue-255/observations
record=$observations/recorded-observations.txt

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

# The command of the issue, as written there. grep -c exits 1 when it counts 0 lines, so the status is printed, not checked.
reproduce_the_issue() {
  printf '          parse_error\n            (AtSpan span) ParseErrors.SourceFileIsNotUtf8\n' \
    | grep -cE '(^|[^_a-zA-Z])(parse|cli|type|linearity|declaration|entrypoint|generic)_error(_at)? '
  echo "grep の終了コード $?"
}

# git grep exits 1 when nothing is found; that is an answer here, not a failure.
grep_the_commits() { # pattern
  git grep -nE "$1" d19e4bc1 -- lib cli
  git grep -nE "$1" b3aa759 -- lib
  echo "（ここまでが、見つかった行）"
}

{
  echo "#### $(date -u +%Y-%m-%d)、コミット $(git rev-parse --short=8 HEAD)、$(uname -sm)"
  echo
  run "issue の再現" reproduce_the_issue
  run "c_compiler_error を含む行" grep_the_commits 'c_compiler_error'
  run "_at で終わるヘルパーの名前" grep_the_commits '_error_at'
  run "nix-shell の外" python3 "$observations/check-the-tables-of-observations-of-the-plan.py" "$work/tables"
  run "nix-shell の外" "$observations/compare-the-raising-functions-with-the-pattern-unchanged-and-with-the-pattern-of-the-plan.sh" "$work/raising-functions"
  run "nix-shell の中" nix-shell --command "$observations/list-the-unexecuted-places-of-errors-with-and-without-c-compiler-in-the-helpers.sh $work/coverage"
} > "$record"

tail -n 3 "$record"
exit "$failed"
