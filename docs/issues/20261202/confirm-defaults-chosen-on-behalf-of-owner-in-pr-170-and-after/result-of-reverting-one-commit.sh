#!/usr/bin/env bash
# Tries `git revert --no-commit` of one commit in a worktree, puts the worktree back as it was,
# and prints the result in the words of the table of reverts in the ledger. When the revert
# could not be tried, it prints words that no line of the table holds.
# Arguments: the worktree, the commit.
worktree=$1 commit=$2
if git -C "$worktree" revert --no-commit "$commit" > /dev/null 2>&1; then
  result="衝突しない"
else
  conflicts=$(git -C "$worktree" diff --name-only --diff-filter=U 2> /dev/null)
fi
git -C "$worktree" revert --abort > /dev/null 2>&1
git -C "$worktree" reset -q --hard HEAD 2> /dev/null
git -C "$worktree" clean -qfd 2> /dev/null
if [[ -n ${result:-} ]]; then
  echo "$result"
elif [[ -z $conflicts ]]; then
  # The revert failed and left no conflict: no worktree, or no such commit.
  echo "取り消しを試せなかった"
elif grep -qvE '^(README\.md|CONTEXT\.md|docs/|tools/refactoring/expected/)' <<< "$conflicts"; then
  echo "コード、テスト、検査の道具で衝突する"
else
  echo "文書と記録だけで衝突する"
fi
