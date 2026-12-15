#!/usr/bin/env bash
# 変える前のコミットの木に、試作（variants-tried-before-the-plan/the-whole-change-as-first-tried.patch）を
# 当て、CI と同じ検査を手元のスクリプトで走らせて、検査ごとの1行を出す。計画の観察 9 の記録である。
#
# どのディレクトリからでも、nix-shell の外で実行する。
#   docs/issues/20261215/issue-243/observations/run-every-ci-check-on-a-copy-of-the-tree-with-the-whole-change.sh
# 木は、git archive で一時ディレクトリに写したものである。作業ツリーには書かない。
# 検査ごとの出力は、写しの中の ci-check-logs/ に残る。最後の行で、写しの場所を言う。
set -uo pipefail
here=$(cd "$(dirname "$0")" && pwd)
root=$(cd "$here/../../../../.." && pwd)
commit_before_the_change=d19e4bc1
patch_of_the_whole_change=$here/variants-tried-before-the-plan/the-whole-change-as-first-tried.patch

copy=$(mktemp -d)
git -C "$root" archive "$commit_before_the_change" | tar -x -C "$copy"
(cd "$copy" && git apply "$patch_of_the_whole_change") || { echo "the patch does not apply to $commit_before_the_change"; exit 2; }

echo "#### $commit_before_the_change に試作を当てた木。$(date -u +%FT%TZ)"
cd "$copy"
nix-shell --command 'make > make.log 2>&1 && ZUSTRAL_CI_CHECK_LOG_DIR=$PWD/ci-check-logs tools/refactoring/run-every-ci-check-locally.sh'
status=$?
echo "end-to-end-with-clang の出力の1行目: $(head -1 ci-check-logs/end-to-end-with-clang.log)"
echo "検査の後に、写しの頭に FAILURES.txt $([[ -e FAILURES.txt ]] && echo がある || echo はない)。"
echo "#### 終了コード $status。写しは $copy にある。"
exit "$status"
