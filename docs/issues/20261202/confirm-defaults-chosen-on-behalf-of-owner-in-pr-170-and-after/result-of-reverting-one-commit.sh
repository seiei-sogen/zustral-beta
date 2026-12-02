#!/usr/bin/env bash
# Tries `git revert --no-commit` of one commit in a worktree, puts the worktree back as it was,
# and prints the result in the words of the table of reverts in the ledger.
# Arguments: the worktree, the commit.
worktree=$1 commit=$2
conflicts=
git -C "$worktree" revert --no-commit "$commit" > /dev/null 2>&1 || conflicts=$(git -C "$worktree" diff --name-only --diff-filter=U)
git -C "$worktree" revert --abort > /dev/null 2>&1
git -C "$worktree" reset -q --hard HEAD
git -C "$worktree" clean -qfd
if [[ -z $conflicts ]]; then
  echo "衝突しない"
elif grep -qvE '^(README\.md|CONTEXT\.md|docs/|tools/refactoring/expected/)' <<< "$conflicts"; then
  echo "コード、テスト、検査の道具で衝突する"
else
  echo "文書と記録だけで衝突する"
fi
