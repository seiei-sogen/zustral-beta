#!/usr/bin/env bash
# 計画の「現状」の観察を実行して、同じディレクトリの recorded-observations.txt に書く。
#
# 使い方（リポジトリの根で、nix-shell の外で）:
#   docs/issues/20261215/issue-242/observations/record-the-observations.sh
#
# 先に nix-shell --command 'make' で ./zustral を作っておく。
# コミットした後の、変更のない木でだけ実行できる。記録が、どのコミットのものかを言えるようにである。
set -uo pipefail
cd "$(dirname "$0")/../../../../.."

here=docs/issues/20261215/issue-242/observations
record=$here/recorded-observations.txt
prototype=$here/variants-tried-before-the-plan/the-readme-of-the-test-programs-rewritten-in-japanese-with-the-names-the-runner-reads.patch

changed=$(git status --short | grep -v " $record\$")
if [ -n "$changed" ]; then
  echo "変更のある木では記録しない:" >&2
  echo "$changed" >&2
  exit 2
fi

# 直す前の README は、このブランチの base の master のものである。直した後の木で実行しても、同じものと比べる。
base=d19e4bc1
scratch=$(mktemp -d)
trap 'rm -rf "$scratch"' EXIT
git show "$base:test-programs/README.md" > "$scratch/README-before-the-fix.md"
patch -s -o "$scratch/README-of-the-prototype.md" "$scratch/README-before-the-fix.md" < "$prototype"

failed=0
run() { # run <期待する終了コード> <コマンド...>
  local expected=$1; shift
  echo "#### $*" | sed "s|$scratch|\$SCRATCH|g"
  "$@" 2>&1 | grep -v '^warning: ' | sed "s|$scratch|\$SCRATCH|g"
  local status=${PIPESTATUS[0]}
  echo "#### 終了コード $status（期待 $expected）"
  echo
  [ "$status" -eq "$expected" ] || failed=1
}

{
  echo "#### $(date -u +%Y-%m-%d)、コミット $(git rev-parse --short=8 HEAD)、$(uname -sm)"
  echo
  run 0 python3 "$here/survey-the-files-in-the-test-directories-of-the-suites.py"
  run 0 nix-shell --command "python3 $here/run-probe-tests-with-the-runner-and-the-equivalence-tool.py"
  run 1 python3 "$here/compare-the-file-names-in-a-readme-with-the-names-the-runner-reads.py" "$scratch/README-before-the-fix.md"
  run 0 python3 "$here/compare-the-file-names-in-a-readme-with-the-names-the-runner-reads.py" "$scratch/README-of-the-prototype.md"
} > "$record"

grep -c '^ok ' "$record" | sed 's/^/ok の行: /'
grep '^NG \|^#### 終了コード' "$record"
exit "$failed"
