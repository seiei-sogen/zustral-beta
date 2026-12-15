#!/usr/bin/env bash
# 事前調査の未解決の問い 5 を確かめる。tools/refactoring/unexecuted-errors.py の PLACE（エラーを上げる
# ヘルパーの一覧）に c_compiler を足すと、coverage.sh --errors と coverage.sh --messages（CI が走らせる）の
# 出力が変わるかを見る。
#
# 使い方（リポジトリのルートで、nix-shell の中で）:
#   docs/issues/20261215/issue-255/observations/list-the-unexecuted-places-of-errors-with-and-without-c-compiler-in-the-helpers.sh 一時ディレクトリ
#
# 直す前のコミット（d19e4bc1）の木を一時ディレクトリに取り出す。その coverage.sh を、点の記録（points.coverage）を残すように
# 1行だけ書き換えて、--errors で1回走らせる（計装したビルドと、プログラムの全件の実行。十数分かかる）。
# 残した点の記録に、PLACE がそのままの unexecuted-errors.py と、PLACE に c_compiler を足した写しを、
# --errors と --messages の形で当てて、出力の差を出す。この木そのものは、書き換えない。
set -uo pipefail
cd "$(dirname "$0")/../../../../.."

work=${1:?使い方: $0 一時ディレクトリ}
tree=$work/tree-of-base
tools=$tree/tools/refactoring
rm -rf "$tree" && mkdir -p "$tree" || exit 2
git archive d19e4bc1 | tar -x -C "$tree" || exit 2

# The mode --errors deletes its points when it ends; keep a copy beside the tool.
sed -i '/^if \[\[ \$MODE == errors \]\]; then$/,/^fi$/ s|^  point_report$|  point_report; cp "$T/points.coverage" "$HERE/points.coverage"|' "$tools/coverage.sh"
[ "$(grep -c 'cp "$T/points.coverage" "$HERE/points.coverage"' "$tools/coverage.sh")" = 1 ] \
  || { echo "coverage.sh の書き換えが当たらない" >&2; exit 2; }

place_before='(?:parse|cli|type|linearity|declaration|entrypoint|generic)_error(?:_at)?'
place_after='(?:parse|cli|type|linearity|declaration|entrypoint|generic|c_compiler)_error(?:_at)?'
grep -qF "$place_before" "$tools/unexecuted-errors.py" || { echo "unexecuted-errors.py の PLACE が、思った形でない" >&2; exit 2; }
sed "s/$place_before/$place_after/" "$tools/unexecuted-errors.py" > "$tools/unexecuted-errors-with-c-compiler.py"
grep -qF "$place_after" "$tools/unexecuted-errors-with-c-compiler.py" || exit 2

(cd "$tree" && tools/refactoring/coverage.sh --errors) > "$work/errors-by-coverage-sh.txt" 2>&1
echo "#### coverage.sh --errors の終了コード $?。出力の最後の行: $(tail -n 1 "$work/errors-by-coverage-sh.txt")"
[ -s "$tools/points.coverage" ] || { echo "点の記録が残っていない" >&2; exit 2; }

for mode in errors messages; do
  flag=(); [ "$mode" = messages ] && flag=(--messages)
  python3 "$tools/unexecuted-errors.py" "${flag[@]}" "$tools/points.coverage" > "$work/$mode-before.txt"
  echo "#### --$mode、PLACE がそのまま: 終了コード $?、最後の行: $(tail -n 1 "$work/$mode-before.txt")"
  python3 "$tools/unexecuted-errors-with-c-compiler.py" "${flag[@]}" "$tools/points.coverage" > "$work/$mode-after.txt"
  echo "#### --$mode、PLACE に c_compiler を足した: 終了コード $?、最後の行: $(tail -n 1 "$work/$mode-after.txt")"
  echo "#### --$mode の差（< そのまま、> 足した）:"
  diff "$work/$mode-before.txt" "$work/$mode-after.txt"
  echo
done
exit 0
