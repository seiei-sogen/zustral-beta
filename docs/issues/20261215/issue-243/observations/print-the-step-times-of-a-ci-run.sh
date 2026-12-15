#!/usr/bin/env bash
# CI（Build and Test）の1回の実行の、ステップごとの所要時間を秒で出す。計画の観察 10 の記録である。
# 引数がなければ、master で最後に成功した実行を読む。gh api（GitHub の REST）で読むだけで、何も書かない。
#   docs/issues/20261215/issue-243/observations/print-the-step-times-of-a-ci-run.sh [実行の ID]
set -euo pipefail
repository=seiei-sogen/zustral-beta
workflow_of_build_and_test=build-and-test.yml
run_id=${1:-$(gh api "repos/$repository/actions/workflows/$workflow_of_build_and_test/runs?branch=master&status=success&per_page=1" --jq '.workflow_runs[0].id')}

gh api "repos/$repository/actions/runs/$run_id" --jq '"#### 実行 \(.id)。\(.head_branch) の \(.head_sha[0:8])。\(.created_at)。\(.html_url)"'
gh api "repos/$repository/actions/runs/$run_id/jobs" --jq '.jobs[].steps[] | select(.started_at != null and .completed_at != null) | [.name, .started_at, .completed_at] | @tsv' |
  python3 -c '
import datetime, sys
def seconds_between(started, completed):
    parse = lambda text: datetime.datetime.fromisoformat(text.replace("Z", "+00:00"))
    return int((parse(completed) - parse(started)).total_seconds())
total = 0
for line in sys.stdin:
    name, started, completed = line.rstrip("\n").split("\t")
    total += seconds_between(started, completed)
    print(f"{seconds_between(started, completed):5d} 秒  {name}")
print(f"{total:5d} 秒  ステップの合計")
'
